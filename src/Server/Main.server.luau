--!strict
-- Server entry point. Starts services in an explicit order; holds no game logic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Simulation = require(ReplicatedStorage.Shared.Simulation)
local CharacterService = require(script.Parent.Services.CharacterService)
local DevService = require(script.Parent.Services.DevService)
local FaceService = require(script.Parent.Services.FaceService)
local GrabService = require(script.Parent.Services.GrabService)
local LobbyService = require(script.Parent.Services.LobbyService)
local MatchmakingService = require(script.Parent.Services.MatchmakingService)
local MatchService = require(script.Parent.Services.MatchService)
local MonkeyBodyService = require(script.Parent.Services.MonkeyBodyService)
local MonsterService = require(script.Parent.Services.MonsterService)
local RoleService = require(script.Parent.Services.RoleService)
local SkinService = require(script.Parent.Services.SkinService)
local ThrowService = require(script.Parent.Services.ThrowService)
local VoiceService = require(script.Parent.Services.VoiceService)

local serverSize = GameConfig.ServerSize
if Players.MaxPlayers < serverSize.Min or Players.MaxPlayers > serverSize.Max then
	warn(
		string.format(
			"[%s] Server size is %d, expected %d to %d. Change it in the experience settings.",
			GameConfig.Name,
			Players.MaxPlayers,
			serverSize.Min,
			serverSize.Max
		)
	)
end

-- Replicated objects first: services and clients look for them.
Remotes.Create()
MatchState.Create()
-- As early as possible, so the first characters already spawn in the lobby.
LobbyService.Start()
-- Before the simulation, so the first character already gets the jump and collision settings.
CharacterService.Start()
RoleService.Start()
SkinService.Start()
FaceService.Start()
MonkeyBodyService.Start()
MonsterService.Start()
GrabService.Start()
ThrowService.Start()
Simulation.Start()

-- MatchService registers its room callbacks before matchmaking can call them.
MatchService.Start()
DevService.Start()
MatchmakingService.Start()
-- Last: only cosmetic, so a problem here cannot stop the game from starting.
VoiceService.Start()

print(string.format("[%s] Server started (v%s)", GameConfig.Name, GameConfig.Version))
