--!strict
-- Finds the room for a lobby request and claims a seat in it. Runs on lobby servers and is used
-- only by MatchmakingService. Every function yields, and returns the room with a claimed seat or
-- the reason it failed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevConfig = require(ReplicatedStorage.Shared.Config.DevConfig)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local RoomRegistryService = require(script.Parent.RoomRegistryService)

type RoomInfo = RoomRegistryService.RoomInfo
type LobbyError = Remotes.LobbyError

-- New matches to try before giving up. More than one is needed only if many players search at once
-- and the shared new match fills up first.
local MAX_NEW_MATCHES = 4

local MatchmakingSearch = {}

local function createPublicRoom(serverId: string): RoomInfo
	return { ServerId = serverId, IsPrivate = false, Code = "" }
end

function MatchmakingSearch.FindPublicMatch(userId: number): (RoomInfo?, LobbyError?)
	local listedIds = RoomRegistryService.ListOpenPublicMatches()
	if not listedIds then
		return nil, "ServiceUnavailable"
	end

	local rejectedIds: { [string]: boolean } = {}
	for _, serverId in listedIds do
		local room = createPublicRoom(serverId)
		local result = RoomRegistryService.ClaimSeat(room, userId, false)
		if result == "Claimed" then
			return room, nil
		elseif result == "Error" then
			return nil, "ServiceUnavailable"
		elseif result ~= "NotFound" then
			rejectedIds[serverId] = true
		end
	end

	-- Nothing open: share a new match with everyone else who is searching right now.
	for _ = 1, MAX_NEW_MATCHES do
		local serverId = RoomRegistryService.GetFillingPublicMatch(rejectedIds)
		if not serverId then
			return nil, "ServiceUnavailable"
		end
		local room = createPublicRoom(serverId)
		local result = RoomRegistryService.ClaimSeat(room, userId, true)
		if result == "Claimed" then
			return room, nil
		elseif result == "Error" then
			return nil, "ServiceUnavailable"
		end
		rejectedIds[serverId] = true
	end
	return nil, "ServiceUnavailable"
end

function MatchmakingSearch.CreatePrivateRoom(userId: number): (RoomInfo?, LobbyError?)
	local room = RoomRegistryService.CreatePrivateRoom()
	if room and RoomRegistryService.ClaimSeat(room, userId, true) == "Claimed" then
		return room, nil
	end
	return nil, "ServiceUnavailable"
end

-- A private one gets a code, so the developer can bring testers.
function MatchmakingSearch.CreateDevRoom(userId: number, isPrivate: boolean, setup: DevConfig.DevSetup): (RoomInfo?, LobbyError?)
	local room: RoomInfo? = if isPrivate
		then RoomRegistryService.CreatePrivateRoom()
		else createPublicRoom(RoomRegistryService.CreateServerId())
	if room then
		room.Dev = setup
		if RoomRegistryService.ClaimSeat(room, userId, true) == "Claimed" then
			return room, nil
		end
	end
	return nil, "ServiceUnavailable"
end

-- code: already normalized.
function MatchmakingSearch.JoinPrivateRoom(userId: number, code: string): (RoomInfo?, LobbyError?)
	local ok, serverId = RoomRegistryService.FindServerByCode(code)
	if not ok then
		return nil, "ServiceUnavailable"
	elseif not serverId then
		return nil, "RoomNotFound"
	end

	local room: RoomInfo = { ServerId = serverId, IsPrivate = true, Code = code }
	local result = RoomRegistryService.ClaimSeat(room, userId, false)
	if result == "Claimed" then
		return room, nil
	elseif result == "Full" then
		return nil, "RoomFull"
	elseif result == "Error" then
		return nil, "ServiceUnavailable"
	end
	return nil, "RoomNotFound"
end

return MatchmakingSearch
