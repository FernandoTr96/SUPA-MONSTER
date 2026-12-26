--!strict
-- Takes players from the lobby to a match server and back. Answers the lobby requests and
-- reports their progress through the LobbyStatus remote.
-- MatchService depends on this module, never the other way: it learns about rooms through the
-- callbacks below.
--
--   Lobby server   MatchmakingSearch claims a seat, then the player teleports to that room.
--   Match server   Finds its room by game.PrivateServerId and keeps it listed (MatchmakingHeartbeat).
--   LocalStudio    Opens and closes one local room, with no teleports and no MemoryStore.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevConfig = require(ReplicatedStorage.Shared.Config.DevConfig)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.LobbyConfig)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local RequestGuard = require(script.Parent.Parent.Utility.RequestGuard)
local LobbyService = require(script.Parent.LobbyService)
local MatchmakingHeartbeat = require(script.Parent.MatchmakingHeartbeat)
local MatchmakingSearch = require(script.Parent.MatchmakingSearch)
local MatchmakingTeleporter = require(script.Parent.MatchmakingTeleporter)
local RoomRegistryService = require(script.Parent.RoomRegistryService)
local ServerKindService = require(script.Parent.ServerKindService)

type RoomInfo = RoomRegistryService.RoomInfo
type LobbyStatus = Remotes.LobbyStatus
type LobbyError = Remotes.LobbyError

type LobbyRequest =
	{ Kind: "Public" }
	| { Kind: "Create" }
	| { Kind: "Join", Code: string }
	| { Kind: "Dev", IsPrivate: boolean, Setup: DevConfig.DevSetup }

local MAX_CODE_INPUT = 32 -- Bytes. Leaves room for spaces around the code
-- Seconds between rounds of teleports for players whose match is over and could not leave.
local RETURN_ROUND_DELAY = 15

local PROGRESS_STATUS: { [string]: LobbyStatus } = {
	Public = "Searching",
	Create = "Creating",
	Join = "Joining",
	Dev = "Creating",
}

local MatchmakingService = {}

local started = false
local serverKind: ServerKindService.ServerKind = "Lobby"
local roomReadyCallback: ((RoomInfo) -> ())? = nil
local roomClosedCallback: (() -> ())? = nil

-- Lobby server: last status of each player with a request in progress.
local activeRequests: { [Player]: LobbyStatus } = {}
-- Match server: players on their way to the lobby.
local returning: { [Player]: boolean } = {}
-- Match server: players who cannot stay, so their return is repeated until they are gone.
local mustReturn: { [Player]: boolean } = {}
-- LocalStudio: the open room.
local localRoom: RoomInfo? = nil

local statusRemote: RemoteEvent

local function isHere(player: Player): boolean
	return player.Parent == Players
end

local function sendStatus(player: Player, status: LobbyStatus, lobbyError: LobbyError?)
	if isHere(player) then
		statusRemote:FireClient(player, status, lobbyError)
	end
end

-- Lobby server ---------------------------------------------------------------------------------

local function setRequestStatus(player: Player, status: LobbyStatus)
	if isHere(player) then
		activeRequests[player] = status
		sendStatus(player, status)
	end
end

local function findRoom(player: Player, request: LobbyRequest): (RoomInfo?, LobbyError?)
	if request.Kind == "Public" then
		return MatchmakingSearch.FindPublicMatch(player.UserId)
	elseif request.Kind == "Create" then
		return MatchmakingSearch.CreatePrivateRoom(player.UserId)
	elseif request.Kind == "Dev" then
		return MatchmakingSearch.CreateDevRoom(player.UserId, request.IsPrivate, request.Setup)
	end
	return MatchmakingSearch.JoinPrivateRoom(player.UserId, request.Code)
end

-- Yields until the player leaves or the request fails. Returns the error, or nil if they left.
local function runRequest(player: Player, request: LobbyRequest): LobbyError?
	local room, findError = findRoom(player, request)
	if not room then
		return findError or "ServiceUnavailable"
	end
	if not isHere(player) then
		RoomRegistryService.ReleaseSeat(room.ServerId, player.UserId)
		return nil
	end

	setRequestStatus(player, "Teleporting")
	local outcome = MatchmakingTeleporter.SendToMatch(player, room.ServerId, function()
		-- Renews the claim, and stops if the match closed in the meantime.
		return RoomRegistryService.ClaimSeat(room, player.UserId, true) == "Claimed"
	end)
	if outcome == "Left" then
		-- Teleported or quit: the server cannot tell which. The claim ends when the player
		-- arrives, or expires.
		return nil
	elseif outcome == "TimedOut" then
		-- The teleport may still happen, so the seat is left to expire.
		return "TeleportFailed"
	end
	RoomRegistryService.ReleaseSeat(room.ServerId, player.UserId)
	return if outcome == "Full" then "RoomFull" else "TeleportFailed"
end

local function handleLobbyRequest(player: Player, request: LobbyRequest)
	local currentStatus = activeRequests[player]
	if currentStatus then
		sendStatus(player, "Failed", "Busy")
		-- The first request goes on, so put the menu back on its progress.
		sendStatus(player, currentStatus)
		return
	end

	setRequestStatus(player, PROGRESS_STATUS[request.Kind])
	-- Protected so that an unexpected error cannot leave the player busy forever.
	local ok, result = pcall(runRequest, player, request)
	activeRequests[player] = nil
	if not ok then
		warn(`[Matchmaking] Lobby request failed: {result}`)
		sendStatus(player, "Failed", "ServiceUnavailable")
	elseif result then
		sendStatus(player, "Failed", result :: LobbyError)
	end
end

-- LocalStudio ----------------------------------------------------------------------------------

local function openLocalRoom(isPrivate: boolean, setup: DevConfig.DevSetup?)
	local room: RoomInfo = {
		ServerId = "",
		IsPrivate = isPrivate,
		Code = if isPrivate then RoomRegistryService.GenerateCode() else "",
		Dev = setup,
	}
	localRoom = room
	-- Deferred, like closing, so the two callbacks always run in the order they were asked for.
	if roomReadyCallback then
		task.defer(roomReadyCallback, room)
	end
end

local function closeLocalRoom()
	if not localRoom then
		return
	end
	localRoom = nil
	-- Deferred: MatchService can be the caller, and it resets itself in this callback.
	if roomClosedCallback then
		task.defer(roomClosedCallback)
	end
	for _, player in Players:GetPlayers() do
		sendStatus(player, "Idle")
	end
end

-- Every player on a LocalStudio server is in its room, so joining an open room needs no action.
local function handleLocalRequest(player: Player, request: LobbyRequest)
	sendStatus(player, PROGRESS_STATUS[request.Kind])
	local room = localRoom
	if request.Kind == "Join" then
		if not room or room.Code ~= request.Code then
			sendStatus(player, "Failed", "RoomNotFound")
			return
		end
	elseif not room then
		if request.Kind == "Dev" then
			openLocalRoom(request.IsPrivate, request.Setup)
		else
			openLocalRoom(request.Kind == "Create", nil)
		end
	elseif request.Kind ~= "Public" or room.IsPrivate or room.Dev then
		-- Another test client already opened a different room, and there is only one.
		sendStatus(player, "Failed", "Busy")
		return
	end
	sendStatus(player, "Idle")
end

-- Match server ---------------------------------------------------------------------------------

local function returnPlayers(players: { Player })
	local leaving = {}
	for _, player in players do
		if isHere(player) and not returning[player] then
			returning[player] = true
			table.insert(leaving, player)
			sendStatus(player, "Teleporting")
		end
	end
	if #leaving == 0 then
		return
	end

	MatchmakingTeleporter.SendToLobby(leaving, function(player, outcome)
		returning[player] = nil
		if outcome == "Left" or not isHere(player) then
			return
		end
		sendStatus(player, "Failed", "TeleportFailed")
		if mustReturn[player] then
			task.wait(RETURN_ROUND_DELAY)
			returnPlayers({ player })
		end
	end)
end

-- A player can arrive after their claim expired and someone else took the seat. Players with a seat
-- who load in after the vote stay: MapService takes them to the map.
local function checkArrival(player: Player)
	if #Players:GetPlayers() > RoomRegistryService.GetMaxSeats() then
		MatchmakingService.ReturnToLobby({ player })
	end
end

local function startMatchServer()
	local ok, foundRoom = RoomRegistryService.GetRoom(game.PrivateServerId)
	local room: RoomInfo
	if foundRoom then
		room = foundRoom
		MatchmakingHeartbeat.Start(room)
	else
		-- Fallback: run a public match that is never published. The players here can play, nobody
		-- else is sent here by the public search, and everyone goes back to the lobby at the end.
		-- It must not be published: it could overwrite the entry of a private room.
		warn(`[Matchmaking] Room {if ok then "not found" else "lookup failed"}: running an unlisted match`)
		room = { ServerId = game.PrivateServerId, IsPrivate = false, Code = "" } :: RoomInfo
	end

	Players.PlayerAdded:Connect(checkArrival)
	if roomReadyCallback then
		roomReadyCallback(room :: RoomInfo)
	end
end

-- Requests -------------------------------------------------------------------------------------

local function onLobbyRequest(player: Player, request: LobbyRequest)
	local spot: LobbyConfig.SpotKind = if request.Kind == "Public" then "Public" else "Private"
	if serverKind ~= "Match" and not activeRequests[player] and not LobbyService.IsAtSpot(player, spot) then
		sendStatus(player, "Failed", "TooFar")
	elseif serverKind == "Lobby" then
		handleLobbyRequest(player, request)
	elseif serverKind == "LocalStudio" then
		handleLocalRequest(player, request)
	else
		sendStatus(player, "Failed", "ServiceUnavailable")
	end
end

-- A client that asks too often still gets an answer, so its menu cannot wait forever.
local function answerThrottled(player: Player)
	local currentStatus = activeRequests[player]
	if currentStatus then
		sendStatus(player, currentStatus)
	else
		sendStatus(player, "Failed", "Busy")
	end
end

local function connectRequests()
	local publicGuard = RequestGuard.new(MatchConfig.Requests.LobbyInterval)
	local createGuard = RequestGuard.new(MatchConfig.Requests.LobbyInterval)
	local joinGuard = RequestGuard.new(MatchConfig.Requests.LobbyInterval)
	local returnGuard = RequestGuard.new(MatchConfig.Requests.LobbyInterval)

	Remotes.Get("RequestPublicMatch").OnServerEvent:Connect(function(player)
		if publicGuard:Allow(player) then
			onLobbyRequest(player, { Kind = "Public" })
		else
			answerThrottled(player)
		end
	end)

	Remotes.Get("RequestCreateRoom").OnServerEvent:Connect(function(player)
		if createGuard:Allow(player) then
			onLobbyRequest(player, { Kind = "Create" })
		else
			answerThrottled(player)
		end
	end)

	Remotes.Get("RequestJoinRoom").OnServerEvent:Connect(function(player, rawCode: unknown)
		if not joinGuard:Allow(player) then
			answerThrottled(player)
			return
		end
		local text = RequestGuard.ReadString(rawCode, MAX_CODE_INPUT)
		local code = if text then RoomRegistryService.NormalizeCode(text) else nil
		if code then
			onLobbyRequest(player, { Kind = "Join", Code = code })
		elseif activeRequests[player] then
			answerThrottled(player)
		else
			sendStatus(player, "Failed", "InvalidCode")
		end
	end)

	Remotes.Get("RequestReturnToLobby").OnServerEvent:Connect(function(player)
		if not returnGuard:Allow(player) then
			return
		end
		if serverKind == "Match" then
			if returning[player] then
				sendStatus(player, "Teleporting")
			else
				returnPlayers({ player })
			end
		elseif serverKind == "LocalStudio" then
			closeLocalRoom()
		end
		-- On a lobby server the player is already there: ignored.
	end)
end

-- Public interface -----------------------------------------------------------------------------

-- Called when this server has a room to run: once on a match server, and each time a room opens
-- in a LocalStudio server. Set it before Start.
function MatchmakingService.OnRoomReady(callback: (RoomInfo) -> ())
	roomReadyCallback = callback
end

-- Called when the room is over and the server goes back to being a lobby. Only happens in a
-- LocalStudio server. Set it before Start.
function MatchmakingService.OnRoomClosed(callback: () -> ())
	roomClosedCallback = callback
end

-- Sends players from a match to the lobby, and keeps trying until they are gone. In a
-- LocalStudio server nobody teleports: the whole room closes instead. Does nothing on a lobby.
function MatchmakingService.ReturnToLobby(players: { Player })
	if serverKind == "LocalStudio" then
		closeLocalRoom()
	elseif serverKind == "Match" then
		for _, player in players do
			if isHere(player) then
				mustReturn[player] = true
			end
		end
		returnPlayers(players)
	end
end

-- Opens a test match for a developer and sends them there. DevService checks who may ask. Yields.
function MatchmakingService.OpenDevRoom(player: Player, isPrivate: boolean, setup: DevConfig.DevSetup)
	local request: LobbyRequest = { Kind = "Dev", IsPrivate = isPrivate, Setup = setup }
	if serverKind == "Lobby" then
		handleLobbyRequest(player, request)
	elseif serverKind == "LocalStudio" then
		handleLocalRequest(player, request)
	end
end

function MatchmakingService.Start()
	if started then
		return
	end
	started = true
	serverKind = ServerKindService.GetKind()
	statusRemote = Remotes.Get("LobbyStatus")

	Players.PlayerRemoving:Connect(function(player)
		activeRequests[player] = nil
		returning[player] = nil
		mustReturn[player] = nil
	end)
	if serverKind ~= "LocalStudio" then
		MatchmakingTeleporter.Start()
	end
	connectRequests()

	if serverKind == "Match" then
		-- The lookup yields, and the other services must not wait for it.
		task.spawn(startMatchServer)
	end
end

return MatchmakingService
