--!strict
-- First-person monkey arms: procedural knuckle-walking arms drawn in front of the camera.
-- Cosmetic and client-only. It reads the local character's movement and never writes to it,
-- so it has no effect on the simulation or on what the server decides.
--
-- Each frame it picks a hand target per arm by blending poses (idle, knuckle walk or sprint
-- gallop, slide, air, climb, dash pose), adds short reactions (landing slam, dash reach, turn sway), then solves a two-bone
-- arm from a fixed shoulder to that hand. All values live in FirstPersonArmsConfig.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.FirstPersonArmsConfig)
local MonkeySkinConfig = require(ReplicatedStorage.Shared.Config.MonkeySkinConfig)
local MonsterSkinConfig = require(ReplicatedStorage.Shared.Config.MonsterSkinConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local CameraSmoothingController = require(script.Parent.CameraSmoothingController)
local SlideCameraController = require(script.Parent.SlideCameraController)
local ArmSolver = require(script.Parent.Parent.Utility.ArmSolver)
local DashStartDetector = require(script.Parent.Parent.Utility.DashStartDetector)
local Envelope = require(script.Parent.Parent.Utility.Envelope)
local Carry = require(ReplicatedStorage.Shared.Simulation.Carry)
local MovementState = require(ReplicatedStorage.Shared.Simulation.MovementState)

local RENDER_STEP_NAME = "FirstPersonArms"
-- After the camera has moved this frame and CameraSmoothingController and SlideCameraController
-- (Camera + 2) have offset it, so the arms do not trail behind the view.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 3
local MODEL_NAME = "FirstPersonArms"

-- Written by the simulation (MovementState). Read only.
local CLIMBING_ATTRIBUTE = "IsClimbing"
local SLIDING_ATTRIBUTE = "IsSliding"
local DASHING_ATTRIBUTE = "IsDashing"
local DASH_DIRECTION_ATTRIBUTE = "DashDirection" -- World space, flat, unit length while dashing
-- Dash starts are read from DashCooldownLeft by DashStartDetector, which ignores prediction
-- corrections so the reach is never replayed.

local RIGHT = 1
local LEFT = -1
local SIDES = { RIGHT, LEFT }
local ALTERNATE_PHASE_OFFSET = 0.5 -- The arms move half a cycle apart

local MIN_LENGTH = 1e-3
local VERTICAL_LIMIT = 0.95 -- Above this, a segment is too close to vertical to use Y as "up"

type Arm = {
	side: number,
	upper: BasePart,
	fore: BasePart,
	hand: BasePart,
}

-- Something held in the right hand. Positions are in world space.
export type Hold = {
	-- Where the right wrist should go. frame: the arms' frame with the sway and bob of the body.
	GetWrist: (frame: CFrame) -> Vector3,
	-- Where the wrist ended up, which can be short of that.
	Place: (wrist: Vector3) -> (),
}

local FirstPersonArmsController = {}

local localPlayer = Players.LocalPlayer
local started = false
local connections: { RBXScriptConnection } = {}

local model: Model? = nil
local arms: { Arm } = {}
local partList: { BasePart } = {}

-- Animation state. Reset when the character respawns.
local clock = 0
local walkPhase = 0
local climbPhase = 0
local moveWeight = 0
local airWeight = 0
local climbWeight = 0
local slideWeight = 0
local dashWeight = 0
local heldWeight = 0 -- In the monster's hand
local holdWeight = 0 -- Holding something in the right hand
local hold: Hold? = nil
local lastWrist = Vector3.zero -- Of the hold, in the arms' frame
-- Dash direction in the arms' frame (X right, -Z forward). Kept after the dash ends, so the pose
-- eases out the way it went in.
local dashLocalDirection = -Vector3.zAxis
local landingDip = 0
local dashKick = 0
local sway = 0
local lastYaw: number? = nil
local wasGrounded = true
local lastVerticalSpeed = 0
local dashDetector = DashStartDetector.new() -- Fed the animation clock
-- An air dash sets no IsDashing or DashDirection: the pose is held until this clock time instead.
local airDashPoseUntil = -math.huge
local threwAt = -math.huge -- Clock time of the last throw

local function resetAnimation()
	walkPhase = 0
	climbPhase = 0
	moveWeight = 0
	airWeight = 0
	climbWeight = 0
	slideWeight = 0
	dashWeight = 0
	heldWeight = 0
	holdWeight = 0
	dashLocalDirection = -Vector3.zAxis
	landingDip = 0
	dashKick = 0
	sway = 0
	lastYaw = nil
	wasGrounded = true
	lastVerticalSpeed = 0
	DashStartDetector.Reset(dashDetector)
	airDashPoseUntil = -math.huge
	threwAt = -math.huge
end

-- Frame-rate independent exponential approach.
local function approach(current: number, target: number, rate: number, deltaTime: number): number
	return current + (target - current) * (1 - math.exp(-rate * deltaTime))
end

local function lerp(a: number, b: number, alpha: number): number
	return a + (b - a) * alpha
end

local function smoothstep(alpha: number): number
	return alpha * alpha * (3 - 2 * alpha)
end

local function wrapAngle(angle: number): number
	return math.atan2(math.sin(angle), math.cos(angle))
end

-- Splits a gait cycle into a plant (hand on the surface, moving from start to end) and a swing
-- (hand back to start along an arc). Returns the progress from start (0) to end (1), and the
-- lift (0 on the surface, 1 at the top of the arc).
local function gait(phase: number, plantFraction: number): (number, number)
	if phase < plantFraction then
		return phase / plantFraction, 0
	end
	local swing = (phase - plantFraction) / (1 - plantFraction)
	return 1 - smoothstep(swing), math.sin(math.pi * swing)
end

local function armPhase(phase: number, side: number, offset: number?): number
	return if side == RIGHT then phase else (phase + (offset or ALTERNATE_PHASE_OFFSET)) % 1
end

local function makePart(name: string, size: Vector3, color: Color3): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Config.Look.Material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	return part
end

local function buildModel(): Model
	local look = Config.Look
	local rig = Config.Rig
	local newModel = Instance.new("Model")
	newModel.Name = MODEL_NAME

	for _, side in SIDES do
		local prefix = if side == RIGHT then "Right" else "Left"
		local upper = makePart(
			prefix .. "UpperArm",
			Vector3.new(look.UpperArmThickness, look.UpperArmThickness, rig.UpperArmLength),
			look.Color
		)
		local fore = makePart(
			prefix .. "Forearm",
			Vector3.new(look.ForearmThickness, look.ForearmThickness, rig.ForearmLength),
			look.Color
		)
		local hand = makePart(prefix .. "Hand", look.HandSize, look.HandColor)
		for _, part in { upper, fore, hand } do
			part.Parent = newModel
			table.insert(partList, part)
		end
		table.insert(arms, { side = side, upper = upper, fore = fore, hand = hand })
	end
	return newModel
end

-- The arms match the body the other players see.
local function applyColors()
	local armColor, handColor = Config.Look.Color, Config.Look.HandColor
	if RoleConfig.GetRole(localPlayer) == "Monster" then
		armColor, handColor = MonsterSkinConfig.Colors.Hide, MonsterSkinConfig.Colors.Blood
	else
		local furColor = MonkeySkinConfig.GetFurColor(localPlayer)
		if furColor then
			armColor, handColor = furColor, MonkeySkinConfig.GetSkinColor(furColor)
		end
	end
	for _, arm in arms do
		arm.upper.Color = armColor
		arm.fore.Color = armColor
		arm.hand.Color = handColor
	end
end

local function mirror(point: Vector3, side: number): Vector3
	return Vector3.new(point.X * side, point.Y, point.Z)
end

-- Movement state comes from the ControllerManager when the Character Controller Library is in
-- use; it does not keep Humanoid.FloorMaterial up to date. Plain humanoids fall back to it.
local function isGrounded(character: Model, humanoid: Humanoid): boolean
	local controllerManager = character:FindFirstChildOfClass("ControllerManager")
	if controllerManager then
		local active = controllerManager.ActiveController
		return active ~= nil and active:IsA("GroundController")
	end
	return humanoid.FloorMaterial ~= Enum.Material.Air
end

-- 0 at walk speed or slower, 1 at sprint speed or faster.
local function getSprintBlend(groundSpeed: number): number
	local ground = RoleConfig.GetMovement(RoleConfig.GetRole(Players.LocalPlayer)).Ground
	local walk = ground.WalkSpeed
	local sprint = ground.SprintSpeed
	if sprint <= walk then
		return 0
	end
	return math.clamp((groundSpeed - walk) / (sprint - walk), 0, 1)
end

local function getIdleHand(side: number): Vector3
	local idle = Config.Idle
	local breath = math.sin(clock * idle.BreathSpeed * 2 * math.pi) * idle.BreathAmplitude
	return mirror(idle.Hand, side) + Vector3.yAxis * breath
end

local function getWalkHand(side: number, sprintBlend: number): Vector3
	local walk = Config.Walk
	local offset = lerp(walk.PhaseOffset, walk.SprintPhaseOffset, sprintBlend)
	local progress, lift = gait(armPhase(walkPhase, side, offset), walk.PlantFraction)
	local reachZ = lerp(walk.ReachZ, walk.SprintReachZ, sprintBlend)
	local liftHeight = lerp(walk.LiftHeight, walk.SprintLiftHeight, sprintBlend)
	return Vector3.new(
		lerp(walk.HandX, walk.SprintHandX, sprintBlend) * side,
		walk.GroundY + lift * liftHeight,
		lerp(reachZ, walk.PushZ, progress)
	)
end

local function getAirHand(side: number): Vector3
	local air = Config.Air
	local flail = math.sin((clock * air.FlailSpeed + armPhase(0, side)) * 2 * math.pi) * air.FlailAmplitude
	return mirror(air.Hand, side) + Vector3.yAxis * flail
end

local function getSlideHand(side: number): Vector3
	local slide = Config.Slide
	if side == RIGHT then
		return slide.RightHand
	end
	local shake = math.sin(clock * slide.DragShakeSpeed * 2 * math.pi) * slide.DragShakeAmplitude
	return slide.LeftHand + Vector3.yAxis * shake
end

-- Blends the forward, backward and side poses by how much of the dash goes each way.
local function getDashHand(side: number): Vector3
	local dash = Config.Dash
	local forward = math.max(-dashLocalDirection.Z, 0)
	local backward = math.max(dashLocalDirection.Z, 0)
	local right = math.max(dashLocalDirection.X, 0)
	local left = math.max(-dashLocalDirection.X, 0)
	local total = forward + backward + right + left
	if total <= MIN_LENGTH then
		return mirror(dash.Hand, side)
	end

	local rightPose = if side == RIGHT then dash.SideLeadHand else dash.SideTrailHand
	local leftPose = mirror(if side == LEFT then dash.SideLeadHand else dash.SideTrailHand, LEFT)
	local blended = mirror(dash.Hand, side) * forward
		+ mirror(dash.BackHand, side) * backward
		+ rightPose * right
		+ leftPose * left
	return blended / total
end

-- The dash direction in the arms' frame, which turns with the camera's yaw. A ground dash
-- publishes its direction; an air dash does not, so the horizontal velocity stands in for it.
local function updateDashDirection(root: BasePart, dashing: boolean, airDashing: boolean, yaw: number)
	local direction: unknown = nil
	if dashing then
		direction = MovementState.Get(root, DASH_DIRECTION_ATTRIBUTE)
	elseif airDashing then
		local velocity = root.AssemblyLinearVelocity
		direction = Vector3.new(velocity.X, 0, velocity.Z)
	end
	if typeof(direction) ~= "Vector3" or direction.Magnitude <= MIN_LENGTH then
		return
	end
	local localDirection = CFrame.fromOrientation(0, yaw, 0):VectorToObjectSpace(direction)
	local flat = Vector3.new(localDirection.X, 0, localDirection.Z)
	if flat.Magnitude > MIN_LENGTH then
		dashLocalDirection = flat.Unit
	end
end

-- In the monster's hand: both hands push at its thumb, in turn.
local function getHeldHand(side: number): Vector3
	local held = Config.Held
	local push = math.sin((clock * held.PushSpeed + armPhase(0, side)) * 2 * math.pi) * held.PushAmplitude
	return mirror(held.Hand, side) + Vector3.new(0, push, -push)
end

local function getClimbHand(side: number): Vector3
	local climb = Config.Climb
	local progress, lift = gait(armPhase(climbPhase, side), climb.PlantFraction)
	return Vector3.new(
		climb.HandX * side,
		lerp(climb.TopY, climb.BottomY, progress),
		climb.WallZ + lift * climb.LiftOut
	)
end

-- A box from one point to another, its length along Z.
local function segmentCFrame(from: Vector3, to: Vector3): CFrame
	local direction = to - from
	local up = if direction.Magnitude > MIN_LENGTH and math.abs(direction.Unit.Y) > VERTICAL_LIMIT
		then Vector3.zAxis
		else Vector3.yAxis
	return CFrame.lookAt((from + to) / 2, to, up)
end

local function setVisible(camera: Camera?, visible: boolean)
	if not model then
		return
	end
	local parent = if visible then camera else nil
	if model.Parent ~= parent then
		model.Parent = parent
	end
end

local function updateReactions(root: BasePart, grounded: boolean, deltaTime: number)
	local verticalSpeed = root.AssemblyLinearVelocity.Y

	-- Landing: the velocity is already near zero on the landing frame, so use the last one.
	local landing = Config.Landing
	if grounded and not wasGrounded then
		local fallSpeed = -lastVerticalSpeed
		if fallSpeed >= landing.MinFallSpeed then
			landingDip = math.max(landingDip, math.min(fallSpeed * landing.DipPerFallSpeed, landing.MaxDip))
		end
	end
	landingDip = approach(landingDip, 0, landing.RecoverRate, deltaTime)
	wasGrounded = grounded
	lastVerticalSpeed = verticalSpeed

	-- Dash: the cooldown jumps up when one starts.
	if DashStartDetector.Update(dashDetector, root, clock) then
		dashKick = 1
		if not grounded then
			airDashPoseUntil = clock + Config.Dash.AirPoseTime
		end
	end
	dashKick = approach(dashKick, 0, Config.Dash.RecoverRate, deltaTime)
end

local function updateSway(yaw: number, deltaTime: number)
	local swayConfig = Config.Sway
	local target = 0
	if lastYaw and deltaTime > 0 then
		local yawRate = wrapAngle(yaw - lastYaw) / deltaTime
		-- Turning right lowers the yaw, which moves the arms left: they lag behind the view.
		target = math.clamp(yawRate * swayConfig.PerRadianPerSecond, -swayConfig.Max, swayConfig.Max)
	end
	lastYaw = yaw
	sway = approach(sway, target, swayConfig.Rate, deltaTime)
end

local function onRenderStep(deltaTime: number)
	local camera = Workspace.CurrentCamera
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not camera or not character or not humanoid or not root or humanoid.Health <= 0 then
		setVisible(camera, false)
		return
	end
	-- Only in first person, following this character. The camera mode is locked, but cutscenes or
	-- a death camera may move it. Compared with the camera's own focus, which the default camera
	-- sets in the same frame, so fast running never makes the arms flicker; the same check and
	-- limit as CursorController. The smoothing and slide offsets are this game's own and are
	-- still first person.
	local cameraPosition = camera.CFrame.Position
		- CameraSmoothingController.GetOffset()
		- SlideCameraController.GetOffset()
	local zoomDistance = (cameraPosition - camera.Focus.Position).Magnitude
	if camera.CameraSubject ~= humanoid or zoomDistance > CameraConfig.FirstPersonMaxDistance then
		setVisible(camera, false)
		return
	end
	setVisible(camera, true)

	clock += deltaTime
	local velocity = root.AssemblyLinearVelocity
	local groundSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local grounded = isGrounded(character, humanoid)
	local climbing = MovementState.Get(root, CLIMBING_ATTRIBUTE) == true
	local sliding = MovementState.Get(root, SLIDING_ATTRIBUTE) == true
	local dashing = MovementState.Get(root, DASHING_ATTRIBUTE) == true
	local sprintBlend = getSprintBlend(groundSpeed)

	-- Advance the gaits by distance, so the hands keep pace with the ground, up to a top rate.
	if grounded and not sliding then
		local stride = lerp(Config.Walk.StrideLength, Config.Walk.SprintStrideLength, sprintBlend)
		local cyclesPerSecond = math.min(groundSpeed / stride, Config.Walk.MaxCyclesPerSecond)
		walkPhase = (walkPhase + cyclesPerSecond * deltaTime) % 1
	end
	if climbing then
		climbPhase = (climbPhase + math.max(velocity.Y, 0) * deltaTime / Config.Climb.StrideLength) % 1
	end

	updateReactions(root, grounded, deltaTime)
	local airDashing = not grounded and not climbing and clock < airDashPoseUntil
	local dashPosing = dashing or airDashing

	local moving = grounded and groundSpeed > Config.Walk.MinSpeed
	moveWeight = approach(moveWeight, if moving then 1 else 0, Config.Walk.BlendRate, deltaTime)
	airWeight = approach(airWeight, if not grounded and not climbing then 1 else 0, Config.Air.BlendRate, deltaTime)
	climbWeight = approach(climbWeight, if climbing then 1 else 0, Config.Climb.BlendRate, deltaTime)
	slideWeight = approach(slideWeight, if sliding then 1 else 0, Config.Slide.BlendRate, deltaTime)
	local dashRate = if dashPosing then Config.Dash.InRate else Config.Dash.OutRate
	dashWeight = approach(dashWeight, if dashPosing then 1 else 0, dashRate, deltaTime)

	local isHeld = Carry.IsHeld(root)
	heldWeight = approach(heldWeight, if isHeld then 1 else 0, Config.Held.BlendRate, deltaTime)
	holdWeight = approach(holdWeight, if hold then 1 else 0, Config.Hold.BlendRate, deltaTime)

	local pitch, yaw = camera.CFrame:ToOrientation()
	updateDashDirection(root, dashing, airDashing, yaw)
	updateSway(yaw, deltaTime)
	local base = CFrame.new(camera.CFrame.Position) * CFrame.fromOrientation(pitch * Config.PitchFollow, yaw, 0)

	local reaction = Vector3.new(sway, Config.Dash.Lift * dashKick - landingDip, 0)
		+ dashLocalDirection * Config.Dash.Reach * dashKick
	local currentHold = hold
	if currentHold then
		local bob = math.sin(walkPhase * 2 * math.pi) * Config.Hold.BobAmplitude * moveWeight
		local frame = base * CFrame.new(reaction * Config.Hold.ReactionScale + Vector3.yAxis * bob)
		lastWrist = base:PointToObjectSpace(currentHold.GetWrist(frame))
	end

	local cframes = table.create(#partList)
	for _, arm in arms do
		local side = arm.side
		local target = getIdleHand(side)
			:Lerp(getWalkHand(side, sprintBlend), moveWeight)
			:Lerp(getSlideHand(side), slideWeight)
			:Lerp(getAirHand(side), airWeight)
			:Lerp(getClimbHand(side), climbWeight)
			-- Last, so an air dash shows over the air pose.
			:Lerp(getDashHand(side), dashWeight)
			+ reaction
		target = target:Lerp(getHeldHand(side), heldWeight)
		if side == RIGHT then
			target = target:Lerp(lastWrist, holdWeight)
			local throw = Config.Throw
			local throwWeight =
				Envelope.AttackHoldRelease(clock - threwAt, throw.AttackTime, throw.HoldTime, throw.ReleaseTime)
			target = target:Lerp(throw.Hand, throwWeight)
		end

		local shoulder = mirror(Config.Rig.Shoulder, side)
		local elbow, hand = ArmSolver.Solve(
			shoulder,
			target,
			mirror(Config.Rig.ElbowHint, side),
			Config.Rig.UpperArmLength,
			Config.Rig.ForearmLength
		)
		if side == RIGHT and currentHold then
			currentHold.Place(base * hand)
		end
		local foreFrame = segmentCFrame(elbow, hand)
		-- Same order as partList: upper, fore, hand.
		table.insert(cframes, base * segmentCFrame(shoulder, elbow))
		table.insert(cframes, base * foreFrame)
		table.insert(cframes, base * (foreFrame - foreFrame.Position + hand))
	end
	Workspace:BulkMoveTo(partList, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Puts something in the right hand, which then has its own shape: the plain one is hidden. nil: the
-- hand is empty. The hold's functions run on every frame in which the arms are drawn.
function FirstPersonArmsController.SetHold(newHold: Hold?)
	hold = newHold
	for _, arm in arms do
		if arm.side == RIGHT then
			arm.hand.Transparency = if newHold then 1 else 0
		end
	end
end

-- Swings the right arm forward, once.
function FirstPersonArmsController.PlayThrow()
	threwAt = clock
end

function FirstPersonArmsController.Start()
	if started or not Config.Enabled then
		return
	end
	started = true

	model = buildModel()
	resetAnimation()
	applyColors()
	table.insert(connections, localPlayer.CharacterAdded:Connect(resetAnimation))
	for _, attribute in { MonkeySkinConfig.FurColorAttribute, RoleConfig.RoleAttribute } do
		table.insert(connections, localPlayer:GetAttributeChangedSignal(attribute):Connect(applyColors))
	end
	RunService:BindToRenderStep(RENDER_STEP_NAME, RENDER_PRIORITY, onRenderStep)
end

function FirstPersonArmsController.Stop()
	if not started then
		return
	end
	started = false

	RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if model then
		model:Destroy()
		model = nil
	end
	table.clear(arms)
	table.clear(partList)
end

return FirstPersonArmsController
