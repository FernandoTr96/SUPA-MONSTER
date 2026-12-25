--!strict
-- Server entry point. Starts services in an explicit order; holds no game logic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Simulation = require(ReplicatedStorage.Shared.Simulation)
local CharacterService = require(script.Parent.Services.CharacterService)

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

-- Before the simulation, so the first character already gets the jump and collision settings.
CharacterService.Start()
Simulation.Start()

print(string.format("[%s] Server started (v%s)", GameConfig.Name, GameConfig.Version))
