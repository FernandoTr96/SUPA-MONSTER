--!strict
-- Client entry point. Starts controllers in an explicit order; holds no game logic.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Shared modules require their children directly, so wait until everything has replicated.
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Simulation = require(ReplicatedStorage.Shared.Simulation)
local CameraSmoothingController = require(script.Parent.Controllers.CameraSmoothingController)
local CursorController = require(script.Parent.Controllers.CursorController)
local DashCooldownController = require(script.Parent.Controllers.DashCooldownController)
local FirstPersonArmsController = require(script.Parent.Controllers.FirstPersonArmsController)
local SlideCameraController = require(script.Parent.Controllers.SlideCameraController)
local SpeedFovController = require(script.Parent.Controllers.SpeedFovController)

Simulation.Start()
CursorController.Start()
CameraSmoothingController.Start()
SpeedFovController.Start()
SlideCameraController.Start()
FirstPersonArmsController.Start()
DashCooldownController.Start()

print(string.format("[%s] Client started (v%s)", GameConfig.Name, GameConfig.Version))
