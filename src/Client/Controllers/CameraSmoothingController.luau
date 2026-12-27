--!strict
-- Hides sudden jumps of the local character from the first-person camera. Normal movement is
-- followed with no delay. When the character moves differently from what its velocity predicts,
-- as after a Server Authority correction, the camera eases over the gap instead of snapping.
-- Visual only: it never changes the character, so it cannot affect the simulation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local Carry = require(ReplicatedStorage.Shared.Simulation.Carry)

local BIND_NAME = "CameraCorrectionSmoothing"
-- After the default camera scripts and CursorController (Camera + 1), and before
-- FirstPersonArmsController (Camera + 3), which draws at the final camera position.
local BIND_PRIORITY = Enum.RenderPriority.Camera.Value + 2

local CameraSmoothingController = {}

local trackedRoot: BasePart? = nil
local lastRootPosition = Vector3.zero
local cameraOffset = Vector3.zero

local function reset(root: BasePart?)
	trackedRoot = root
	lastRootPosition = if root then root.Position else Vector3.zero
	cameraOffset = Vector3.zero
end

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
	local config = MovementConfig.Camera
	local camera = workspace.CurrentCamera
	local root = camera and getFollowedRoot(camera)
	-- In the monster's hand, GrabViewController places the camera.
	if not camera or not root or config.CorrectionSmoothTime <= 0 or Carry.IsHeld(root) then
		reset(nil)
		return
	end
	if root ~= trackedRoot then
		reset(root) -- New character
		return
	end

	local position = root.Position
	local expected = lastRootPosition + root.AssemblyLinearVelocity * deltaTime
	local correction = position - expected
	lastRootPosition = position

	if correction.Magnitude > config.MaxSmoothedCorrection then
		cameraOffset = Vector3.zero -- Respawn or teleport: follow at once
		return
	end

	-- The camera starts where it was before the jump, then catches up exponentially.
	cameraOffset = (cameraOffset - correction) * math.exp(-deltaTime / config.CorrectionSmoothTime)
	if cameraOffset.Magnitude > config.MaxSmoothedCorrection then
		cameraOffset = cameraOffset.Unit * config.MaxSmoothedCorrection
	end
	-- Only moves the camera. The default camera rebuilds its position from the character every
	-- frame, so the offset never builds up.
	camera.CFrame += cameraOffset
end

-- How far the camera is currently moved from where the default camera scripts placed it.
function CameraSmoothingController.GetOffset(): Vector3
	return cameraOffset
end

function CameraSmoothingController.Start()
	RunService:BindToRenderStep(BIND_NAME, BIND_PRIORITY, onRenderStep)
end

return CameraSmoothingController
