--!strict
-- Rooms shared between servers through MemoryStore: room codes, room types, seats and the list of
-- open public matches. Used only by the matchmaking modules.
--
-- Three structures:
--   Rooms        server id -> RoomRecord. The truth about a room; seats are claimed here.
--   Codes        room code -> server id.
--   PublicIndex  server id, sorted by seats taken. Only a hint of where to look for a match: it
--                can be a few seconds old, so a seat always has to be claimed in Rooms.
--
-- Everything expires. A live match server refreshes its entries with PublishRoom, so a crashed
-- server disappears by itself. Until then its id still works: teleporting to the id of a
-- reserved server that is gone starts a new server with the same id.

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevConfig = require(ReplicatedStorage.Shared.Config.DevConfig)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)

-- Change the version when the stored format changes, so old and new servers never mix.
local ROOMS_NAME = "MatchRooms_v1"
local CODES_NAME = "MatchRoomCodes_v1"
local PUBLIC_INDEX_NAME = "MatchPublicIndex_v1"
local POINTERS_NAME = "MatchPointers_v1"
local FILLING_MATCH_KEY = "FillingPublicMatch"

-- Seconds. Life of a room and its code after the last write. This is also how long an empty
-- private room can still be joined with its code.
local ROOM_TTL = 120
local INDEX_TTL = 50 -- Longer than two heartbeats of a match server
-- Shorter than ROOM_TTL, so a closed match is still known to be closed while the pointer names it.
local FILLING_MATCH_TTL = 60
local CLAIM_TTL = 60 -- Time a player has to arrive before the seat is free again

local MAX_ATTEMPTS = 3
local FIRST_RETRY_DELAY = 0.5 -- Doubles after each attempt

local MAX_LISTED_MATCHES = 10 -- GetRangeAsync costs one request unit per item
local MAX_CODE_ATTEMPTS = 5

export type RoomInfo = {
	ServerId: string, -- The reserved server's id (TeleportOptions.ReservedServerId)
	IsPrivate: boolean,
	Code: string, -- "" for a public match
	Dev: DevConfig.DevSetup?, -- A developer's test match. Never listed for other players
}

type RoomRecord = {
	IsPrivate: boolean,
	Code: string,
	Dev: DevConfig.DevSetup?,
	Open: boolean, -- Whether new seats can be claimed
	PlayerCount: number, -- Players on the match server at its last publish
	Claims: { [string]: number }, -- User id -> os.time() when the seat of a travelling player expires
}

-- Closed: the match takes no more players. Error: MemoryStore did not answer.
export type ClaimResult = "Claimed" | "Full" | "Closed" | "NotFound" | "Error"

local RoomRegistryService = {}

local random = Random.new()

-- The service is only reached from these functions, so a LocalStudio server never touches it.
local function getRooms(): MemoryStoreHashMap
	return MemoryStoreService:GetHashMap(ROOMS_NAME)
end

local function getCodes(): MemoryStoreHashMap
	return MemoryStoreService:GetHashMap(CODES_NAME)
end

local function getPublicIndex(): MemoryStoreSortedMap
	return MemoryStoreService:GetSortedMap(PUBLIC_INDEX_NAME)
end

-- Runs a MemoryStore call, retrying a few times. Returns false if every attempt failed. A failed
-- call may still have been applied, so every write here is safe to repeat.
local function callWithRetries(description: string, call: () -> any): (boolean, any)
	local retryDelay = FIRST_RETRY_DELAY
	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(call)
		if ok then
			return true, result
		end
		warn(`[RoomRegistry] {description} failed ({attempt}/{MAX_ATTEMPTS}): {result}`)
		if attempt < MAX_ATTEMPTS then
			task.wait(retryDelay)
			retryDelay *= 2
		end
	end
	return false, nil
end

local function countClaims(claims: { [string]: number }): number
	local count = 0
	for _ in claims do
		count += 1
	end
	return count
end

-- A copy without the expired claims.
local function getActiveClaims(record: RoomRecord): { [string]: number }
	local now = os.time()
	local active = {}
	for userId, expiresAt in record.Claims do
		if expiresAt > now then
			active[userId] = expiresAt
		end
	end
	return active
end

-- Lists the match while it has free seats, and removes it otherwise.
local function updatePublicIndex(serverId: string, isOpen: boolean, seatsTaken: number)
	callWithRetries("Update public index", function()
		if isOpen and seatsTaken < RoomRegistryService.GetMaxSeats() then
			getPublicIndex():SetAsync(serverId, true, INDEX_TTL, seatsTaken)
		else
			getPublicIndex():RemoveAsync(serverId)
		end
		return nil
	end)
end

-- Links the code to the room. False if another room has it; nil if MemoryStore did not answer.
-- Also used to refresh the code of a live room.
local function reserveCode(code: string, serverId: string): boolean?
	local reserved = false
	local ok = callWithRetries("Reserve room code", function()
		return getCodes():UpdateAsync(code, function(owner: any): any
			reserved = owner == nil or owner == serverId
			return if reserved then serverId else nil
		end, ROOM_TTL)
	end)
	if not ok then
		return nil
	end
	return reserved
end

-- Seats in one match. The place's own server size can be lower than the config.
function RoomRegistryService.GetMaxSeats(): number
	return math.min(MatchConfig.MaxPlayers, Players.MaxPlayers)
end

function RoomRegistryService.CreateServerId(): string
	return HttpService:GenerateGUID(false)
end

-- A random code. Not checked for collisions: CreatePrivateRoom does that.
function RoomRegistryService.GenerateCode(): string
	local alphabet = MatchConfig.RoomCode.Alphabet
	local characters = table.create(MatchConfig.RoomCode.Length)
	for index = 1, MatchConfig.RoomCode.Length do
		local position = random:NextInteger(1, #alphabet)
		characters[index] = string.sub(alphabet, position, position)
	end
	return table.concat(characters)
end

-- The code a player typed, trimmed and in upper case, or nil if it cannot be a room code.
function RoomRegistryService.NormalizeCode(text: string): string?
	local code = string.upper(string.match(text, "^%s*(.-)%s*$") or "")
	if #code ~= MatchConfig.RoomCode.Length then
		return nil
	end
	for index = 1, #code do
		if not string.find(MatchConfig.RoomCode.Alphabet, string.sub(code, index, index), 1, true) then
			return nil
		end
	end
	return code
end

-- Reserves a unique code for a new private room, or nil if MemoryStore did not answer. The room
-- itself is stored by the first ClaimSeat.
function RoomRegistryService.CreatePrivateRoom(): RoomInfo?
	local serverId = RoomRegistryService.CreateServerId()
	for _ = 1, MAX_CODE_ATTEMPTS do
		local code = RoomRegistryService.GenerateCode()
		local reserved = reserveCode(code, serverId)
		if reserved == nil then
			return nil
		elseif reserved then
			return { ServerId = serverId, IsPrivate = true, Code = code }
		end
	end
	warn("[RoomRegistry] No free room code found")
	return nil
end

-- First value: whether MemoryStore answered. Second: the server id, or nil if no room has the code.
function RoomRegistryService.FindServerByCode(code: string): (boolean, string?)
	local ok, serverId = callWithRetries("Find room code", function()
		return getCodes():GetAsync(code)
	end)
	return ok, serverId
end

-- First value: whether MemoryStore answered. Second: the room, or nil if it does not exist.
function RoomRegistryService.GetRoom(serverId: string): (boolean, RoomInfo?)
	local ok, record: RoomRecord? = callWithRetries("Get room", function()
		return getRooms():GetAsync(serverId)
	end)
	if not record then
		return ok, nil
	end
	return ok, { ServerId = serverId, IsPrivate = record.IsPrivate, Code = record.Code, Dev = record.Dev }
end

-- Server ids of public matches that probably have free seats, fullest first so matches fill up
-- instead of splitting the players. nil if MemoryStore did not answer.
function RoomRegistryService.ListOpenPublicMatches(): { string }?
	local ok, items = callWithRetries("List public matches", function()
		return getPublicIndex():GetRangeAsync(Enum.SortDirection.Descending, MAX_LISTED_MATCHES)
	end)
	if not ok then
		return nil
	end
	local serverIds = {}
	for _, item in items do
		table.insert(serverIds, item.key)
	end
	return serverIds
end

-- The new public match that searching players should share. All lobby servers agree on it through
-- one key, so players who search at the same moment do not each open their own match. A new one
-- replaces it only if the caller already failed to get a seat there (rejectedIds).
-- nil if MemoryStore did not answer.
function RoomRegistryService.GetFillingPublicMatch(rejectedIds: { [string]: boolean }): string?
	local newId = RoomRegistryService.CreateServerId()
	local chosenId = newId
	local ok = callWithRetries("Open public match", function()
		return MemoryStoreService:GetHashMap(POINTERS_NAME):UpdateAsync(FILLING_MATCH_KEY, function(currentId: any): any
			if currentId ~= nil and not rejectedIds[currentId] then
				chosenId = currentId
				return nil -- Keep it, and do not extend its life
			end
			chosenId = newId
			return newId
		end, FILLING_MATCH_TTL)
	end)
	return if ok then chosenId else nil
end

-- Takes a seat for a player about to teleport. Repeating it renews the player's claim. With
-- mayCreate the room is stored if it does not exist yet; the claim is what opens a new room.
function RoomRegistryService.ClaimSeat(room: RoomInfo, userId: number, mayCreate: boolean): ClaimResult
	local userKey = tostring(userId)
	local maxSeats = RoomRegistryService.GetMaxSeats()
	local result: ClaimResult = "Error"
	local seatsTaken = 0

	local ok = callWithRetries("Claim seat", function()
		-- MemoryStore calls this again if another server changed the room at the same time.
		return getRooms():UpdateAsync(room.ServerId, function(old: any): any
			local record: RoomRecord? = old
			if not record then
				if not mayCreate then
					result = "NotFound"
					return nil
				end
				record = {
					IsPrivate = room.IsPrivate,
					Code = room.Code,
					Dev = room.Dev,
					Open = true,
					PlayerCount = 0,
					Claims = {},
				}
			end
			assert(record)

			if record.IsPrivate ~= room.IsPrivate or record.Code ~= room.Code then
				result = "NotFound"
				return nil
			end
			if not record.Open then
				result = "Closed"
				return nil
			end

			local claims = getActiveClaims(record)
			local othersTaken = record.PlayerCount + countClaims(claims)
			if claims[userKey] then
				othersTaken -= 1
			end
			if othersTaken >= maxSeats then
				result = "Full"
				return nil
			end

			claims[userKey] = os.time() + CLAIM_TTL
			seatsTaken = othersTaken + 1
			result = "Claimed"
			return {
				IsPrivate = record.IsPrivate,
				Code = record.Code,
				Dev = record.Dev,
				Open = true,
				PlayerCount = record.PlayerCount,
				Claims = claims,
			}
		end, ROOM_TTL)
	end)
	if not ok then
		return "Error"
	end

	if result == "Claimed" and not room.IsPrivate and not room.Dev then
		updatePublicIndex(room.ServerId, true, seatsTaken)
	end
	return result
end

-- Gives back the seat of a player who will not arrive. If this fails, the claim expires by itself.
function RoomRegistryService.ReleaseSeat(serverId: string, userId: number)
	local userKey = tostring(userId)
	callWithRetries("Release seat", function()
		return getRooms():UpdateAsync(serverId, function(old: any): any
			local record: RoomRecord? = old
			if not record or not record.Claims[userKey] then
				return nil
			end
			local claims = getActiveClaims(record)
			claims[userKey] = nil
			return {
				IsPrivate = record.IsPrivate,
				Code = record.Code,
				Dev = record.Dev,
				Open = record.Open,
				PlayerCount = record.PlayerCount,
				Claims = claims,
			}
		end, ROOM_TTL)
	end)
end

-- Heartbeat of a live match server: stores who is there and whether more can come, and renews
-- the expiry of the room, its code and its place in the public list. isOpen = nil keeps the
-- stored value.
function RoomRegistryService.PublishRoom(room: RoomInfo, userIds: { number }, isOpen: boolean?)
	local seatsTaken = 0
	local open = true
	local ok = callWithRetries("Publish room", function()
		return getRooms():UpdateAsync(room.ServerId, function(old: any): any
			local record: RoomRecord? = old
			local claims: { [string]: number } = if record then getActiveClaims(record) else {}
			-- These players have arrived, so they no longer need a claim.
			for _, userId in userIds do
				claims[tostring(userId)] = nil
			end
			open = if isOpen ~= nil then isOpen elseif record then record.Open else true
			seatsTaken = #userIds + countClaims(claims)
			return {
				IsPrivate = room.IsPrivate,
				Code = room.Code,
				Dev = room.Dev,
				Open = open,
				PlayerCount = #userIds,
				Claims = claims,
			}
		end, ROOM_TTL)
	end)

	if room.IsPrivate then
		if reserveCode(room.Code, room.ServerId) == false then
			warn("[RoomRegistry] The code of this room now belongs to another room")
		end
	elseif ok and not room.Dev then
		updatePublicIndex(room.ServerId, open, seatsTaken)
	end
end

return RoomRegistryService
