--!strict
-- The lobby and match RemoteEvents: one list of names, created by the server and found by clients.
-- Requests go client to server and carry no results. The server validates every argument.
--
--   RequestPublicMatch()          find or open a public match
--   RequestCreateRoom()           create a private room
--   RequestJoinRoom(code)         join a private room by its code
--   RequestReturnToLobby()        leave the match
--   CastVote(mapId)               vote for a map, or change the vote
--   DevRequest(action, ...)       test tools, only accepted from developers (DevService)
--   SetVoiceEffect(isAccepted)    allow or refuse the squirrel voice on the player's own voice
--   ThrowImpact(victim, position, normal, speed)   server to clients: a thrown body hit something
--   DevAccess()                   server to client: this player is a developer
--   LobbyStatus(status, error?)   server to client: progress of the player's lobby request

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "MatchRemotes"
local WAIT_TIMEOUT = 30

export type RemoteName =
	"RequestPublicMatch"
	| "RequestCreateRoom"
	| "RequestJoinRoom"
	| "RequestReturnToLobby"
	| "CastVote"
	| "DevRequest"
	| "SetVoiceEffect"
	| "ThrowImpact"
	| "DevAccess"
	| "LobbyStatus"

-- Idle: nothing in progress. Failed: comes with a LobbyError; the player can try again.
export type LobbyStatus = "Idle" | "Searching" | "Creating" | "Joining" | "Teleporting" | "Failed"

-- TooFar: the character is not at the lobby spot the request belongs to.
export type LobbyError =
	"InvalidCode"
	| "RoomNotFound"
	| "RoomFull"
	| "ServiceUnavailable"
	| "TeleportFailed"
	| "Busy"
	| "TooFar"

local NAMES: { RemoteName } = {
	"RequestPublicMatch",
	"RequestCreateRoom",
	"RequestJoinRoom",
	"RequestReturnToLobby",
	"CastVote",
	"DevRequest",
	"SetVoiceEffect",
	"ThrowImpact",
	"DevAccess",
	"LobbyStatus",
}

local Remotes = {}

-- Server only. Call once, before any service starts.
function Remotes.Create()
	assert(RunService:IsServer(), "Remotes.Create is server only")
	assert(not ReplicatedStorage:FindFirstChild(FOLDER_NAME), "Remotes.Create was called twice")

	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

-- On the client this can wait for replication.
function Remotes.Get(name: RemoteName): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, WAIT_TIMEOUT)
	assert(folder, `{FOLDER_NAME} is missing: did the server call Remotes.Create?`)
	local remote = folder:WaitForChild(name, WAIT_TIMEOUT)
	assert(remote and remote:IsA("RemoteEvent"), `RemoteEvent {name} is missing`)
	return remote
end

return Remotes
