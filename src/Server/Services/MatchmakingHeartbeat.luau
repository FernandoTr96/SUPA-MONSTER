--!strict
-- Keeps this match server's room up to date in the registry. Runs on match servers and is used
-- only by MatchmakingService. Reads MatchState and never writes it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local RoomRegistryService = require(script.Parent.RoomRegistryService)

type RoomInfo = RoomRegistryService.RoomInfo

-- Seconds.
local HEARTBEAT_INTERVAL = 20 -- Without changes. Must stay well below the registry's expiry times
local CHECK_INTERVAL = 1 -- Changes are published at most this often
-- A public match stops taking players this long before the vote ends: they would arrive too late.
local VOTE_ARRIVAL_MARGIN = 5
local CLOSE_WAIT_LIMIT = 10 -- Longest wait for a running publish when the server closes

local MatchmakingHeartbeat = {}

local started = false
local closing = false
local publishing = false

-- Whether more players can come, or nil while MatchService has not started the room yet.
local function isRoomOpen(room: RoomInfo): boolean?
	if room.IsPrivate then
		return true
	end
	local phase = MatchState.GetPhase()
	if phase == "Lobby" then
		return nil
	elseif phase == "Waiting" then
		return true
	elseif phase == "Voting" then
		local timeLeft = MatchState.GetTimeLeft()
		return timeLeft == MatchState.NO_TIME_LIMIT or timeLeft > VOTE_ARRIVAL_MARGIN
	end
	return false
end

local function getUserIds(): { number }
	local userIds = {}
	for _, player in Players:GetPlayers() do
		table.insert(userIds, player.UserId)
	end
	return userIds
end

-- Call once, when the room of this server is known.
function MatchmakingHeartbeat.Start(room: RoomInfo)
	if started then
		return
	end
	started = true

	local playersChanged = true
	local function markChanged()
		playersChanged = true
	end
	Players.PlayerAdded:Connect(markChanged)
	Players.PlayerRemoving:Connect(markChanged)

	task.spawn(function()
		local lastOpen: boolean? = nil
		local lastPublish = 0
		while not closing do
			local isOpen = isRoomOpen(room)
			local isDue = os.clock() - lastPublish >= HEARTBEAT_INTERVAL
			if playersChanged or isOpen ~= lastOpen or isDue then
				playersChanged = false
				lastOpen = isOpen
				lastPublish = os.clock()
				publishing = true
				RoomRegistryService.PublishRoom(room, getUserIds(), isOpen)
				publishing = false
			end
			task.wait(CHECK_INTERVAL)
		end
	end)

	game:BindToClose(function()
		closing = true
		-- Otherwise a publish that is still running could overwrite this last one.
		local deadline = os.clock() + CLOSE_WAIT_LIMIT
		while publishing and os.clock() < deadline do
			task.wait()
		end
		-- A public match closes, and the registry remembers it until the entry expires. An empty
		-- private room stays joinable with its code until then: a teleport to its id starts a new
		-- server, which finds the same room.
		RoomRegistryService.PublishRoom(room, {}, room.IsPrivate)
	end)
end

return MatchmakingHeartbeat
