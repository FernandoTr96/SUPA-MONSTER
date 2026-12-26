--!strict
-- Ground steering. Runs inside the simulation, on client and server.
--
-- The GroundController only reaches a new direction through its limited acceleration, so a
-- sprinting player drifts wide around corners. Each step on the ground, this turns the current
-- horizontal velocity toward the input direction at Steering.TurnRate, keeping most of the speed.
-- Sharp reversals are left to the controller, so turning back still brakes and has weight.
-- No state is kept: a resimulated step gives the same result from the same velocity and input.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)

local RIGHT_ANGLE = math.pi / 2
-- Below this angle the velocity already points where the player wants to go.
local MIN_TURN_ANGLE = math.rad(0.5)

local Steering = {}

-- Turns a flat unit direction toward another by at most maxTurn radians. Returns the new
-- direction and the angle actually turned. Shared with the slide.
function Steering.RotateToward(current: Vector3, wanted: Vector3, maxTurn: number): (Vector3, number)
	local angle = math.acos(math.clamp(current:Dot(wanted), -1, 1))
	local turn = math.min(angle, maxTurn)
	-- Positive Y in the cross product means the wanted direction is a positive turn around Y.
	if current:Cross(wanted).Y < 0 then
		turn = -turn
	end
	return CFrame.fromAxisAngle(Vector3.yAxis, turn):VectorToWorldSpace(current), math.abs(turn)
end

-- inputDirection is the ControllerManager's MovingDirection. The caller checks that the player is
-- on the ground and pressing a direction.
function Steering.Simulate(root: BasePart, inputDirection: Vector3, movement: RoleConfig.Movement, deltaTime: number)
	local config = movement.Steering
	if config.TurnRate <= 0 then
		return
	end

	local velocity = root.AssemblyLinearVelocity
	local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = horizontal.Magnitude
	local flatInput = Vector3.new(inputDirection.X, 0, inputDirection.Z)
	if speed < config.MinSpeed or flatInput.Magnitude <= 0 then
		return
	end

	local current = horizontal / speed
	local wanted = flatInput.Unit
	local angle = math.acos(math.clamp(current:Dot(wanted), -1, 1))
	if angle < MIN_TURN_ANGLE or angle > math.rad(config.MaxAssistAngle) then
		return
	end

	local turned, turnedAngle = Steering.RotateToward(current, wanted, math.rad(config.TurnRate) * deltaTime)
	local keptSpeed = speed * math.max(1 - config.TurnSpeedLoss * turnedAngle / RIGHT_ANGLE, 0)

	root.AssemblyLinearVelocity = turned * keptSpeed + Vector3.yAxis * velocity.Y
end

return Steering
