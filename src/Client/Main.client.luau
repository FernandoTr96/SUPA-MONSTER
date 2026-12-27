--!strict
-- Client entry point. Starts controllers in an explicit order; holds no game logic.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

-- Shared modules require their children directly, so wait until everything has replicated.
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Simulation = require(ReplicatedStorage.Shared.Simulation)
local CameraSmoothingController = require(script.Parent.Controllers.CameraSmoothingController)
local CameraShakeController = require(script.Parent.Controllers.CameraShakeController)
local CursorController = require(script.Parent.Controllers.CursorController)
local DashCooldownController = require(script.Parent.Controllers.DashCooldownController)
local DashSpeedLinesController = require(script.Parent.Controllers.DashSpeedLinesController)
local DashFootstepsController = require(script.Parent.Controllers.DashFootstepsController)
local DashJumpSoundController = require(script.Parent.Controllers.DashJumpSoundController)
local DevToolsController = require(script.Parent.Controllers.DevToolsController)
local FaceController = require(script.Parent.Controllers.FaceController)
local FirstPersonArmsController = require(script.Parent.Controllers.FirstPersonArmsController)
local GrabViewController = require(script.Parent.Controllers.GrabViewController)
local HeartbeatController = require(script.Parent.Controllers.HeartbeatController)
local LobbyMenuController = require(script.Parent.Controllers.LobbyMenuController)
local MapVoteController = require(script.Parent.Controllers.MapVoteController)
local MatchHudController = require(script.Parent.Controllers.MatchHudController)
local MonkeyBodyController = require(script.Parent.Controllers.MonkeyBodyController)
local MonsterBreathController = require(script.Parent.Controllers.MonsterBreathController)
local MonsterFootstepsController = require(script.Parent.Controllers.MonsterFootstepsController)
local MonsterRevealController = require(script.Parent.Controllers.MonsterRevealController)
local SlideCameraController = require(script.Parent.Controllers.SlideCameraController)
local SlideSoundController = require(script.Parent.Controllers.SlideSoundController)
local SpeedFovController = require(script.Parent.Controllers.SpeedFovController)
local ThrowController = require(script.Parent.Controllers.ThrowController)
local ThrowFlightController = require(script.Parent.Controllers.ThrowFlightController)
local ThrowHudController = require(script.Parent.Controllers.ThrowHudController)
local ThrowImpactController = require(script.Parent.Controllers.ThrowImpactController)
local TouchInputSpikeController = require(script.Parent.Controllers.TouchInputSpikeController)
local VoiceConsentController = require(script.Parent.Controllers.VoiceConsentController)

Simulation.Start()
CursorController.Start()
CameraSmoothingController.Start()
SpeedFovController.Start()
SlideCameraController.Start()
SlideSoundController.Start()
FirstPersonArmsController.Start()
GrabViewController.Start()
ThrowController.Start()
ThrowFlightController.Start()
MonkeyBodyController.Start()
CameraShakeController.Start()
FaceController.Start()
DashCooldownController.Start()
DashSpeedLinesController.Start()
DashFootstepsController.Start()
DashJumpSoundController.Start()
MonsterBreathController.Start()
MonsterFootstepsController.Start()
HeartbeatController.Start()
-- Throwaway phase 1 spike: on-screen DASH button. Touch devices only.
if UserInputService.TouchEnabled then
	TouchInputSpikeController.Start()
end

-- Last: these can wait for the server's remotes and match state.
LobbyMenuController.Start()
MapVoteController.Start()
MatchHudController.Start()
MonsterRevealController.Start()
ThrowHudController.Start()
ThrowImpactController.Start()
DevToolsController.Start()
VoiceConsentController.Start()

print(string.format("[%s] Client started (v%s)", GameConfig.Name, GameConfig.Version))
