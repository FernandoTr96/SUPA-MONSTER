--!strict
-- Rooms shared between servers through MemoryStore: room codes, room types and the list of open
-- public matches. Used only by MatchmakingService.
-- STUB: built in feature/lobby-matchmaking.

export type RoomInfo = {
	ServerId: string, -- The reserved server's id (TeleportOptions.ReservedServerId)
	IsPrivate: boolean,
	Code: string, -- "" for a public match
}

local RoomRegistryService = {}

return RoomRegistryService
