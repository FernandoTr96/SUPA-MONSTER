--!strict
-- First-person monkey arms: procedural knuckle-walking arms drawn in front of the camera.
-- Cosmetic and client-only. It reads the local character's movement and never writes to it,
-- so it has no effect on the simulation or on what the server decides.
--
-- Each frame it picks a hand target per arm by blending poses (idle, knuckle walk, air,
-- climb), adds short reactions (landing slam, dash reach, turn sway), then solves a two-bone
-- arm from a fixed shoulder to that hand. All values live in FirstPersonArmsConfig.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.FirstPersonArmsConfig)
local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local CameraSmoothingController = require(script.Parent.CameraSmoothingController)

local RENDER_STEP_NAME = "FirstPersonArms"
-- After the camera has moved this frame and CameraSmoothingController (Camera + 2) has
-- offset it, so the arms do not trail behind the view.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 3
local MODEL_NAME = "FirstPersonArms"

-- Root part attributes written by PlayerMovement. Read only.
local CLIMBING_ATTRIBUTE = "IsClimbing"
local DASH_COOLDOWN_LEFT_ATTRIBUTE = "DashCooldownLeft"
-- A new dash raises DashCooldownLeft from 0 to a full cooldown. Smaller rises, and rises too
-- soon after the last dash, come from prediction corrections and must not replay the reach.
local DASH_DETECT_FRACTION = 0.5

local RIGHT = 1
local LEFT = -1
local SIDES = { RIGHT, LEFT }
local LEFT_PHASE_OFFSET = 0.5 -- The arms move half a cycle apart

local IK_REACH_MARGIN = 0.999 -- Keeps the arm a hair short of straight, so the elbow stays stable
local MIN_LENGTH = 1e-3
local VERTICAL_LIMIT = 0.95 -- Above this, a segment is too close to vertical to use Y as "up"

type Arm = {
	side: number,
	upper: BasePart,
	fore: BasePart,
	hand: BasePart,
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
local landingDip = 0
local dashKick = 0
local sway = 0
local lastYaw: number? = nil
local wasGrounded = true
local lastVerticalSpeed = 0
local lastDashCooldownLeft: number? = nil
local lastDashKickAt = -math.huge -- In animation clock time

local function resetAnimation()
	walkPhase = 0
	climbPhase = 0
	moveWeight = 0
	airWeight = 0
	climbWeight = 0
	landingDip = 0
	dashKick = 0
	sway = 0
	lastYaw = nil
	wasGrounded = true
	lastVerticalSpeed = 0
	lastDashCooldownLeft = nil
	lastDashKickAt = -math.huge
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

local function armPhase(phase: number, side: number): number
	return if side == RIGHT then phase else (phase + LEFT_PHASE_OFFSET) % 1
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
	local walk = MovementConfig.Ground.WalkSpeed
	local sprint = MovementConfig.Ground.SprintSpeed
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
	local progress, lift = gait(armPhase(walkPhase, side), walk.PlantFraction)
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

local function getClimbHand(side: number): Vector3
	local climb = Config.Climb
	local progress, lift = gait(armPhase(climbPhase, side), climb.PlantFraction)
	return Vector3.new(
		climb.HandX * side,
		lerp(climb.TopY, climb.BottomY, progress),
		climb.WallZ + lift * climb.LiftOut
	)
end

-- Two-bone arm. Returns the elbow, and the hand moved to the nearest reachable point.
local function solveArm(shoulder: Vector3, hand: Vector3, elbowHint: Vector3): (Vector3, Vector3)
	local upperLength = Config.Rig.UpperArmLength
	local foreLength = Config.Rig.ForearmLength
	local toHand = hand - shoulder
	local direction = if toHand.Magnitude > MIN_LENGTH then toHand.Unit else -Vector3.zAxis

	local minReach = math.abs(upperLength - foreLength) + MIN_LENGTH
	local maxReach = (upperLength + foreLength) * IK_REACH_MARGIN
	local distance = math.clamp(toHand.Magnitude, minReach, maxReach)
	local reachedHand = shoulder + direction * distance

	-- Law of cosines: how far along the shoulder-hand line the elbow sits, and how far off it.
	local along = (upperLength * upperLength - foreLength * foreLength + distance * distance) / (2 * distance)
	local offset = math.sqrt(math.max(upperLength * upperLength - along * along, 0))

	local pole = elbowHint - direction * elbowHint:Dot(direction)
	if pole.Magnitude < MIN_LENGTH then
		pole = direction:Cross(Vector3.xAxis)
	end
	return shoulder + direction * along + pole.Unit * offset, reachedHand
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
	local cooldownLeft = root:GetAttribute(DASH_COOLDOWN_LEFT_ATTRIBUTE)
	if typeof(cooldownLeft) == "number" then
		local threshold = MovementConfig.Dash.Cooldown * DASH_DETECT_FRACTION
		local rose = lastDashCooldownLeft ~= nil and cooldownLeft > lastDashCooldownLeft + threshold
		if rose and clock - lastDashKickAt > threshold then
			dashKick = 1
			lastDashKickAt = clock
		end
		lastDashCooldownLeft = cooldownLeft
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
	-- Only in first person. The camera mode is locked, but cutscenes or a death camera may move it.
	local head = character:FindFirstChild("Head") :: BasePart?
	local focus = if head then head.Position else root.Position
	-- Smoothing may hold the camera away from the head for a moment; that is still first person.
	local cameraPosition = camera.CFrame.Position - CameraSmoothingController.GetOffset()
	if (cameraPosition - focus).Magnitude > Config.FirstPersonMaxDistance then
		setVisible(camera, false)
		return
	end
	setVisible(camera, true)

	clock += deltaTime
	local velocity = root.AssemblyLinearVelocity
	local groundSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local grounded = isGrounded(character, humanoid)
	local climbing = root:GetAttribute(CLIMBING_ATTRIBUTE) == true
	local sprintBlend = getSprintBlend(groundSpeed)

	-- Advance the gaits by distance, so the hands keep pace with the ground.
	if grounded then
		local stride = lerp(Config.Walk.StrideLength, Config.Walk.SprintStrideLength, sprintBlend)
		walkPhase = (walkPhase + groundSpeed * deltaTime / stride) % 1
	end
	if climbing then
		climbPhase = (climbPhase + math.max(velocity.Y, 0) * deltaTime / Config.Climb.StrideLength) % 1
	end

	local moving = grounded and groundSpeed > Config.Walk.MinSpeed
	moveWeight = approach(moveWeight, if moving then 1 else 0, Config.Walk.BlendRate, deltaTime)
	airWeight = approach(airWeight, if not grounded and not climbing then 1 else 0, Config.Air.BlendRate, deltaTime)
	climbWeight = approach(climbWeight, if climbing then 1 else 0, Config.Climb.BlendRate, deltaTime)

	updateReactions(root, grounded, deltaTime)

	local pitch, yaw = camera.CFrame:ToOrientation()
	updateSway(yaw, deltaTime)
	local base = CFrame.new(camera.CFrame.Position) * CFrame.fromOrientation(pitch * Config.PitchFollow, yaw, 0)

	local reaction = Vector3.new(sway, Config.Dash.Lift * dashKick - landingDip, -Config.Dash.Reach * dashKick)
	local cframes = table.create(#partList)
	for _, arm in arms do
		local side = arm.side
		local target = getIdleHand(side)
			:Lerp(getWalkHand(side, sprintBlend), moveWeight)
			:Lerp(getAirHand(side), airWeight)
			:Lerp(getClimbHand(side), climbWeight)
			+ reaction

		local shoulder = mirror(Config.Rig.Shoulder, side)
		local elbow, hand = solveArm(shoulder, target, mirror(Config.Rig.ElbowHint, side))
		local foreFrame = segmentCFrame(elbow, hand)
		-- Same order as partList: upper, fore, hand.
		table.insert(cframes, base * segmentCFrame(shoulder, elbow))
		table.insert(cframes, base * foreFrame)
		table.insert(cframes, base * (foreFrame - foreFrame.Position + hand))
	end
	Workspace:BulkMoveTo(partList, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

function FirstPersonArmsController.Start()
	if started or not Config.Enabled then
		return
	end
	started = true

	model = buildModel()
	resetAnimation()
	table.insert(connections, localPlayer.CharacterAdded:Connect(resetAnimation))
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
