--!strict
-- Player movement mechanics. Runs inside the simulation, on client and server.
-- State that changes during play lives in attributes on the root part, so it can roll back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)

local MIN_MOVE_INPUT = 0.1
-- Fraction of the distance from the body's center to the feet where the low wall check starts.
local FEET_CHECK_HEIGHT = 0.85

local PlayerMovement = {}

PlayerMovement.Actions = {
	{
		Name = "ClimbAction", -- Same keys as jump: hold jump against a wall to climb it
		Type = Enum.InputActionType.Bool,
		Keys = { Enum.KeyCode.Space, Enum.KeyCode.ButtonA },
	},
	{
		Name = "SprintAction",
		Type = Enum.InputActionType.Bool,
		Keys = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 },
	},
	{
		Name = "DashAction",
		Type = Enum.InputActionType.Bool,
		Keys = { Enum.KeyCode.Q, Enum.KeyCode.ButtonY },
	},
}

-- Movement state comes from the ControllerManager: the Character Controller Library does not
-- keep Humanoid.MoveDirection and Humanoid.FloorMaterial up to date.
local function isGrounded(controllerManager: ControllerManager): boolean
	local active = controllerManager.ActiveController
	return active ~= nil and active:IsA("GroundController")
end

-- Applied every step, so the values hold after a respawn or when the avatar's mass changes.
local function applyHandling(controllerManager: ControllerManager, root: BasePart)
	local ground = controllerManager:FindFirstChildOfClass("GroundController")
	if ground then
		ground.AccelerationTime = MovementConfig.Ground.AccelerationTime
		ground.DecelerationTime = MovementConfig.Ground.DecelerationTime
	end

	local air = controllerManager:FindFirstChildOfClass("AirController")
	if air then
		air.MoveMaxForce = MovementConfig.Air.Acceleration * root.AssemblyMass
		air.MaintainLinearMomentum = MovementConfig.Air.KeepsMomentum
	end
end

-- Hold to sprint. In the air the speed stays as it was at takeoff.
local function simulateSprint(controllerManager: ControllerManager, humanoid: Humanoid, context: Instance)
	local action = context:FindFirstChild("SprintAction") :: InputAction?
	if not action or not isGrounded(controllerManager) then
		return
	end
	local isSprinting = action:GetState() == true
	humanoid.WalkSpeed = if isSprinting then MovementConfig.Ground.SprintSpeed else MovementConfig.Ground.WalkSpeed
end

-- Finds a climbable wall in a direction. Only anchored parts count, so players and loose props
-- cannot be climbed.
local function findWall(origin: Vector3, direction: Vector3, character: Instance): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true

	local hit = workspace:Raycast(origin, direction * MovementConfig.Climb.Reach, params)
	if not hit or not hit.Instance.Anchored or math.abs(hit.Normal.Y) > MovementConfig.Climb.MaxWallTilt then
		return nil
	end
	return hit
end

-- Hold jump in the air while pushing into a wall to climb it. Climbing time is limited, and the
-- player is pushed over the edge when the feet pass the top.
local function simulateClimb(controllerManager: ControllerManager, humanoid: Humanoid, root: BasePart, context: Instance, deltaTime: number)
	local action = context:FindFirstChild("ClimbAction") :: InputAction?
	local character = root.Parent
	if not action or not character then
		return
	end

	local config = MovementConfig.Climb
	local timeLeft = (root:GetAttribute("ClimbTimeLeft") :: number?) or config.MaxTime
	local wasClimbing = root:GetAttribute("IsClimbing") == true
	local isClimbing = false

	local active = controllerManager.ActiveController
	local move = controllerManager.MovingDirection
	if isGrounded(controllerManager) then
		timeLeft = config.MaxTime
	elseif active and active:IsA("AirController") and action:GetState() == true and move.Magnitude > MIN_MOVE_INPUT then
		local direction = Vector3.new(move.X, 0, move.Z).Unit
		local feetOffset = (humanoid.HipHeight + root.Size.Y / 2) * FEET_CHECK_HEIGHT
		local wall = findWall(root.Position, direction, character)
			or findWall(root.Position - Vector3.yAxis * feetOffset, direction, character)

		if wall and -wall.Normal:Dot(direction) >= config.MinTowardWall then
			-- A jump keeps its own upward speed; climbing takes over once it slows down.
			local canStart = wasClimbing or root.AssemblyLinearVelocity.Y <= config.Speed
			if timeLeft > 0 and canStart then
				isClimbing = true
				timeLeft -= deltaTime
				-- Gravity acts after this, so add back what it takes away in one step.
				local upSpeed = config.Speed + workspace.Gravity * deltaTime
				root.AssemblyLinearVelocity = Vector3.yAxis * upSpeed - wall.Normal * config.WallPressSpeed
			end
		elseif wasClimbing and not wall then
			root.AssemblyLinearVelocity = direction * config.LedgePushSpeed + Vector3.yAxis * config.LedgeLiftSpeed
		end
	end

	root:SetAttribute("ClimbTimeLeft", timeLeft)
	root:SetAttribute("IsClimbing", isClimbing)
end

-- Dashes where the player is moving, or forward when standing still.
local function getDashDirection(controllerManager: ControllerManager, root: BasePart): Vector3
	local move = controllerManager.MovingDirection
	local direction = if move.Magnitude > MIN_MOVE_INPUT then move else root.CFrame.LookVector
	return Vector3.new(direction.X, 0, direction.Z).Unit
end

local function simulateDash(controllerManager: ControllerManager, root: BasePart, context: Instance)
	local action = context:FindFirstChild("DashAction") :: InputAction?
	if not action then
		return
	end

	local held = action:GetState() == true
	local wasHeld = root:GetAttribute("DashWasHeld") == true
	local readyAt = (root:GetAttribute("DashReadyAt") :: number?) or 0
	local now = time()

	if held and not wasHeld and isGrounded(controllerManager) and now >= readyAt then
		root:ApplyImpulse(getDashDirection(controllerManager, root) * MovementConfig.Dash.Impulse * root.AssemblyMass)
		readyAt = now + MovementConfig.Dash.Cooldown
	end

	root:SetAttribute("DashWasHeld", held)
	root:SetAttribute("DashReadyAt", readyAt)
end

function PlayerMovement.SimulatePlayer(humanoid: Humanoid, root: BasePart, context: Instance, deltaTime: number)
	local controllerManager = humanoid.Parent and humanoid.Parent:FindFirstChildOfClass("ControllerManager")
	if not controllerManager then
		return
	end
	applyHandling(controllerManager, root)
	simulateSprint(controllerManager, humanoid, context)
	simulateClimb(controllerManager, humanoid, root, context, deltaTime)
	simulateDash(controllerManager, root, context)
end

return PlayerMovement
