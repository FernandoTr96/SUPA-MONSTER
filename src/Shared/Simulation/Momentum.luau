--!strict
-- Speed the controllers aim for, with momentum. Runs inside the simulation, on client and server.
--
-- The ControllerManager pushes the character toward MovingDirection * BaseMoveSpeed, and the
-- movement library takes BaseMoveSpeed from Humanoid.WalkSpeed. A fixed WalkSpeed therefore
-- brakes the player whenever they move faster than it: on landing from a fast jump, or when
-- steering in the air after a dash. Here the target speed follows the player's real speed:
-- - On the ground it never drops below walk or sprint speed. Extra speed brought in from the
--   air bleeds off at Momentum.CarryDecay instead of being cut at once.
-- - In the air it matches the current horizontal speed, so steering turns the player without
--   slowing them, and air control can never add speed beyond walk speed.
-- The target is kept in the MoveSpeed attribute so a resimulated step gives the same result.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local MovementState = require(script.Parent.MovementState)

local MOVE_SPEED_ATTRIBUTE = "MoveSpeed"

local Momentum = {}

local function getHorizontalSpeed(root: BasePart): number
	local velocity = root.AssemblyLinearVelocity
	return Vector3.new(velocity.X, 0, velocity.Z).Magnitude
end

-- Call once per step for a character on the ground or in the air. Other states, such as the
-- library's ladder climbing, are left alone.
function Momentum.Simulate(humanoid: Humanoid, root: BasePart, isSprinting: boolean, isGrounded: boolean, movement: RoleConfig.Movement, deltaTime: number)
	local ground = movement.Ground
	local config = movement.Momentum
	local horizontalSpeed = getHorizontalSpeed(root)
	local previous = (MovementState.Get(root, MOVE_SPEED_ATTRIBUTE) :: number?) or ground.WalkSpeed

	local moveSpeed: number
	if isGrounded then
		local base = if isSprinting then ground.SprintSpeed else ground.WalkSpeed
		-- Carried speed decays, and never exceeds what the player really has: running into a
		-- wall drops it at once, so it cannot be stored and released later.
		local carried = math.min(previous - config.CarryDecay * deltaTime, horizontalSpeed + config.MeasureTolerance)
		moveSpeed = math.max(base, carried)
	else
		moveSpeed = math.max(ground.WalkSpeed, horizontalSpeed)
	end
	moveSpeed = math.min(moveSpeed, config.MaxSpeed)

	Momentum.SetSpeed(humanoid, root, moveSpeed)
end

-- Sets the target speed directly, for mechanics such as the slide that drive the speed
-- themselves. Simulate carries on from this value on the next step.
function Momentum.SetSpeed(humanoid: Humanoid, root: BasePart, moveSpeed: number)
	MovementState.Set(root, MOVE_SPEED_ATTRIBUTE, moveSpeed)
	humanoid.WalkSpeed = moveSpeed
end

return Momentum
