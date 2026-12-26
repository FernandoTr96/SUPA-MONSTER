--!strict
-- Says what this server is for. Normal servers are the lobby; reserved servers run one match.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)

-- LocalStudio: one Studio server that is the lobby and then the match, without teleports.
export type ServerKind = "Lobby" | "Match" | "LocalStudio"

local ServerKindService = {}

function ServerKindService.GetKind(): ServerKind
	if RunService:IsStudio() and MatchConfig.Studio.LocalMatch then
		return "LocalStudio"
	end
	-- Reserved servers have an id and no owner. A player's own private server has an owner.
	if game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then
		return "Match"
	end
	return "Lobby"
end

return ServerKindService
