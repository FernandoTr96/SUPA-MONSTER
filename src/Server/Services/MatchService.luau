--!strict
-- Runs the match: waiting, map vote, timed play and results. Writes MatchState, except for
-- the monster (MonsterService).
--
-- One thread runs the loop of the open room. Closing the room replaces `currentRoom`; the thread
-- checks it after every yield and stops without writing anything more.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local RequestGuard = require(script.Parent.Parent.Utility.RequestGuard)
local MapService = require(script.Parent.MapService)
local MatchmakingService = require(script.Parent.MatchmakingService)
local MonkeyBodyService = require(script.Parent.MonkeyBodyService)
local MonsterService = require(script.Parent.MonsterService)
local RoomRegistryService = require(script.Parent.RoomRegistryService)

type RoomInfo = RoomRegistryService.RoomInfo

local TICK_INTERVAL = 0.1
-- Once everyone has voted, the vote ends after this long, so the last vote can be seen.
local ALL_VOTED_PAUSE = 3
-- After a public match, players still here after this long are sent to the lobby again.
local RETURN_RETRY_INTERVAL = 15
local MAX_MAP_ID_LENGTH = 50

local isStudio = RunService:IsStudio()

local MatchService = {}

local random = Random.new()
local currentRoom: RoomInfo? = nil
local isVoteOpen = false
local endRequested = false
local mapOpenedCallback: ((RoomInfo) -> ())? = nil
local mapClosingCallback: (() -> ())? = nil
local votes: { [Player]: string } = {} -- Map id by player

-- A developer's test match needs only the developer, and lasts the full time also in Studio.
local function getMinPlayers(room: RoomInfo): number
	if room.Dev then
		return 1
	end
	return if isStudio then MatchConfig.Studio.MinPlayers else MatchConfig.MinPlayers
end

local function getPlayingTime(room: RoomInfo): number
	return if isStudio and not room.Dev then MatchConfig.Studio.PlayingTime else MatchConfig.PlayingTime
end

local function isValidMapId(mapId: string): boolean
	for _, map in MatchConfig.Maps do
		if map.Id == mapId then
			return true
		end
	end
	return false
end

local function getPlayerCount(): number
	return #Players:GetPlayers()
end

local function countVotes(): { [string]: number }
	local counts = {}
	for _, map in MatchConfig.Maps do
		counts[map.Id] = 0
	end
	for _, mapId in votes do
		counts[mapId] += 1
	end
	return counts
end

local function publishVotes()
	for mapId, count in countVotes() do
		MatchState.SetVotes(mapId, count)
	end
end

local function hasEveryoneVoted(): boolean
	for _, player in Players:GetPlayers() do
		if not votes[player] then
			return false
		end
	end
	return true
end

-- The map with the most votes. Ties, including no votes at all, are decided at random.
local function pickWinner(): string
	local counts = countVotes()
	local highest = 0
	for _, count in counts do
		highest = math.max(highest, count)
	end
	local leaders = {}
	for _, map in MatchConfig.Maps do
		if counts[map.Id] == highest then
			table.insert(leaders, map.Id)
		end
	end
	return leaders[random:NextInteger(1, #leaders)]
end

local function resetVote()
	isVoteOpen = false
	table.clear(votes)
	publishVotes()
	MatchState.SetSelectedMap("")
end

-- Whole seconds, written only when they change.
local function publishTimeLeft(seconds: number)
	local rounded = if seconds == MatchState.NO_TIME_LIMIT then seconds else math.max(math.ceil(seconds), 0)
	if MatchState.GetTimeLeft() ~= rounded then
		MatchState.SetTimeLeft(rounded)
	end
end

-- The time goes first, so the new phase never shows the time of the old one.
local function enterPhase(phase: MatchState.Phase, timeLeft: number)
	publishTimeLeft(timeLeft)
	MatchState.SetPhase(phase)
end

-- Yields for one tick. False when the room was closed meanwhile: the caller must return at once.
local function waitTick(room: RoomInfo): boolean
	task.wait(TICK_INTERVAL)
	return currentRoom == room
end

-- The phases below yield until they are over. The loop checks after each one that the room is
-- still open.

-- Ends once there have been enough players for the whole countdown.
local function runWaiting(room: RoomInfo, waitingTime: number)
	resetVote()
	enterPhase("Waiting", MatchState.NO_TIME_LIMIT)
	local deadline: number? = nil
	repeat
		if getPlayerCount() < getMinPlayers(room) then
			deadline = nil
			publishTimeLeft(MatchState.NO_TIME_LIMIT)
		else
			local now = os.clock()
			local currentDeadline = deadline or now + waitingTime
			deadline = currentDeadline
			publishTimeLeft(currentDeadline - now)
			if now >= currentDeadline then
				return
			end
		end
	until not waitTick(room)
end

-- Returns the winning map, or nil if there are too few players left or the room closed.
local function runVoting(room: RoomInfo): string?
	resetVote()
	enterPhase("Voting", MatchConfig.VotingTime)
	isVoteOpen = true
	local deadline = os.clock() + MatchConfig.VotingTime
	local everyoneVotedAt: number? = nil
	repeat
		if getPlayerCount() < getMinPlayers(room) then
			isVoteOpen = false
			return nil
		end

		local now = os.clock()
		local endsAt = deadline
		if hasEveryoneVoted() then
			local votedAt = everyoneVotedAt or now
			everyoneVotedAt = votedAt
			endsAt = math.min(deadline, votedAt + ALL_VOTED_PAUSE)
		else
			everyoneVotedAt = nil -- Someone new arrived: back to the full time
		end

		publishTimeLeft(endsAt - now)
		if now >= endsAt then
			isVoteOpen = false
			return pickWinner()
		end
	until not waitTick(room)
	return nil
end

-- Counts down until the time is up, nobody is left or EndMatch is called. Used by Playing and
-- Results.
local function runCountdown(room: RoomInfo, duration: number)
	local deadline = os.clock() + duration
	endRequested = false
	repeat
		local timeLeft = deadline - os.clock()
		publishTimeLeft(timeLeft)
		if timeLeft <= 0 or getPlayerCount() == 0 or endRequested then
			return
		end
	until not waitTick(room)
end

-- End of a public match. Stays in Results and keeps sending whoever is here to the lobby, until
-- the room or the server closes.
local function sendEveryoneToLobby(room: RoomInfo)
	enterPhase("Results", MatchState.NO_TIME_LIMIT)
	local nextAttempt = 0
	repeat
		local players = Players:GetPlayers()
		if #players > 0 and os.clock() >= nextAttempt then
			nextAttempt = os.clock() + RETURN_RETRY_INTERVAL
			-- Own thread: teleports can yield. It can also close the room before returning.
			task.spawn(MatchmakingService.ReturnToLobby, players)
		end
	until currentRoom ~= room or not waitTick(room)
end

-- The only way to remove the map, so the callback never misses it.
local function closeMap()
	if mapClosingCallback then
		mapClosingCallback()
	end
	MonsterService.Stop()
	MonkeyBodyService.Clear()
	MapService.Unload()
end

local function runRoom(room: RoomInfo)
	-- A test match starts right away on its chosen map. Later rounds vote as usual.
	local chosenMap = if room.Dev then room.Dev.MapId else nil
	-- A private room votes again right after a match, unless it ran out of players.
	local needsWaiting = true
	while currentRoom == room do
		if needsWaiting or getPlayerCount() < getMinPlayers(room) then
			needsWaiting = false
			runWaiting(room, if chosenMap then 0 else MatchConfig.WaitingTime)
			if currentRoom ~= room then
				return
			end
		end

		local mapId = chosenMap or runVoting(room)
		chosenMap = nil
		if currentRoom ~= room then
			return
		end
		if not mapId then
			needsWaiting = true
			continue
		end

		MatchState.SetSelectedMap(mapId)
		MapService.Load(mapId)
		enterPhase("Playing", getPlayingTime(room))
		-- In a test match, DevService decides how the monster is chosen.
		if not room.Dev then
			MonsterService.PickRandom(0)
		end
		local onMapOpened = mapOpenedCallback
		if onMapOpened then
			onMapOpened(room)
		end
		MapService.Open()
		runCountdown(room, getPlayingTime(room))
		if currentRoom ~= room then
			return
		end

		if getPlayerCount() > 0 then
			enterPhase("Results", MatchConfig.ResultsTime)
			MapService.PreloadStart()
			runCountdown(room, MatchConfig.ResultsTime)
			if currentRoom ~= room then
				return
			end
		end
		needsWaiting = getPlayerCount() == 0

		if not room.IsPrivate then
			sendEveryoneToLobby(room)
			return
		end
		closeMap()
	end
end

local function closeRoom()
	currentRoom = nil
	closeMap()
	resetVote()
	MatchState.SetRoom(false, "")
	MatchState.SetDev(nil, nil)
	enterPhase("Lobby", MatchState.NO_TIME_LIMIT)
end

local function openRoom(info: RoomInfo)
	if currentRoom then
		warn("[MatchService] A room opened while another one was open. The old one is closed.")
		closeRoom()
	end
	-- A copy, so that every room is a different table even if the caller reuses its own.
	local room = table.clone(info)
	currentRoom = room
	MatchState.SetRoom(room.IsPrivate, room.Code)
	if room.Dev then
		MatchState.SetDev(room.Dev.OwnerId, room.Dev.BotCount)
	end
	task.spawn(runRoom, room)
end

local function onVote(player: Player, value: unknown)
	local mapId = RequestGuard.ReadString(value, MAX_MAP_ID_LENGTH)
	if not isVoteOpen or not mapId or not isValidMapId(mapId) or votes[player] == mapId then
		return
	end
	votes[player] = mapId
	publishVotes()
end

-- Called right before players start going to the map, and before it is removed. Set them before Start.
function MatchService.OnMapOpened(callback: (RoomInfo) -> ())
	mapOpenedCallback = callback
end

function MatchService.OnMapClosing(callback: () -> ())
	mapClosingCallback = callback
end

-- Ends the time of the match being played now. For DevService.
function MatchService.EndMatch()
	if MatchState.GetPhase() == "Playing" then
		endRequested = true
	end
end

-- Must run before MatchmakingService.Start, to register its room callbacks in time.
function MatchService.Start()
	local voteGuard = RequestGuard.new(MatchConfig.Requests.VoteInterval)
	Remotes.Get("CastVote").OnServerEvent:Connect(function(player: Player, value: unknown)
		if voteGuard:Allow(player) then
			onVote(player, value)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if votes[player] then
			votes[player] = nil
			publishVotes()
		end
	end)

	MatchmakingService.OnRoomReady(openRoom)
	MatchmakingService.OnRoomClosed(closeRoom)
end

return MatchService
