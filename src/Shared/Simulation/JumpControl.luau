--!strict
-- Jump feel and the player's own gravity. Runs inside the simulation, on client and server.
-- The movement library still starts a normal jump from the ground; this module adds:
-- - Coyote time: jump for a moment after running off an edge.
-- - Jump buffer: a press just before landing jumps as soon as the player lands.
-- - Short hops: letting go of jump while rising cuts the jump.
-- - A gravity curve: rise, a short hang at the top, a quicker fall and a top fall speed.
-- State lives in attributes (MovementState), so a resimulated step gives the same result.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local JumpPhysics = require(script.Parent.JumpPhysics)
local MovementState = require(script.Parent.MovementState)

-- Upward speed, as a fraction of the takeoff speed, above which the player counts as already
-- jumping. Coyote and buffered jumps never fire above it, so they cannot stack on a real jump.
local ALREADY_JUMPING_FRACTION = 0.25

local JumpControl = {}

export type JumpState = {
	isJumpHeld: boolean,
	isGrounded: boolean,
	isAirborne: boolean, -- The AirController is active. Neither flag is set on a ladder.
	isClimbing: boolean,
}

local function readNumber(root: BasePart, name: string): number
	return (MovementState.Get(root, name) :: number?) or 0
end

-- Sets the upward speed of a jump. Sets rather than adds, so it can never double a jump.
local function launch(velocity: Vector3, takeoffSpeed: number): Vector3
	return Vector3.new(velocity.X, math.max(velocity.Y, takeoffSpeed), velocity.Z)
end

-- Forgets pending jumps, and leaves no coyote time for when the player is in the air again.
function JumpControl.Cancel(root: BasePart, isJumpHeld: boolean)
	MovementState.Set(root, "JumpWasHeld", isJumpHeld)
	MovementState.Set(root, "AirTime", MovementConfig.Jump.CoyoteTime * 2)
	MovementState.Set(root, "GroundedTime", 0)
	MovementState.Set(root, "JumpBufferLeft", 0)
	MovementState.Set(root, "JumpCanCut", false)
end

function JumpControl.Simulate(root: BasePart, state: JumpState, deltaTime: number)
	local config = MovementConfig.Jump
	local takeoffSpeed = JumpPhysics.GetTakeoffSpeed()
	local maxAssistSpeed = takeoffSpeed * ALREADY_JUMPING_FRACTION

	local wasHeld = MovementState.Get(root, "JumpWasHeld") == true
	local pressed = state.isJumpHeld and not wasHeld
	local airTime = readNumber(root, "AirTime")
	local groundedTime = readNumber(root, "GroundedTime")
	local bufferLeft = math.max(readNumber(root, "JumpBufferLeft") - deltaTime, 0)
	local canCut = MovementState.Get(root, "JumpCanCut") == true

	local velocity = root.AssemblyLinearVelocity
	local startVelocity = velocity

	if state.isGrounded then
		airTime = 0
		if pressed then
			-- The movement library jumps on this press.
			bufferLeft = 0
			canCut = true
		elseif bufferLeft > 0 and groundedTime > 0 and velocity.Y <= maxAssistSpeed then
			-- Waits one grounded step, so a jump the library already started is never doubled.
			velocity = launch(velocity, takeoffSpeed)
			bufferLeft = 0
			canCut = true
		else
			-- Letting go before leaving the ground means there is no jump left to cut.
			canCut = canCut and state.isJumpHeld
		end
		groundedTime += deltaTime
	elseif state.isAirborne then
		groundedTime = 0
		airTime += deltaTime

		if state.isClimbing then
			bufferLeft = 0
			canCut = false
		elseif pressed then
			if airTime <= config.CoyoteTime and velocity.Y <= maxAssistSpeed then
				velocity = launch(velocity, takeoffSpeed)
				canCut = true
			else
				bufferLeft = config.BufferTime
			end
		end

		if not state.isClimbing then
			if canCut and not state.isJumpHeld and velocity.Y > 0 then
				velocity = Vector3.new(velocity.X, velocity.Y * config.ReleaseCutFactor, velocity.Z)
				canCut = false
			elseif velocity.Y <= 0 then
				canCut = false -- Past the top: nothing left to cut
			end

			-- The engine applies Workspace.Gravity. Give back the difference, so the player feels
			-- the curve's gravity instead. Gravity above Workspace.Gravity is not supported.
			local lift = workspace.Gravity - JumpPhysics.GetGravity(velocity.Y)
			if lift > 0 then
				velocity += Vector3.yAxis * lift * deltaTime
			end
			if velocity.Y < -config.MaxFallSpeed then
				velocity = Vector3.new(velocity.X, -config.MaxFallSpeed, velocity.Z)
			end
		end
	else
		-- Ladder or no active controller: forget pending jumps.
		groundedTime = 0
		bufferLeft = 0
		canCut = false
	end

	if velocity ~= startVelocity then
		root.AssemblyLinearVelocity = velocity
	end
	MovementState.Set(root, "JumpWasHeld", state.isJumpHeld)
	MovementState.Set(root, "AirTime", airTime)
	MovementState.Set(root, "GroundedTime", groundedTime)
	MovementState.Set(root, "JumpBufferLeft", bufferLeft)
	MovementState.Set(root, "JumpCanCut", canCut)
end

return JumpControl
