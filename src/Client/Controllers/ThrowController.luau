--!strict
-- While the local player holds a survivor: tells the server where they look, for a throw, and knows
-- how far the throw is charged, for the arms and ThrowHudController. Client-only. The server counts its own charge and
-- checks the direction (ThrowService), so nothing here decides a throw.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local ThrowConfig = require(ReplicatedStorage.Shared.Config.ThrowConfig)
local ThrowEffectsConfig = require(ReplicatedStorage.Shared.Config.ThrowEffectsConfig)
local Carry = require(ReplicatedStorage.Shared.Simulation.Carry)
local CameraShakeController = require(script.Parent.CameraShakeController)
local FirstPersonArmsController = require(script.Parent.FirstPersonArmsController)

local RENDER_STEP_NAME = "ThrowAim"
-- After the default camera and before the first-person arms (Camera + 3).
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 1
local CONTEXT_NAME = "GameplayContext" -- Made by Simulation, on the server
local THROW_ACTION_NAME = "ThrowAction" -- Declared in Thrown
local AIM_ACTION_NAME = "ThrowAimAction"

-- The server answers a throw by ending the hold. Later than this, it refused it.
local ANSWER_TIME = 1

local ThrowController = {}

local localPlayer = Players.LocalPlayer
local started = false
local wasKeyHeld = false
local isHolding = false -- The local player has a survivor in the hand
local chargeTime: number? = nil -- Only while charging
-- After letting go, until the body leaves the hand. The arm stays pulled back until then.
local releasedCharge: number? = nil
local waitTime = 0

local function isHoldingSomeone(): boolean
	local character = localPlayer.Character
	if not character then
		return false
	end
	for _, victim in CollectionService:GetTagged(RoleConfig.HeldTag) do
		local root = victim:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and Carry.GetCarrier(root) == character then
			return true
		end
	end
	return false
end

local function sendAim(context: Instance)
	local camera = Workspace.CurrentCamera
	local action = context:FindFirstChild(AIM_ACTION_NAME)
	local binding = action and action:FindFirstChildOfClass("InputBinding")
	if camera and binding then
		binding:Fire(camera.CFrame.LookVector)
	end
end

local function toCharge(time: number): number
	return math.min(time / ThrowConfig.Launch.ChargeTime, 1)
end

-- Swings the arm when the body really leaves the hand.
local function updateRelease(deltaTime: number)
	local charge = releasedCharge
	if not charge then
		return
	end
	waitTime += deltaTime
	if not isHolding then
		releasedCharge = nil
		FirstPersonArmsController.PlayThrow()
		-- Even a tap is felt a little.
		CameraShakeController.Add(ThrowEffectsConfig.Shake.Launch * (1 + charge) / 2)
	elseif waitTime > ANSWER_TIME then
		releasedCharge = nil
	end
end

local function onRenderStep(deltaTime: number)
	local context = localPlayer:FindFirstChild(CONTEXT_NAME)
	local action = context and context:FindFirstChild(THROW_ACTION_NAME) :: InputAction?
	local isHeld = action ~= nil and action:GetState() == true
	local wasHeld = wasKeyHeld
	wasKeyHeld = isHeld
	isHolding = context ~= nil and isHoldingSomeone()
	updateRelease(deltaTime)
	if not context or not isHolding then
		chargeTime = nil
		return
	end
	sendAim(context)
	if not isHeld then
		if chargeTime then
			releasedCharge = toCharge(chargeTime)
			waitTime = 0
		end
		chargeTime = nil
	elseif chargeTime then
		chargeTime += deltaTime
	elseif not wasHeld then
		chargeTime = 0
	end
end

function ThrowController.IsHolding(): boolean
	return isHolding
end

function ThrowController.IsCharging(): boolean
	return chargeTime ~= nil
end

-- From 0, not charging, to 1.
function ThrowController.GetCharge(): number
	return if chargeTime then toCharge(chargeTime) else releasedCharge or 0
end

function ThrowController.Start()
	if started then
		return
	end
	started = true
	RunService:BindToRenderStep(RENDER_STEP_NAME, RENDER_PRIORITY, onRenderStep)
end

return ThrowController
