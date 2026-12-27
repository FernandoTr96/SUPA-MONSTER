--!strict
-- Dash. Runs inside the simulation, on client and server.
--
-- A short burst at Dash.Speed in the direction the player is moving (forward when standing
-- still). The simulation drives the burst itself and sets the controllers' target speed to it:
-- a one-off impulse would be braked away by the ground controller within a few frames, because
-- Momentum keeps its target at walk or sprint speed. When the burst ends on the ground the speed
-- drops to Dash.ExitSpeed and Momentum takes over. Leaving the ground ends it with the velocity
-- untouched, so a dash jump keeps its speed.
-- In the air (jump-dash) one dash is allowed per jump: a single push of Dash.AirImpulse with a
-- short hop, no burst. Landing gives it back. Both dashes share the cooldown.
-- All state lives in attributes (MovementState), so a resimulated step gives the same result.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local Momentum = require(script.Parent.Momentum)
local MovementState = require(script.Parent.MovementState)

local DASHING_ATTRIBUTE = "IsDashing"
-- Read by FirstPersonArmsController to play the dash reach: it jumps to a full cooldown when a
-- dash starts.
local COOLDOWN_ATTRIBUTE = "DashCooldownLeft"

local Dash = {}

export type DashState = {
	isDashHeld: boolean,
	isGrounded: boolean,
	isAirborne: boolean, -- In the air and not climbing: only then can an air dash start
	canStart: boolean, -- False while another move, such as a slide, is running
	inputDirection: Vector3, -- The ControllerManager's MovingDirection
	minMoveInput: number, -- Smaller input counts as standing still
}

local function readNumber(root: BasePart, name: string): number
	return (MovementState.Get(root, name) :: number?) or 0
end

local function flatten(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Where the player is moving, or forward when standing still.
local function getStartDirection(root: BasePart, state: DashState): Vector3
	local move = flatten(state.inputDirection)
	if move.Magnitude > state.minMoveInput then
		return move.Unit
	end
	return flatten(root.CFrame.LookVector).Unit
end

function Dash.IsDashing(root: BasePart): boolean
	return MovementState.Get(root, DASHING_ATTRIBUTE) == true
end

-- Ends a dash at once, leaving the velocity alone. The cooldown keeps its value.
function Dash.Cancel(root: BasePart, isDashHeld: boolean)
	MovementState.Set(root, DASHING_ATTRIBUTE, false)
	MovementState.Set(root, "DashWasHeld", isDashHeld)
	MovementState.Set(root, "DashTimeLeft", 0)
	MovementState.Set(root, "DashSpeed", 0)
	MovementState.Set(root, "DashDirection", Vector3.zero)
	MovementState.Set(root, "AirDashUsed", false)
end

function Dash.Simulate(humanoid: Humanoid, root: BasePart, state: DashState, deltaTime: number)
	local config = MovementConfig.Dash
	local velocity = root.AssemblyLinearVelocity
	local horizontalSpeed = flatten(velocity).Magnitude

	local wasHeld = MovementState.Get(root, "DashWasHeld") == true
	local isDashing = Dash.IsDashing(root)
	local cooldownLeft = math.max(readNumber(root, COOLDOWN_ATTRIBUTE) - deltaTime, 0)
	local timeLeft = readNumber(root, "DashTimeLeft")
	local speed = readNumber(root, "DashSpeed")
	local direction = (MovementState.Get(root, "DashDirection") :: Vector3?) or Vector3.zero
	local airDashUsed = not state.isGrounded and MovementState.Get(root, "AirDashUsed") == true

	local justStarted = false
	local pressed = state.isDashHeld and not wasHeld and state.canStart and cooldownLeft <= 0
	if pressed and not isDashing and state.isAirborne and not airDashUsed then
		local push = velocity + getStartDirection(root, state) * config.AirImpulse
		root.AssemblyLinearVelocity = Vector3.new(push.X, math.max(push.Y, config.AirLift), push.Z)
		airDashUsed = true
		cooldownLeft = config.Cooldown
	elseif pressed and not isDashing and state.isGrounded then
		isDashing = true
		justStarted = true
		direction = getStartDirection(root, state)
		-- Never slower than the player already is.
		speed = math.max(config.Speed, horizontalSpeed)
		timeLeft = config.Duration
		cooldownLeft = config.Cooldown
	end

	if isDashing then
		timeLeft -= deltaTime
		local hitSomething = not justStarted and horizontalSpeed < speed * config.WallHitSpeedFraction
		if not state.isGrounded or hitSomething then
			-- In the air the velocity is left as it is: a dash jump keeps its speed.
			isDashing = false
		elseif timeLeft <= 0 then
			isDashing = false
			local exitSpeed = math.min(config.ExitSpeed, speed)
			root.AssemblyLinearVelocity = direction * exitSpeed + Vector3.yAxis * velocity.Y
			Momentum.SetSpeed(humanoid, root, exitSpeed)
		else
			root.AssemblyLinearVelocity = direction * speed + Vector3.yAxis * velocity.Y
			-- The ground controller aims for this speed too, so it does not brake the burst.
			Momentum.SetSpeed(humanoid, root, speed)
		end
	end

	MovementState.Set(root, DASHING_ATTRIBUTE, isDashing)
	MovementState.Set(root, "DashWasHeld", state.isDashHeld)
	MovementState.Set(root, COOLDOWN_ATTRIBUTE, cooldownLeft)
	MovementState.Set(root, "DashTimeLeft", if isDashing then timeLeft else 0)
	MovementState.Set(root, "DashSpeed", if isDashing then speed else 0)
	MovementState.Set(root, "DashDirection", if isDashing then direction else Vector3.zero)
	MovementState.Set(root, "AirDashUsed", airDashUsed)
end

return Dash
