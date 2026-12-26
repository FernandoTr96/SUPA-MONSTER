--!strict
-- Takes players from the lobby to a match server and back. Answers the lobby requests and
-- reports their progress through the LobbyStatus remote.
-- MatchService depends on this module, never the other way: it learns about rooms through the
-- callbacks below.
-- STUB: built in feature/lobby-matchmaking. Here, Studio opens a private room by itself so that
-- MatchService can be tested without the lobby.

local RunService = game:GetService("RunService")

local RoomRegistryService = require(script.Parent.RoomRegistryService)

type RoomInfo = RoomRegistryService.RoomInfo

local MatchmakingService = {}

local roomReadyCallback: ((RoomInfo) -> ())? = nil
local roomClosedCallback: (() -> ())? = nil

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

-- Sends players from a match to the lobby. In a LocalStudio server nobody teleports: the whole
-- room closes instead.
function MatchmakingService.ReturnToLobby(_players: { Player })
	if roomClosedCallback then
		roomClosedCallback()
	end
end

function MatchmakingService.Start()
	if RunService:IsStudio() and roomReadyCallback then
		task.defer(roomReadyCallback, { ServerId = "", IsPrivate = true, Code = "STUDIO" })
	end
end

return MatchmakingService
