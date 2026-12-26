--!strict
-- Widens the first-person field of view as the local character moves faster, so sprinting,
-- carried momentum and long jumps feel fast. Visual only: it never changes the character.
-- It only writes the field of view while the camera follows the local character, so a later
-- cutscene or menu camera can set its own.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)

local BIND_NAME = "SpeedFieldOfView"
-- After the default camera scripts and before FirstPersonArmsController (Camera + 3), which
-- draws with the final field of view. It does not touch the camera's position.
local BIND_PRIORITY = Enum.RenderPriority.Camera.Value + 2

local SpeedFovController = {}

local currentFieldOfView = MovementConfig.Camera.BaseFieldOfView
local wasFollowing = false

local function getFollowedRoot(camera: Camera): BasePart?
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or camera.CameraType ~= Enum.CameraType.Custom or camera.CameraSubject ~= humanoid then
		return nil
	end
	return humanoid.RootPart
end

local function getTargetFieldOfView(root: BasePart): number
	local config = MovementConfig.Camera
	local range = config.FieldOfViewFullSpeed - config.FieldOfViewStartSpeed
	if range <= 0 then
		return config.BaseFieldOfView
	end
	local velocity = root.AssemblyLinearVelocity
	local horizontalSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local blend = math.clamp((horizontalSpeed - config.FieldOfViewStartSpeed) / range, 0, 1)
	return config.BaseFieldOfView + (config.MaxFieldOfView - config.BaseFieldOfView) * blend
end

local function onRenderStep(deltaTime: number)
	local config = MovementConfig.Camera
	local camera = workspace.CurrentCamera
	local root = camera and getFollowedRoot(camera)
	if not camera or not root then
		if wasFollowing and camera then
			camera.FieldOfView = config.BaseFieldOfView -- Leave the camera as we found it
		end
		wasFollowing = false
		currentFieldOfView = config.BaseFieldOfView
		return
	end
	wasFollowing = true

	local target = getTargetFieldOfView(root)
	if config.FieldOfViewSmoothTime > 0 then
		local keep = math.exp(-deltaTime / config.FieldOfViewSmoothTime)
		currentFieldOfView = target + (currentFieldOfView - target) * keep
	else
		currentFieldOfView = target
	end
	camera.FieldOfView = currentFieldOfView
end

function SpeedFovController.Start()
	RunService:BindToRenderStep(BIND_NAME, BIND_PRIORITY, onRenderStep)
end

return SpeedFovController
