--!strict
-- The monster throws the survivor in its hand. Every decision is made here, on the server: how hard,
-- which other survivors the body hits, and each impact, which goes to MonkeyImpact.
--
-- The client only sends its throw key and the direction it looks in, as InputActions of the
-- simulation. The charge is counted here. GrabService still decides who is held; Thrown moves the
-- body and finds the map.
--
-- As in GrabService, decisions run after each simulation step, and movement state is written by a
-- queue on the next one.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GrabConfig = require(ReplicatedStorage.Shared.Config.GrabConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local ThrowConfig = require(ReplicatedStorage.Shared.Config.ThrowConfig)
local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Carry = require(ReplicatedStorage.Shared.Simulation.Carry)
local Thrown = require(ReplicatedStorage.Shared.Simulation.Thrown)
local MonkeyImpact = require(script.Parent.Parent.Utility.MonkeyImpact)
local GrabService = require(script.Parent.GrabService)

local CONTEXT_NAME = "GameplayContext" -- Made by Simulation
local THROW_ACTION_NAME = "ThrowAction" -- Declared in Thrown
local AIM_ACTION_NAME = "ThrowAimAction"
local FLAT = Vector3.new(1, 0, 1)
-- After GrabService (1900), whose release stops the body, and before Simulation (2000).
local SIMULATION_PRIORITY = 1950
-- An aim is a unit vector. Anything else is not used.
local MIN_AIM_LENGTH = 0.9
local MAX_AIM_LENGTH = 1.1
-- Moving farther than this between two checks is a teleport, for example by MapService.
local TELEPORT_DISTANCE = 20

type Body = {
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Player: Player?, -- nil for a bot
}

type Flight = {
	Body: Body,
	Attacker: Player?,
	Hit: { [Model]: boolean }, -- Everyone in this throw, shared by all its flights
	Velocity: Vector3, -- At LastPosition
	LastPosition: Vector3,
	HasBegun: boolean, -- False until the simulation launches it
	HasHitMap: boolean, -- Only the first hit does damage, not the ones after a ricochet
}

type Request = {
	Charge: number,
	Aim: Vector3?,
}

local ThrowService = {}

local started = false
local impactRemote: RemoteEvent? = nil
local flights: { [Model]: Flight } = {}
local queue: { () -> () } = {}
local impacts: { { Root: BasePart, Impact: Thrown.Impact } } = {} -- Since the last decision

local wasKeyHeld: { [Player]: boolean } = {}
local chargeTimes: { [Player]: number } = {} -- Only while charging
local requests: { [Player]: Request } = {}

local function getLivingBody(model: Model?): Body?
	if not model or not model:IsDescendantOf(workspace) then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil
	end
	return { Model = model, Humanoid = humanoid, Root = root, Player = Players:GetPlayerFromCharacter(model) }
end

-- Every living survivor, player or bot, that nobody holds.
local function getFreeSurvivors(): { Body }
	local models: { Instance } = CollectionService:GetTagged(RoleConfig.SurvivorBotTag)
	for _, player in Players:GetPlayers() do
		if player.Character and RoleConfig.GetRole(player) == "Survivor" then
			table.insert(models, player.Character)
		end
	end
	local bodies = {}
	for _, model in models do
		local body = if model:IsA("Model") then getLivingBody(model) else nil
		if body and not Carry.IsHeld(body.Root) then
			table.insert(bodies, body)
		end
	end
	return bodies
end

local function beginFlight(body: Body, velocity: Vector3, attacker: Player?, hit: { [Model]: boolean })
	hit[body.Model] = true
	local flight: Flight = {
		Body = body,
		Attacker = attacker,
		Hit = hit,
		Velocity = velocity,
		LastPosition = body.Root.Position,
		HasBegun = false,
		HasHitMap = false,
	}
	flights[body.Model] = flight
	if not body.Player then
		body.Humanoid.PlatformStand = true -- Bots walk with the plain Humanoid, which would brake
	end
	table.insert(queue, function()
		Thrown.Begin(body.Root, velocity)
		flight.HasBegun = true
	end)
end

local function endFlight(flight: Flight)
	local body = flight.Body
	if flights[body.Model] ~= flight then
		return
	end
	flights[body.Model] = nil
	-- A monster that caught it in the air needs the bot to stay limp.
	if not body.Player and not Carry.IsHeld(body.Root) then
		body.Humanoid.PlatformStand = false
	end
	table.insert(queue, function()
		Thrown.End(body.Root)
	end)
end

local function isFlying(flight: Flight): boolean
	local current = getLivingBody(flight.Body.Model)
	return current ~= nil and current.Root == flight.Body.Root and not Carry.IsHeld(current.Root)
end

local function hasTeleported(flight: Flight): boolean
	return (flight.Body.Root.Position - flight.LastPosition).Magnitude > TELEPORT_DISTANCE
end

-- From the hand to the point the monster looks at.
local function getOffset(carrier: Body, victim: Body, aim: Vector3): Vector3
	local config = ThrowConfig.Launch
	local eyes = carrier.Root.Position + Vector3.yAxis * carrier.Root.Size.Y * GrabConfig.Reach.EyeHeight
	local params = Carry.MakeRaycastParams({ carrier.Model, victim.Model })
	local hit = workspace:Raycast(eyes, aim * config.AimRange, params)
	local distance = math.max(if hit then hit.Distance else config.AimRange, config.MinAimDistance)
	return eyes + aim * distance - victim.Root.Position
end

-- The launch direction that reaches the target despite the fall, up to MaxArc.
local function addArc(offset: Vector3, speed: number): Vector3
	local distance = offset.Magnitude
	local time = distance / speed
	local gravity = math.min(ThrowConfig.Flight.Gravity, workspace.Gravity)
	local fall = gravity * time * time / 2
	local maxRise = distance * math.tan(math.rad(ThrowConfig.Launch.MaxArc))
	return (offset + Vector3.yAxis * math.min(fall, maxRise)).Unit
end

-- Throws whoever this character holds. charge: 0 to 1. aim: a unit vector; without one, straight
-- ahead of the body. False if it holds nobody.
function ThrowService.Throw(carrierModel: Model, charge: number, aim: Vector3?): boolean
	local carrier = getLivingBody(carrierModel)
	local victim = getLivingBody(GrabService.GetVictim(carrierModel))
	if not carrier or not victim or MatchState.GetPhase() ~= "Playing" then
		return false
	end

	local config = ThrowConfig.Launch
	local offset = getOffset(carrier, victim, aim or carrier.Root.CFrame.LookVector)
	-- A running monster throws harder, but never off its aim.
	local ownSpeed = math.max(carrier.Root.AssemblyLinearVelocity:Dot(offset.Unit), 0)
	local speed = config.MinSpeed + (config.MaxSpeed - config.MinSpeed) * math.clamp(charge, 0, 1) + ownSpeed
	speed = math.min(speed, config.MaxSpeed)

	GrabService.Release(carrierModel)
	beginFlight(victim, addArc(offset, speed) * speed, carrier.Player, {})
	return true
end

-- How close the other body came to this one's path since the last check.
local function isInPath(flight: Flight, other: Body): boolean
	local config = ThrowConfig.MonkeyHit
	local from = flight.LastPosition
	local path = flight.Body.Root.Position - from
	local toOther = other.Root.Position - from
	local along = if path.Magnitude > 0 then math.clamp(toOther:Dot(path) / path:Dot(path), 0, 1) else 0
	local offset = toOther - path * along
	if (offset * FLAT).Magnitude > config.Radius or math.abs(offset.Y) > config.Height then
		return false
	end
	local params = Carry.MakeRaycastParams({ flight.Body.Model, other.Model })
	return workspace:Raycast(from + path * along, offset, params) == nil -- No wall in between
end

-- For the sounds, dust and blood that each client adds (ThrowImpactController).
local function showImpact(victim: Model, position: Vector3, normal: Vector3, speed: number)
	if impactRemote then
		impactRemote:FireAllClients(victim, position, normal, speed)
	end
end

local function hitOthers(flight: Flight)
	local config = ThrowConfig.MonkeyHit
	local thrown = flight.Body
	local hasHit = false
	for _, other in getFreeSurvivors() do
		local velocity = flight.Velocity
		local relative = velocity - other.Root.AssemblyLinearVelocity
		if flight.Hit[other.Model] or relative.Magnitude < config.MinSpeed or not isInPath(flight, other) then
			continue
		end
		flight.Hit[other.Model] = true
		hasHit = true

		local position = (thrown.Root.Position + other.Root.Position) / 2
		local push = velocity * config.PushShare
		push = Vector3.new(push.X, math.max(push.Y, config.PushLift), push.Z)
		showImpact(other.Model, position, -relative.Unit, relative.Magnitude * config.TargetShare)
		other.Root.AssemblyLinearVelocity = push -- Before the damage, so that a dead body flies too
		MonkeyImpact.Apply(other.Model, position, -relative * config.TargetShare, flight.Attacker)
		if other.Humanoid.Health > 0 then
			beginFlight(other, push, flight.Attacker, flight.Hit)
		end

		flight.Velocity = velocity * config.SpeedKept
		MonkeyImpact.Apply(thrown.Model, position, relative * config.ThrownShare, flight.Attacker)
		if thrown.Humanoid.Health <= 0 then
			break
		end
	end
	if hasHit then
		local slowed = flight.Velocity
		table.insert(queue, function()
			Thrown.SetVelocity(thrown.Root, slowed)
		end)
	else
		flight.Velocity = thrown.Root.AssemblyLinearVelocity
	end
	flight.LastPosition = thrown.Root.Position
end

local function decide()
	local newImpacts = impacts
	impacts = {}
	local isPlaying = MatchState.GetPhase() == "Playing"

	-- A copy, because a hit adds flights.
	for _, flight in table.clone(flights) do
		if not flight.HasBegun then
			continue
		elseif not isPlaying or not isFlying(flight) or hasTeleported(flight) then
			endFlight(flight)
		else
			hitOthers(flight)
		end
	end

	for _, entry in newImpacts do
		local model = entry.Root.Parent
		local flight = if model and model:IsA("Model") then flights[model] else nil
		if flight and flight.Body.Root == entry.Root then
			if not Thrown.IsThrown(entry.Root) then
				endFlight(flight)
			end
			local impact = entry.Impact
			showImpact(flight.Body.Model, impact.Position, impact.Normal, impact.Velocity.Magnitude)
			if not flight.HasHitMap then
				flight.HasHitMap = true
				MonkeyImpact.Apply(flight.Body.Model, impact.Position, impact.Velocity, flight.Attacker)
			end
		end
	end

	for _, flight in table.clone(flights) do
		if flight.HasBegun and not Thrown.IsThrown(flight.Body.Root) then
			endFlight(flight) -- The time ran out
		end
	end

	local newRequests = requests
	requests = {}
	for player, request in newRequests do
		if player.Character then
			ThrowService.Throw(player.Character, request.Charge, request.Aim)
		end
	end
end

local function readAim(context: Instance): Vector3?
	local action = context:FindFirstChild(AIM_ACTION_NAME) :: InputAction?
	local aim: unknown = action and action:GetState()
	if typeof(aim) ~= "Vector3" then
		return nil
	end
	local length = aim.Magnitude
	-- False for NaN too.
	return if length >= MIN_AIM_LENGTH and length <= MAX_AIM_LENGTH then aim.Unit else nil
end

local function readKeys(player: Player, deltaTime: number)
	local context = player:FindFirstChild(CONTEXT_NAME)
	local action = context and context:FindFirstChild(THROW_ACTION_NAME) :: InputAction?
	local isHeld = action ~= nil and action:GetState() == true
	local wasHeld = wasKeyHeld[player] == true
	wasKeyHeld[player] = isHeld

	local character = player.Character
	local chargeTime = chargeTimes[player]
	if not context or not character or not GrabService.GetVictim(character) then
		chargeTimes[player] = nil -- Only a press made while holding someone counts
	elseif isHeld then
		if chargeTime then
			chargeTimes[player] = chargeTime + deltaTime
		elseif not wasHeld then
			chargeTimes[player] = 0
		end
	elseif chargeTime then
		chargeTimes[player] = nil
		requests[player] = {
			Charge = chargeTime / ThrowConfig.Launch.ChargeTime,
			Aim = readAim(context),
		}
	end
end

-- Inside the simulation, so only properties and methods with simulation access.
local function step(deltaTime: number)
	local changes = queue
	queue = {} -- First, so that an error cannot leave a change to be repeated on every step
	for _, change in changes do
		change()
	end

	for _, flight in flights do
		if hasTeleported(flight) then
			Thrown.End(flight.Body.Root) -- Or the lost speed would count as an impact
		elseif not flight.Body.Player then
			Thrown.Simulate(flight.Body.Root, deltaTime) -- Simulation only runs for players
		end
	end

	for _, player in Players:GetPlayers() do
		readKeys(player, deltaTime)
	end
end

function ThrowService.Start()
	if started then
		return
	end
	started = true
	impactRemote = Remotes.Get("ThrowImpact")

	Thrown.SetImpactHandler(function(root, impact)
		table.insert(impacts, { Root = root, Impact = impact })
	end)
	RunService:BindToSimulation(step, Enum.StepFrequency.Hz60, SIMULATION_PRIORITY)
	RunService.PostSimulation:Connect(decide)
	Players.PlayerRemoving:Connect(function(player)
		wasKeyHeld[player] = nil
		chargeTimes[player] = nil
		requests[player] = nil
	end)
end

return ThrowService
