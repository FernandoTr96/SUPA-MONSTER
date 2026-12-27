--!strict
-- Shakes the first-person camera for a moment. Client-only and visual.
-- It only shifts and rolls the view, never turns it: Roblox's camera carries on from where it looks,
-- so a turn would add up and spoil the aim. The next frame starts from an unshaken camera.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ThrowEffectsConfig = require(ReplicatedStorage.Shared.Config.ThrowEffectsConfig)

local Config = ThrowEffectsConfig.Shake
local RENDER_STEP_NAME = "CameraShake"
-- After everything that places the camera or checks where it is, the first-person arms included
-- (Camera + 3).
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 5
-- Far apart in the noise, so that the three movements have nothing to do with each other.
local X_ROW, Y_ROW, ROLL_ROW = 0.5, 40.5, 80.5

local CameraShakeController = {}

local started = false
local amount = 0
local clock = 0

local function onRenderStep(deltaTime: number)
	local camera = Workspace.CurrentCamera
	if amount <= 0 or not camera or camera.CameraType ~= Enum.CameraType.Custom then
		amount = 0
		return
	end
	clock += deltaTime * Config.Speed
	local strength = amount * amount -- Dies away softly
	local offset = Vector3.new(math.noise(clock, X_ROW), math.noise(clock, Y_ROW), 0) * Config.MaxOffset * strength
	local roll = math.noise(clock, ROLL_ROW) * math.rad(Config.MaxRoll) * strength
	camera.CFrame *= CFrame.new(offset) * CFrame.Angles(0, 0, roll)
	amount = math.max(amount - Config.DecayRate * deltaTime, 0)
end

-- added: from 0 to 1.
function CameraShakeController.Add(added: number)
	amount = math.clamp(amount + added, 0, 1)
end

function CameraShakeController.Start()
	if started then
		return
	end
	started = true
	RunService:BindToRenderStep(RENDER_STEP_NAME, RENDER_PRIORITY, onRenderStep)
end

return CameraShakeController
