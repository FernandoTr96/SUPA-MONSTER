--!strict
-- The flight of a thrown survivor. Runs inside the simulation, on client and server, so the thrown
-- player's client predicts it.
--
-- ThrowService starts it, on the server. From there the body flies on its own: no move runs and air
-- control is off (PlayerMovement stands aside) until it hits the map or the time runs out. Other
-- characters never collide with it, so ThrowService looks for those.
-- State lives in attributes (MovementState), so a resimulated step gives the same result.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ThrowConfig = require(ReplicatedStorage.Shared.Config.ThrowConfig)
local Carry = require(script.Parent.Carry)
local MovementState = require(script.Parent.MovementState)

-- Above 0 while flying.
local TIME_LEFT_ATTRIBUTE = "ThrownTimeLeft"
-- Velocity set on the last step, to notice when something stopped the body.
local VELOCITY_ATTRIBUTE = "ThrownVelocity"
-- While above 0, other forces cannot slow the body: it has just been launched or sent off a wall.
local LAUNCH_LEFT_ATTRIBUTE = "ThrownLaunchLeft"
local RICOCHETS_ATTRIBUTE = "ThrownRicochets"
local MIN_SPEED = 0.01

export type Impact = {
	Position: Vector3,
	Normal: Vector3, -- Of the surface, away from it
	-- Direction the body was moving in. The length is how hard it hit, not how fast it was: less
	-- when it only grazed the surface.
	Velocity: Vector3,
}

type Contact = {
	Position: Vector3,
	Normal: Vector3,
}

local Thrown = {}

Thrown.Actions = {
	{
		Name = "ThrowAction", -- Read by ThrowService, on the server
		Type = Enum.InputActionType.Bool,
		Keys = ThrowConfig.Keys,
	},
	{
		-- Where the monster looks, as a unit vector. The server cannot see a client's camera, so
		-- ThrowController fires it. Read by ThrowService, which checks it.
		Name = "ThrowAimAction",
		Type = Enum.InputActionType.Direction3D,
		Keys = {},
		IsScripted = true,
	},
}

-- Set by ThrowService. The server never repeats a step, so each impact is reported once.
local onImpact: ((root: BasePart, impact: Impact) -> ())? = nil

function Thrown.SetImpactHandler(handler: (root: BasePart, impact: Impact) -> ())
	onImpact = handler
end

function Thrown.IsThrown(root: BasePart): boolean
	return ((MovementState.Get(root, TIME_LEFT_ATTRIBUTE) :: number?) or 0) > 0
end

local function setVelocity(root: BasePart, velocity: Vector3)
	root.AssemblyLinearVelocity = velocity
	MovementState.Set(root, VELOCITY_ATTRIBUTE, velocity)
end

-- The next three are for ThrowService, from inside the simulation.

function Thrown.Begin(root: BasePart, velocity: Vector3)
	MovementState.Set(root, TIME_LEFT_ATTRIBUTE, ThrowConfig.Flight.MaxTime)
	MovementState.Set(root, LAUNCH_LEFT_ATTRIBUTE, ThrowConfig.Flight.LaunchTime)
	MovementState.Set(root, RICOCHETS_ATTRIBUTE, 0)
	setVelocity(root, velocity)
end

-- Changes the speed of a body that is flying. Does nothing if it no longer is.
function Thrown.SetVelocity(root: BasePart, velocity: Vector3)
	if Thrown.IsThrown(root) then
		setVelocity(root, velocity)
	end
end

function Thrown.End(root: BasePart)
	MovementState.Set(root, TIME_LEFT_ATTRIBUTE, 0)
end

-- What the body reaches in this step: something in its way, or the ground under its feet.
local function findContact(root: BasePart, velocity: Vector3, deltaTime: number): Contact?
	local character = root.Parent
	local speed = velocity.Magnitude
	if not character or speed < MIN_SPEED then
		return nil
	end
	local config = ThrowConfig.Flight
	local params = Carry.MakeRaycastParams({ character })
	local ahead = velocity.Unit * (speed * deltaTime + config.Margin)
	local hit: RaycastResult? = nil
	for _, height in config.CheckHeights do
		local origin = root.Position + Vector3.yAxis * height
		local found = workspace:Spherecast(origin, config.Radius, ahead, params)
		if found and (not hit or found.Distance < hit.Distance) then
			hit = found
		end
	end
	if not hit and velocity.Y < 0 then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local feet = root.Size.Y / 2 + (if humanoid then humanoid.HipHeight else 0)
		local down = feet - velocity.Y * deltaTime + config.Margin
		hit = workspace:Raycast(root.Position, -Vector3.yAxis * down, params)
	end
	return if hit then { Position = hit.Position, Normal = hit.Normal } else nil
end

-- One step of a thrown body, player or bot. Does nothing if it is not flying.
function Thrown.Simulate(root: BasePart, deltaTime: number)
	local timeLeft = (MovementState.Get(root, TIME_LEFT_ATTRIBUTE) :: number?) or 0
	if timeLeft <= 0 then
		return
	end
	if Carry.IsHeld(root) then
		Thrown.End(root) -- Caught in the air
		return
	end

	local config = ThrowConfig.Flight
	local set = (MovementState.Get(root, VELOCITY_ATTRIBUTE) :: Vector3?) or Vector3.zero
	-- What gravity alone leaves of the velocity set on the last step.
	local expected = set - Vector3.yAxis * workspace.Gravity * deltaTime
	local velocity = root.AssemblyLinearVelocity
	local launchLeft = (MovementState.Get(root, LAUNCH_LEFT_ATTRIBUTE) :: number?) or 0
	if launchLeft > 0 then
		MovementState.Set(root, LAUNCH_LEFT_ATTRIBUTE, math.max(launchLeft - deltaTime, 0))
		velocity = expected
	end

	local contact = findContact(root, expected, deltaTime)
	local lost = velocity - expected
	if not contact and lost.Magnitude > config.MaxSpeedLoss then
		contact = { Position = root.Position, Normal = lost.Unit }
	end
	if contact then
		local impactConfig = ThrowConfig.Impact
		local normal = contact.Normal
		local into = math.max(-expected:Dot(normal), 0)
		local along = expected + normal * into
		local hardness = math.min(into + impactConfig.GrazeShare * along.Magnitude, expected.Magnitude)
		local away = along * impactConfig.Slip + normal * into * impactConfig.Bounce
		local ricochets = (MovementState.Get(root, RICOCHETS_ATTRIBUTE) :: number?) or 0
		if into >= impactConfig.RicochetSpeed and ricochets < impactConfig.MaxRicochets then
			if normal.Y >= 0 then -- Not into a ceiling
				away += Vector3.yAxis * impactConfig.RicochetLift
			end
			MovementState.Set(root, RICOCHETS_ATTRIBUTE, ricochets + 1)
			MovementState.Set(root, LAUNCH_LEFT_ATTRIBUTE, config.LaunchTime)
			MovementState.Set(root, TIME_LEFT_ATTRIBUTE, math.max(timeLeft - deltaTime, 0))
			setVelocity(root, away)
		else
			root.AssemblyLinearVelocity = away
			Thrown.End(root)
		end
		if onImpact and hardness > 0 then
			onImpact(root, { Position = contact.Position, Normal = normal, Velocity = expected.Unit * hardness })
		end
		return
	end

	-- The engine applies Workspace.Gravity after this. Give back the difference.
	local lift = math.max(workspace.Gravity - config.Gravity, 0)
	setVelocity(root, velocity + Vector3.yAxis * lift * deltaTime)
	MovementState.Set(root, TIME_LEFT_ATTRIBUTE, math.max(timeLeft - deltaTime, 0))
end

function Thrown.SimulatePlayer(_player: Player, humanoid: Humanoid, root: BasePart, _context: Instance, deltaTime: number)
	if not Thrown.IsThrown(root) then
		return
	end
	-- PlayerMovement sets it again on the first step after the flight.
	local controllerManager = humanoid.Parent and humanoid.Parent:FindFirstChildOfClass("ControllerManager")
	local air = controllerManager and controllerManager:FindFirstChildOfClass("AirController")
	if air then
		air.MoveMaxForce = 0
	end
	Thrown.Simulate(root, deltaTime)
end

return Thrown
