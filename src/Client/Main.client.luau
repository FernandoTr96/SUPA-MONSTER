--!strict
-- Client entry point. Starts controllers in an explicit order; holds no game logic.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Shared modules require their children directly, so wait until everything has replicated.
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Simulation = require(ReplicatedStorage.Shared.Simulation)

Simulation.Start()

print(string.format("[%s] Client started (v%s)", GameConfig.Name, GameConfig.Version))
