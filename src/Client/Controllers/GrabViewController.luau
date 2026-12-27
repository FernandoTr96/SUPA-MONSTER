--!strict
-- Shows a survivor in the monster's hand, facing it, to each player from their own side:
-- - The monster's player sees them in the right hand of their first-person arms, face to camera.
-- - The held player's camera is in the held body's head and starts on the monster's face. They can
--   look around, and turn with the monster.
-- - Everyone else sees the monster's arm stretched out with the survivor at its end.
-- Client-only and visual. It draws copies (HeldBody) and hides the real shapes behind them; who is
-- held is decided by GrabService, and where the real body is by Carry.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FirstPersonArmsConfig = require(ReplicatedStorage.Shared.Config.FirstPersonArmsConfig)
local GrabConfig = require(ReplicatedStorage.Shared.Config.GrabConfig)
local MonkeySkinConfig = require(ReplicatedStorage.Shared.Config.MonkeySkinConfig)
local MonsterSkinConfig = require(ReplicatedStorage.Shared.Config.MonsterSkinConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local ThrowConfig = require(ReplicatedStorage.Shared.Config.ThrowConfig)
local Carry = require(ReplicatedStorage.Shared.Simulation.Carry)
local FirstPersonArmsController = require(script.Parent.FirstPersonArmsController)
local ThrowController = require(script.Parent.ThrowController)
local HeldBody = require(script.Parent.Parent.Utility.HeldBody)

local RENDER_STEP_NAME = "GrabView"
-- After the default camera, whose place it takes for a held player, and before SlideCamera and
-- CameraSmoothing (Camera + 2) and the first-person arms (Camera + 3), which draw at the final
-- camera. CursorController shares this slot: the camera and its focus move together, so it does not
-- matter which one runs first.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 1

local ROOT_NAME = "HumanoidRootPart"
local HEAD_NAME = "Head"
local TORSO_NAME = "UpperTorso"

type View = {
	Body: HeldBody.HeldBody,
	Root: BasePart, -- Of the held character
	Carrier: Model,
	CarrierRoot: BasePart,
	IsFirstPerson: boolean, -- The local player is the monster
	IsOwnBody: boolean, -- The local player is the one held
	Hidden: { BasePart }, -- Real shapes that the copies replace
	Time: number, -- Seconds since it was first drawn
	LastCarrierYaw: number?,
	HasFaced: boolean, -- The held player's view has been turned to the monster
}

local GrabViewController = {}

local localPlayer = Players.LocalPlayer
local started = false
local views: { [Model]: View } = {} -- By held character

local function wrapAngle(angle: number): number
	return math.atan2(math.sin(angle), math.cos(angle))
end

local function getPart(character: Instance, name: string): BasePart?
	local part = character:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else nil
end

local function setHidden(parts: { BasePart }, isHidden: boolean)
	for _, part in parts do
		part.LocalTransparencyModifier = if isHidden then 1 else 0
	end
end

-- Roblox's camera scripts already hide the local character in first person.
local function getShapesToHide(victim: Model, monkeySkin: Instance, monsterSkin: Instance?): { BasePart }
	local hidden: { BasePart } = {}
	if victim ~= localPlayer.Character then
		for _, shape in monkeySkin:GetChildren() do
			if shape:IsA("BasePart") then
				table.insert(hidden, shape)
			end
		end
	end
	for _, shape in if monsterSkin then monsterSkin:GetChildren() else {} do
		local weld = shape:FindFirstChildOfClass("Weld")
		local bodyPart = weld and weld.Part0
		if shape:IsA("BasePart") and bodyPart and HeldBody.IsMonsterArm(bodyPart.Name) then
			table.insert(hidden, shape)
		end
	end
	return hidden
end

-- How far the hand is pulled back for a throw. It trembles as the charge fills up.
local function getThrowOffset(time: number): Vector3
	local config = ThrowConfig.View
	local charge = ThrowController.GetCharge()
	local tremble = math.sin(time * config.TrembleSpeed * 2 * math.pi) * config.Tremble * charge
	return config.PullBack * charge + Vector3.xAxis * tremble
end

-- Body frame and size in the monster's own view: from where the survivor really was to the hand.
local function getFirstPersonBody(view: View, armsFrame: CFrame): (CFrame, number)
	local config = GrabConfig.FirstPerson
	local position = config.Offset
	local inHand = armsFrame * CFrame.new(getThrowOffset(view.Time)) * CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
	local progress = Carry.GetProgress(view.Time)
	local from = view.CarrierRoot.CFrame * Carry.GetHeldFrom(view.Root)
	return from:Lerp(inHand, progress), 1 + (config.Scale - 1) * progress
end

local function startFirstPerson(view: View)
	local frame, scale = CFrame.identity, 1
	FirstPersonArmsController.SetHold({
		GetWrist = function(armsFrame)
			frame, scale = getFirstPersonBody(view, armsFrame)
			return HeldBody.GetWrist(frame, scale)
		end,
		Place = function(wrist)
			HeldBody.Place(view.Body, frame, scale, wrist, view.Time)
		end,
	})
end

local function removeView(victim: Model)
	local view = views[victim]
	if not view then
		return
	end
	views[victim] = nil
	if view.IsFirstPerson then
		FirstPersonArmsController.SetHold(nil)
	end
	setHidden(view.Hidden, false)
	HeldBody.Destroy(view.Body)
end

-- nil while something has not replicated or streamed in yet: tried again on the next frame.
local function createView(victim: Model): View?
	local root = getPart(victim, ROOT_NAME)
	local carrier = root and Carry.GetCarrier(root)
	local carrierRoot = carrier and getPart(carrier, ROOT_NAME)
	local monkeySkin = victim:FindFirstChild(MonkeySkinConfig.ModelName)
	if not root or not carrier or not carrierRoot or not monkeySkin then
		return nil
	end

	local isFirstPerson = carrier == localPlayer.Character and FirstPersonArmsConfig.Enabled
	local isOwnBody = victim == localPlayer.Character
	local monsterSkin = if isFirstPerson then nil else carrier:FindFirstChild(MonsterSkinConfig.ModelName)
	if not isFirstPerson and not monsterSkin then
		return nil
	end
	local view: View = {
		Body = HeldBody.new(monkeySkin, isOwnBody, monsterSkin),
		Root = root,
		Carrier = carrier,
		CarrierRoot = carrierRoot,
		IsFirstPerson = isFirstPerson,
		IsOwnBody = isOwnBody,
		Hidden = getShapesToHide(victim, monkeySkin, monsterSkin),
		Time = 0,
		HasFaced = false,
	}
	setHidden(view.Hidden, true)
	if isFirstPerson then
		startFirstPerson(view)
	end
	return view
end

-- Puts the camera in the held body's head. The default camera scripts still turn it with the mouse
-- and carry on from the direction left here.
local function placeHeldCamera(view: View, bodyFrame: CFrame)
	local camera = Workspace.CurrentCamera
	local humanoid = view.Root.Parent and view.Root.Parent:FindFirstChildOfClass("Humanoid")
	if not camera or camera.CameraType ~= Enum.CameraType.Custom or camera.CameraSubject ~= humanoid then
		return
	end
	local config = GrabConfig.HeldCamera
	local eyes = bodyFrame * config.Eyes
	local head = getPart(view.Carrier, HEAD_NAME)
	local face = if head then head.Position else view.CarrierRoot.Position
	local facePitch, faceYaw = CFrame.lookAt(eyes, face):ToOrientation()
	local pitch, yaw = camera.CFrame:ToOrientation()

	local _, carrierYaw = view.CarrierRoot.CFrame:ToOrientation()
	yaw += wrapAngle(carrierYaw - (view.LastCarrierYaw or carrierYaw))
	view.LastCarrierYaw = carrierYaw

	local turn = wrapAngle(yaw - faceYaw)
	local progress = Carry.GetProgress(view.Time)
	if not view.HasFaced then
		turn *= 1 - progress
		pitch += (facePitch - pitch) * progress
		view.HasFaced = progress >= 1
	else
		local maxTurn = math.rad(config.MaxTurn)
		turn = math.clamp(turn, -maxTurn, maxTurn)
	end

	-- The focus keeps its distance, so the other controllers still see a first-person camera.
	local focusOffset = camera.Focus.Position - camera.CFrame.Position
	camera.CFrame = CFrame.new(eyes) * CFrame.fromOrientation(pitch, faceYaw + turn, 0)
	camera.Focus = CFrame.new(eyes + focusOffset)
end

local function updateThirdPerson(view: View)
	local torso = getPart(view.Carrier, TORSO_NAME)
	if not torso then
		return
	end
	local inHand = Carry.GetHoldCFrame(view.CarrierRoot, GrabConfig.Hold.MinDrawnDistance)
	local from = view.CarrierRoot.CFrame * Carry.GetHeldFrom(view.Root)
	local frame = from:Lerp(inHand, Carry.GetProgress(view.Time))
	local wrist = HeldBody.PlaceArm(view.Body, torso, HeldBody.GetWrist(frame, 1))
	HeldBody.Place(view.Body, frame, 1, wrist, view.Time)
	if view.IsOwnBody then
		placeHeldCamera(view, frame)
	end
end

local function onRenderStep(deltaTime: number)
	for _, victim in CollectionService:GetTagged(RoleConfig.HeldTag) do
		if victim:IsA("Model") and not views[victim] and victim:IsDescendantOf(Workspace) then
			local view = createView(victim)
			if view then
				views[victim] = view
			end
		end
	end

	for victim, view in table.clone(views) do
		local isHeld = CollectionService:HasTag(victim, RoleConfig.HeldTag) and Carry.GetCarrier(view.Root) == view.Carrier
		if
			not isHeld
			or not view.Root:IsDescendantOf(Workspace)
			or not view.CarrierRoot:IsDescendantOf(Workspace)
		then
			removeView(victim)
			continue
		end
		view.Time += deltaTime
		if not view.IsFirstPerson then
			updateThirdPerson(view) -- The first-person arms draw the other one
		end
	end
end

function GrabViewController.Start()
	if started then
		return
	end
	started = true
	RunService:BindToRenderStep(RENDER_STEP_NAME, RENDER_PRIORITY, onRenderStep)
end

return GrabViewController
