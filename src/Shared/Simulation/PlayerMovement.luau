--!strict
-- Player movement mechanics. Runs inside the simulation, on client and server.
-- State that changes during play lives in attributes on the root part, so it can roll back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)

local MIN_MOVE_INPUT = 0.1
-- Fraction of the distance from the body's center to the feet where the low wall check starts.
local FEET_CHECK_HEIGHT = 0.85
-- Fractions of the climb reach in front of the body where the ledge check looks for a floor.
local LEDGE_CHECK_REACH_FRACTIONS = { 0.5, 1 }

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

-- Rays see what the player's body would collide with: no other players, no pass-through props.
local function makeRaycastParams(character: Instance): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	params.CollisionGroup = MovementConfig.Collision.PlayerGroup
	return params
end

-- Finds a climbable wall in a direction. Only anchored parts count, so players and loose props
-- cannot be climbed.
local function findWall(origin: Vector3, direction: Vector3, params: RaycastParams): RaycastResult?
	local hit = workspace:Raycast(origin, direction * MovementConfig.Climb.Reach, params)
	if not hit or not hit.Instance.Anchored or math.abs(hit.Normal.Y) > MovementConfig.Climb.MaxWallTilt then
		return nil
	end
	return hit
end

-- True when there is a floor in front of the player, just below the feet: the top of the wall
-- they were climbing. Checked at several distances so thin walls count too.
local function hasLedgeInFront(root: BasePart, direction: Vector3, feetDistance: number, params: RaycastParams): boolean
	local config = MovementConfig.Climb
	local down = -Vector3.yAxis * (feetDistance + config.LedgeCheckDepth)
	for _, reachFraction in LEDGE_CHECK_REACH_FRACTIONS do
		local hit = workspace:Raycast(root.Position + direction * config.Reach * reachFraction, down, params)
		if hit and hit.Normal.Y >= config.MinLedgeFloorUp then
			return true
		end
	end
	return false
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
		local params = makeRaycastParams(character)
		local feetDistance = humanoid.HipHeight + root.Size.Y / 2
		local feetOffset = feetDistance * FEET_CHECK_HEIGHT
		local wall = findWall(root.Position, direction, params)
			or findWall(root.Position - Vector3.yAxis * feetOffset, direction, params)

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
		elseif wasClimbing and not wall and hasLedgeInFront(root, direction, feetDistance, params) then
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

-- The cooldown counts down by the step's deltaTime, like ClimbTimeLeft, so client and server
-- always hold the same value and a resimulated step gives the same result.
local function simulateDash(controllerManager: ControllerManager, root: BasePart, context: Instance, deltaTime: number)
	local action = context:FindFirstChild("DashAction") :: InputAction?
	if not action then
		return
	end

	local held = action:GetState() == true
	local wasHeld = root:GetAttribute("DashWasHeld") == true
	local cooldownLeft = math.max(((root:GetAttribute("DashCooldownLeft") :: number?) or 0) - deltaTime, 0)

	if held and not wasHeld and isGrounded(controllerManager) and cooldownLeft <= 0 then
		root:ApplyImpulse(getDashDirection(controllerManager, root) * MovementConfig.Dash.Impulse * root.AssemblyMass)
		cooldownLeft = MovementConfig.Dash.Cooldown
	end

	root:SetAttribute("DashWasHeld", held)
	root:SetAttribute("DashCooldownLeft", cooldownLeft)
end

-- Lighter gravity for the player only. The engine applies Workspace.Gravity; in the air this
-- gives back the difference, so the player falls with RiseGravity or FallGravity instead.
-- Climbing sets its own vertical speed, so it is left alone.
local function simulateGravity(controllerManager: ControllerManager, root: BasePart, deltaTime: number)
	local active = controllerManager.ActiveController
	if not active or not active:IsA("AirController") or root:GetAttribute("IsClimbing") == true then
		return
	end
	local velocity = root.AssemblyLinearVelocity
	local targetGravity = if velocity.Y > 0 then MovementConfig.Jump.RiseGravity else MovementConfig.Jump.FallGravity
	local lift = workspace.Gravity - targetGravity
	if lift > 0 then
		root.AssemblyLinearVelocity = velocity + Vector3.yAxis * lift * deltaTime
	end
end

function PlayerMovement.SimulatePlayer(humanoid: Humanoid, root: BasePart, context: Instance, deltaTime: number)
	local controllerManager = humanoid.Parent and humanoid.Parent:FindFirstChildOfClass("ControllerManager")
	if not controllerManager then
		return
	end
	applyHandling(controllerManager, root)
	simulateSprint(controllerManager, humanoid, context)
	simulateClimb(controllerManager, humanoid, root, context, deltaTime)
	simulateGravity(controllerManager, root, deltaTime) -- After climbing, which sets IsClimbing
	simulateDash(controllerManager, root, context, deltaTime)
end

return PlayerMovement
