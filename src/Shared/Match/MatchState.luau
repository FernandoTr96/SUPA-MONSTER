--!strict
-- State of the match on this server, as attributes on one replicated folder. The server writes
-- it (MatchService, and MonsterService for the monster) and everyone else reads it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)

local FOLDER_NAME = "MatchState"
local WAIT_TIMEOUT = 30
local VOTES_PREFIX = "Votes_"

-- Lobby: no room is open on this server. Waiting: in a room, waiting for players.
export type Phase = "Lobby" | "Waiting" | "Voting" | "Playing" | "Results"

local MatchState = {}

-- TimeLeft while a phase has no countdown, such as Waiting without enough players.
MatchState.NO_TIME_LIMIT = -1

-- Server only. Call once, before any service starts.
function MatchState.Create()
	assert(RunService:IsServer(), "MatchState.Create is server only")
	assert(not ReplicatedStorage:FindFirstChild(FOLDER_NAME), "MatchState.Create was called twice")

	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder:SetAttribute("Phase", "Lobby")
	folder:SetAttribute("TimeLeft", MatchState.NO_TIME_LIMIT)
	folder:SetAttribute("SelectedMap", "")
	folder:SetAttribute("RoomCode", "")
	folder:SetAttribute("IsPrivate", false)
	folder:SetAttribute("MonsterName", "")
	folder:SetAttribute("MonsterUserId", 0)
	folder:SetAttribute("MonsterPick", 0)
	for _, map in MatchConfig.Maps do
		folder:SetAttribute(VOTES_PREFIX .. map.Id, 0)
	end
	folder.Parent = ReplicatedStorage
end

-- For listening with AttributeChanged. On the client this can wait for replication.
function MatchState.GetFolder(): Instance
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, WAIT_TIMEOUT)
	assert(folder, `{FOLDER_NAME} is missing: did the server call MatchState.Create?`)
	return folder
end

function MatchState.GetPhase(): Phase
	return MatchState.GetFolder():GetAttribute("Phase") :: Phase
end

-- Whole seconds left in the phase, or NO_TIME_LIMIT.
function MatchState.GetTimeLeft(): number
	return MatchState.GetFolder():GetAttribute("TimeLeft") :: number
end

-- Id of the winning map, or "" before the vote ends.
function MatchState.GetSelectedMap(): string
	return MatchState.GetFolder():GetAttribute("SelectedMap") :: string
end

-- Code of a private room, or "" for a public match.
function MatchState.GetRoomCode(): string
	return MatchState.GetFolder():GetAttribute("RoomCode") :: string
end

function MatchState.IsPrivate(): boolean
	return MatchState.GetFolder():GetAttribute("IsPrivate") == true
end

function MatchState.GetVotes(mapId: string): number
	return (MatchState.GetFolder():GetAttribute(VOTES_PREFIX .. mapId) :: number?) or 0
end

-- Name to show for the monster of the match, or "" when there is none.
function MatchState.GetMonsterName(): string
	return MatchState.GetFolder():GetAttribute("MonsterName") :: string
end

-- Client only.
function MatchState.IsLocalPlayerMonster(): boolean
	local player = Players.LocalPlayer
	return player ~= nil and MatchState.GetFolder():GetAttribute("MonsterUserId") == player.UserId
end

-- The setters are for MatchService, on the server. SetMonster is for MonsterService.

-- userId is 0 for a bot. MonsterPick goes last and changes every time, so clients can announce the
-- same monster twice in a row.
function MatchState.SetMonster(name: string, userId: number)
	local folder = MatchState.GetFolder()
	folder:SetAttribute("MonsterName", name)
	folder:SetAttribute("MonsterUserId", userId)
	folder:SetAttribute("MonsterPick", (folder:GetAttribute("MonsterPick") :: number) + 1)
end

function MatchState.SetPhase(phase: Phase)
	MatchState.GetFolder():SetAttribute("Phase", phase)
end

function MatchState.SetTimeLeft(seconds: number)
	MatchState.GetFolder():SetAttribute("TimeLeft", seconds)
end

function MatchState.SetSelectedMap(mapId: string)
	MatchState.GetFolder():SetAttribute("SelectedMap", mapId)
end

function MatchState.SetRoom(isPrivate: boolean, code: string)
	local folder = MatchState.GetFolder()
	folder:SetAttribute("IsPrivate", isPrivate)
	folder:SetAttribute("RoomCode", code)
end

-- For a developer's test match: who controls it and how many bots it has. nil clears both.
function MatchState.SetDev(ownerId: number?, botCount: number?)
	local folder = MatchState.GetFolder()
	folder:SetAttribute("DevBots", botCount)
	folder:SetAttribute("DevOwnerId", ownerId)
end

function MatchState.SetVotes(mapId: string, count: number)
	MatchState.GetFolder():SetAttribute(VOTES_PREFIX .. mapId, count)
end

return MatchState
