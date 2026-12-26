--!strict
-- Lowers and slightly tilts the first-person camera while the local character slides.
-- Visual only: it reads the IsSliding attribute the simulation writes and never changes the
-- character, so it cannot affect the simulation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local MovementState = require(ReplicatedStorage.Shared.Simulation.MovementState)

local BIND_NAME = "SlideCamera"
-- Same slot as CameraSmoothingController and SpeedFovController (each adds its own change to
-- the camera, so their order does not matter), and before FirstPersonArmsController (Camera + 3),
-- which draws at the final camera position.
local BIND_PRIORITY = Enum.RenderPriority.Camera.Value + 2
local SLIDING_ATTRIBUTE = "IsSliding"

local SlideCameraController = {}

-- 0 when standing, 1 when fully lowered.
local slideBlend = 0
-- How far the camera is currently moved from where the default camera scripts placed it.
local cameraOffset = Vector3.zero

-- The local character's root, but only while the camera is following that character.
local function getFollowedRoot(camera: Camera): BasePart?
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or camera.CameraType ~= Enum.CameraType.Custom or camera.CameraSubject ~= humanoid then
		return nil
	end
	return humanoid.RootPart
end

local function onRenderStep(deltaTime: number)
	local config = MovementConfig.Slide
	local camera = workspace.CurrentCamera
	local root = camera and getFollowedRoot(camera)
	if not camera or not root then
		slideBlend = 0
		cameraOffset = Vector3.zero
		return
	end

	local target = if MovementState.Get(root, SLIDING_ATTRIBUTE) == true then 1 else 0
	if config.CameraSmoothTime > 0 then
		slideBlend = target + (slideBlend - target) * math.exp(-deltaTime / config.CameraSmoothTime)
	else
		slideBlend = target
	end
	cameraOffset = Vector3.yAxis * -config.CameraDrop * slideBlend
	if slideBlend <= 0 then
		return
	end

	-- The default camera rebuilds its position from the character every frame, so this never
	-- builds up.
	local drop = CFrame.new(cameraOffset)
	local tilt = CFrame.Angles(0, 0, math.rad(config.CameraTilt) * slideBlend)
	camera.CFrame = drop * camera.CFrame * tilt
end

-- The camera's current drop, so other controllers can tell it apart from leaving first person.
function SlideCameraController.GetOffset(): Vector3
	return cameraOffset
end

function SlideCameraController.Start()
	RunService:BindToRenderStep(BIND_NAME, BIND_PRIORITY, onRenderStep)
end

return SlideCameraController
