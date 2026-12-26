--!strict
-- Slide. Runs inside the simulation, on client and server.
--
-- Pressing the slide key while sprinting on the ground starts a slide in the direction of travel:
-- a speed boost that bleeds off through friction, with only slight steering. The slide ends when
-- it slows to EndSpeed, after MaxDuration, or when the player leaves the ground. Jumping out of a
-- slide therefore keeps its speed, and Momentum carries it on from there.
-- All state lives in attributes on the root part, so a resimulated step gives the same result.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local Momentum = require(script.Parent.Momentum)
local Steering = require(script.Parent.Steering)

local SLIDING_ATTRIBUTE = "IsSliding"

local Slide = {}

export type SlideState = {
	isSlideHeld: boolean,
	isSprinting: boolean,
	isGrounded: boolean,
	canStart: boolean, -- False while another move, such as a dash, is running
	inputDirection: Vector3, -- The ControllerManager's MovingDirection
}

local function readNumber(root: BasePart, name: string): number
	return (root:GetAttribute(name) :: number?) or 0
end

local function flatten(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

function Slide.IsSliding(root: BasePart): boolean
	return root:GetAttribute(SLIDING_ATTRIBUTE) == true
end

function Slide.Simulate(humanoid: Humanoid, root: BasePart, state: SlideState, deltaTime: number)
	local config = MovementConfig.Slide
	local velocity = root.AssemblyLinearVelocity
	local horizontalSpeed = flatten(velocity).Magnitude

	local wasHeld = root:GetAttribute("SlideWasHeld") == true
	local isSliding = Slide.IsSliding(root)
	local cooldownLeft = math.max(readNumber(root, "SlideCooldownLeft") - deltaTime, 0)
	local timeLeft = readNumber(root, "SlideTimeLeft")
	local speed = readNumber(root, "SlideSpeed")
	local direction = (root:GetAttribute("SlideDirection") :: Vector3?) or Vector3.zero

	local pressed = state.isSlideHeld and not wasHeld
	local justStarted = false
	if not isSliding
		and pressed
		and state.isGrounded
		and state.isSprinting
		and state.canStart
		and cooldownLeft <= 0
		and horizontalSpeed >= config.MinStartSpeed
	then
		isSliding = true
		direction = flatten(velocity).Unit
		speed = math.min(math.max(horizontalSpeed, MovementConfig.Ground.SprintSpeed) + config.StartBoost, MovementConfig.Momentum.MaxSpeed)
		timeLeft = config.MaxDuration
		justStarted = true
	end

	if isSliding then
		-- Hitting a wall or an obstacle loses the speed for good. Smaller drops are the ground
		-- controller's pull between steps, which the slide overrides.
		if not justStarted and horizontalSpeed < speed * config.WallHitSpeedFraction then
			speed = horizontalSpeed
		end
		speed -= config.Friction * deltaTime
		timeLeft -= deltaTime

		if not state.isGrounded or timeLeft <= 0 or speed <= config.EndSpeed then
			-- In the air the velocity is left as it is: a slide jump keeps its speed.
			isSliding = false
			cooldownLeft = config.Cooldown
		else
			local input = flatten(state.inputDirection)
			if config.TurnRate > 0 and input.Magnitude > 0 then
				direction = Steering.RotateToward(direction, input.Unit, math.rad(config.TurnRate) * deltaTime)
			end
			root.AssemblyLinearVelocity = direction * speed + Vector3.yAxis * velocity.Y
			-- The ground controller aims for this speed too, so it does not brake the slide.
			Momentum.SetSpeed(humanoid, root, speed)
		end
	end

	root:SetAttribute(SLIDING_ATTRIBUTE, isSliding)
	root:SetAttribute("SlideWasHeld", state.isSlideHeld)
	root:SetAttribute("SlideCooldownLeft", cooldownLeft)
	root:SetAttribute("SlideTimeLeft", if isSliding then timeLeft else 0)
	root:SetAttribute("SlideSpeed", if isSliding then speed else 0)
	root:SetAttribute("SlideDirection", if isSliding then direction else Vector3.zero)
end

return Slide
