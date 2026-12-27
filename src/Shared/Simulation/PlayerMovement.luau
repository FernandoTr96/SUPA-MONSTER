--!strict
-- Player movement mechanics. Runs inside the simulation, on client and server.
-- State that changes during play lives in attributes (MovementState), so it can roll back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local Carry = require(script.Parent.Carry)
local Dash = require(script.Parent.Dash)
local JumpControl = require(script.Parent.JumpControl)
local Momentum = require(script.Parent.Momentum)
local Slide = require(script.Parent.Slide)
local Steering = require(script.Parent.Steering)
local Thrown = require(script.Parent.Thrown)
local MovementState = require(script.Parent.MovementState)

local MIN_MOVE_INPUT = 0.1
-- Fraction of the distance from the body's center to the feet where the low wall check starts.
local FEET_CHECK_HEIGHT = 0.85
-- Fractions of the climb reach in front of the body where the ledge check looks for a floor.
local LEDGE_CHECK_REACH_FRACTIONS = { 0.5, 1 }

type Movement = RoleConfig.Movement

local PlayerMovement = {}

PlayerMovement.Actions = {
	{
		-- Same keys as jump: hold jump against a wall to climb it. JumpControl reads it as the
		-- jump key for coyote time, the jump buffer and short hops.
		Name = "ClimbAction",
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
	{
		Name = "SlideAction", -- Press while sprinting
		Type = Enum.InputActionType.Bool,
		Keys = { Enum.KeyCode.V, Enum.KeyCode.ButtonB },
	},
}

-- Movement state comes from the ControllerManager: the Character Controller Library does not
-- keep Humanoid.MoveDirection and Humanoid.FloorMaterial up to date.
local function isGrounded(controllerManager: ControllerManager): boolean
	local active = controllerManager.ActiveController
	return active ~= nil and active:IsA("GroundController")
end

-- Applied every step, so the values hold after a respawn or when the avatar's mass changes.
local function applyHandling(movement: Movement, controllerManager: ControllerManager, root: BasePart)
	local ground = controllerManager:FindFirstChildOfClass("GroundController")
	if ground then
		ground.AccelerationTime = movement.Ground.AccelerationTime
		ground.DecelerationTime = movement.Ground.DecelerationTime
	end

	local air = controllerManager:FindFirstChildOfClass("AirController")
	if air then
		local steerLockLeft = (MovementState.Get(root, "WallJumpSteerLockLeft") :: number?) or 0
		air.MoveMaxForce = if steerLockLeft > 0 then 0 else movement.Air.Acceleration * root.AssemblyMass
		air.MaintainLinearMomentum = movement.Air.KeepsMomentum
	end
end

local function isActionHeld(context: Instance, name: string): boolean
	local action = context:FindFirstChild(name) :: InputAction?
	return action ~= nil and action:GetState() == true
end

-- Hold to sprint. Momentum turns that into the speed the controllers aim for.
local function simulateSpeed(movement: Movement, controllerManager: ControllerManager, humanoid: Humanoid, root: BasePart, context: Instance, deltaTime: number)
	local active = controllerManager.ActiveController
	if not active or not (active:IsA("GroundController") or active:IsA("AirController")) then
		return
	end
	Momentum.Simulate(humanoid, root, isActionHeld(context, "SprintAction"), isGrounded(controllerManager), movement, deltaTime)
end

-- Slide while sprinting. Runs after Momentum, whose target speed it overrides while sliding.
local function simulateSlide(movement: Movement, controllerManager: ControllerManager, humanoid: Humanoid, root: BasePart, context: Instance, deltaTime: number)
	Slide.Simulate(humanoid, root, {
		isSlideHeld = isActionHeld(context, "SlideAction"),
		isSprinting = isActionHeld(context, "SprintAction"),
		isGrounded = isGrounded(controllerManager),
		canStart = movement.Slide.Enabled and not Dash.IsDashing(root),
		inputDirection = controllerManager.MovingDirection,
	}, deltaTime)
end

-- Sharp cornering on the ground. In the air, the AirController and Momentum steer instead. A
-- slide steers on its own, and a dash holds its direction.
local function simulateSteering(movement: Movement, controllerManager: ControllerManager, root: BasePart, deltaTime: number)
	local move = controllerManager.MovingDirection
	if not isGrounded(controllerManager) or move.Magnitude <= MIN_MOVE_INPUT or Slide.IsSliding(root) or Dash.IsDashing(root) then
		return
	end
	Steering.Simulate(root, move, movement, deltaTime)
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
local function findWall(movement: Movement, origin: Vector3, direction: Vector3, params: RaycastParams): RaycastResult?
	local hit = workspace:Raycast(origin, direction * movement.Climb.Reach, params)
	if not hit or not hit.Instance.Anchored or math.abs(hit.Normal.Y) > movement.Climb.MaxWallTilt then
		return nil
	end
	return hit
end

-- True when there is a floor in front of the player, just below the feet: the top of the wall
-- they were climbing. Checked at several distances so thin walls count too.
local function hasLedgeInFront(movement: Movement, root: BasePart, direction: Vector3, feetDistance: number, params: RaycastParams): boolean
	local config = movement.Climb
	local down = -Vector3.yAxis * (feetDistance + config.LedgeCheckDepth)
	for _, reachFraction in LEDGE_CHECK_REACH_FRACTIONS do
		local hit = workspace:Raycast(root.Position + direction * config.Reach * reachFraction, down, params)
		if hit and hit.Normal.Y >= config.MinLedgeFloorUp then
			return true
		end
	end
	return false
end

-- Jumps backward off the wall being climbed, to escape a chaser. Either a new press of jump, in
-- any direction, or moving away from the wall with jump held. It works while climbing, for a short
-- grace time after, and for as long as the climbed wall stays within reach.
local function simulateWallJump(movement: Movement, controllerManager: ControllerManager, root: BasePart, context: Instance, deltaTime: number)
	local action = context:FindFirstChild("ClimbAction") :: InputAction?
	local character = root.Parent
	if not action or not character then
		return
	end

	local config = movement.WallJump
	local held = action:GetState() == true
	local wasHeld = MovementState.Get(root, "ClimbWasHeld") == true
	-- Zero when no wall was climbed since the last landing.
	local wallNormal = (MovementState.Get(root, "ClimbWallNormal") :: Vector3?) or Vector3.zero
	local graceLeft = math.max(((MovementState.Get(root, "WallJumpGraceLeft") :: number?) or 0) - deltaTime, 0)
	local steerLockLeft = math.max(((MovementState.Get(root, "WallJumpSteerLockLeft") :: number?) or 0) - deltaTime, 0)
	local jumpsLeft = (MovementState.Get(root, "WallJumpsLeft") :: number?) or config.MaxPerAirtime

	local active = controllerManager.ActiveController
	if isGrounded(controllerManager) then
		graceLeft = 0
		steerLockLeft = 0
		jumpsLeft = config.MaxPerAirtime
		wallNormal = Vector3.zero
	elseif active and active:IsA("AirController") and held and jumpsLeft > 0 and wallNormal ~= Vector3.zero then
		-- Climbable walls are close to vertical, so the flat part of the normal is never zero.
		local away = Vector3.new(wallNormal.X, 0, wallNormal.Z).Unit
		local move = controllerManager.MovingDirection
		local movesAway = move.Magnitude > MIN_MOVE_INPUT and move.Unit:Dot(away) >= config.MinAwayFromWall
		if
			(not wasHeld or movesAway)
			and (graceLeft > 0 or findWall(movement, root.Position, -away, makeRaycastParams(character)) ~= nil)
		then
			root.AssemblyLinearVelocity = away * config.AwaySpeed + Vector3.yAxis * config.UpSpeed
			MovementState.Set(root, "IsClimbing", false)
			graceLeft = 0
			steerLockLeft = config.SteerLockTime
			jumpsLeft -= 1
		end
	end

	MovementState.Set(root, "ClimbWasHeld", held)
	MovementState.Set(root, "ClimbWallNormal", wallNormal)
	MovementState.Set(root, "WallJumpGraceLeft", graceLeft)
	MovementState.Set(root, "WallJumpSteerLockLeft", steerLockLeft)
	MovementState.Set(root, "WallJumpsLeft", jumpsLeft)
end

-- Hold jump in the air while pushing into a wall to climb it. Climbing time is limited and the
-- climb slows from Speed to EndSpeed as it runs out. The player is pushed over the edge when
-- the feet pass the top.
local function simulateClimb(movement: Movement, controllerManager: ControllerManager, humanoid: Humanoid, root: BasePart, context: Instance, deltaTime: number)
	local action = context:FindFirstChild("ClimbAction") :: InputAction?
	local character = root.Parent
	if not action or not character then
		return
	end

	local config = movement.Climb
	local timeLeft = (MovementState.Get(root, "ClimbTimeLeft") :: number?) or config.MaxTime
	local wasClimbing = MovementState.Get(root, "IsClimbing") == true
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
		local wall = findWall(movement, root.Position, direction, params)
			or findWall(movement, root.Position - Vector3.yAxis * feetOffset, direction, params)

		if wall and -wall.Normal:Dot(direction) >= config.MinTowardWall then
			-- A jump keeps its own upward speed; climbing takes over once it slows down.
			local canStart = wasClimbing or root.AssemblyLinearVelocity.Y <= config.Speed
			if timeLeft > 0 and canStart then
				isClimbing = true
				local climbSpeed = config.EndSpeed + (config.Speed - config.EndSpeed) * (timeLeft / config.MaxTime)
				timeLeft -= deltaTime
				-- Gravity acts after this, so add back what it takes away in one step.
				local upSpeed = climbSpeed + workspace.Gravity * deltaTime
				root.AssemblyLinearVelocity = Vector3.yAxis * upSpeed - wall.Normal * config.WallPressSpeed
				-- Lets simulateWallJump jump off this wall, now or shortly after letting go.
				MovementState.Set(root, "ClimbWallNormal", wall.Normal)
				MovementState.Set(root, "WallJumpGraceLeft", movement.WallJump.GraceTime)
			end
		elseif wasClimbing and not wall and hasLedgeInFront(movement, root, direction, feetDistance, params) then
			root.AssemblyLinearVelocity = direction * config.LedgePushSpeed + Vector3.yAxis * config.LedgeLiftSpeed
			-- Over the top: jumping back would undo the climb.
			MovementState.Set(root, "WallJumpGraceLeft", 0)
			MovementState.Set(root, "ClimbWallNormal", Vector3.zero)
		end
	end

	MovementState.Set(root, "ClimbTimeLeft", timeLeft)
	MovementState.Set(root, "IsClimbing", isClimbing)
end

-- Dash burst on the ground, or one air dash per jump. Not during a slide or a climb.
local function simulateDash(movement: Movement, controllerManager: ControllerManager, humanoid: Humanoid, root: BasePart, context: Instance, deltaTime: number)
	local active = controllerManager.ActiveController
	Dash.Simulate(humanoid, root, {
		isDashHeld = isActionHeld(context, "DashAction"),
		isGrounded = isGrounded(controllerManager),
		isAirborne = active ~= nil and active:IsA("AirController") and MovementState.Get(root, "IsClimbing") ~= true,
		canStart = movement.Dash.Enabled and not Slide.IsSliding(root),
		inputDirection = controllerManager.MovingDirection,
		minMoveInput = MIN_MOVE_INPUT,
	}, deltaTime)
end

-- Jump assists and the player's gravity curve. Climbing sets its own vertical speed, so
-- JumpControl leaves the climb alone.
local function simulateJump(controllerManager: ControllerManager, root: BasePart, context: Instance, deltaTime: number)
	local active = controllerManager.ActiveController
	JumpControl.Simulate(root, {
		isJumpHeld = isActionHeld(context, "ClimbAction"),
		isGrounded = isGrounded(controllerManager),
		isAirborne = active ~= nil and active:IsA("AirController"),
		isClimbing = MovementState.Get(root, "IsClimbing") == true,
	}, deltaTime)
end

-- In the monster's hand, or thrown: no move runs. Keys held now do not count as new presses afterward.
local function suspend(movement: Movement, humanoid: Humanoid, root: BasePart, context: Instance)
	local isJumpHeld = isActionHeld(context, "ClimbAction")
	Dash.Cancel(root, isActionHeld(context, "DashAction"))
	Slide.Cancel(root, isActionHeld(context, "SlideAction"))
	JumpControl.Cancel(root, isJumpHeld)
	MovementState.Set(root, "IsClimbing", false)
	MovementState.Set(root, "ClimbWasHeld", isJumpHeld)
	MovementState.Set(root, "ClimbTimeLeft", movement.Climb.MaxTime)
	MovementState.Set(root, "ClimbWallNormal", Vector3.zero)
	MovementState.Set(root, "WallJumpGraceLeft", 0)
	MovementState.Set(root, "WallJumpSteerLockLeft", 0)
	Momentum.SetSpeed(humanoid, root, movement.Ground.WalkSpeed)
end

function PlayerMovement.SimulatePlayer(player: Player, humanoid: Humanoid, root: BasePart, context: Instance, deltaTime: number)
	local controllerManager = humanoid.Parent and humanoid.Parent:FindFirstChildOfClass("ControllerManager")
	if not controllerManager then
		return
	end
	local movement = RoleConfig.GetMovement(RoleConfig.GetRole(player))
	if Carry.IsHeld(root) or Thrown.IsThrown(root) then
		suspend(movement, humanoid, root, context)
		return
	end
	applyHandling(movement, controllerManager, root)
	simulateSpeed(movement, controllerManager, humanoid, root, context, deltaTime)
	simulateSlide(movement, controllerManager, humanoid, root, context, deltaTime)
	simulateSteering(movement, controllerManager, root, deltaTime)
	-- Before climbing: a wall jump rises faster than Climb.Speed, so the same press cannot also
	-- start a new climb.
	simulateWallJump(movement, controllerManager, root, context, deltaTime)
	simulateClimb(movement, controllerManager, humanoid, root, context, deltaTime)
	simulateJump(controllerManager, root, context, deltaTime) -- After climbing, which sets IsClimbing
	simulateDash(movement, controllerManager, humanoid, root, context, deltaTime)
end

return PlayerMovement
