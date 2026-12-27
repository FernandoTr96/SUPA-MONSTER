--!strict
-- The monster grabs a survivor and lets go. Every decision is made here, on the server.
--
-- The client only sends its grab key, as an InputAction of the simulation. It never says whom it
-- grabs: the server picks from where everyone is. Players and bots, on both sides, follow the same
-- rules. Carry keeps the held body in the hand.
--
-- Decisions run after each simulation step, where all properties can be read. Movement state may
-- only be written inside the simulation, so changes wait in a queue for the next step.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GrabConfig = require(ReplicatedStorage.Shared.Config.GrabConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local Carry = require(ReplicatedStorage.Shared.Simulation.Carry)

local CONTEXT_NAME = "GameplayContext" -- Made by Simulation
local ACTION_NAME = "GrabAction" -- Declared in Carry
local FLAT = Vector3.new(1, 0, 1)
-- Before Simulation, which uses the default of 2000: a change takes effect in the same step.
local SIMULATION_PRIORITY = 1900

type Body = {
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Player: Player?, -- nil for a bot
}

type Hold = {
	Carrier: Body,
	Victim: Body,
}

local GrabService = {}

local started = false
local holds: { [Model]: Hold } = {} -- By the monster's character
-- Changes of movement state for the next simulation step, in order.
local queue: { () -> () } = {}

local wasKeyHeld: { [Player]: boolean } = {}
local hasPressed: { [Player]: boolean } = {} -- Since the last decision
local lastPressAt: { [Player]: number } = {}
-- Until when a press that found nobody can still grab.
local pressEndsAt: { [Player]: number } = {}
-- Until when a released character cannot be grabbed.
local safeUntil: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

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

-- A player has the role; a bot has the tag.
local function hasRole(body: Body, role: RoleConfig.Role): boolean
	if body.Player then
		return RoleConfig.GetRole(body.Player) == role
	end
	local tag = if role == "Monster" then RoleConfig.MonsterTag else RoleConfig.SurvivorBotTag
	return CollectionService:HasTag(body.Model, tag)
end

-- Still the same living character on the same side. Fails after a death, a respawn, a change of
-- role, or when the player or bot is gone.
local function isStillValid(body: Body, role: RoleConfig.Role): boolean
	local current = getLivingBody(body.Model)
	return current ~= nil and current.Root == body.Root and current.Player == body.Player and hasRole(current, role)
end

local function isPlaying(): boolean
	return MatchState.GetPhase() == "Playing"
end

local function isHeldByAnyone(model: Model): boolean
	for _, hold in holds do
		if hold.Victim.Model == model then
			return true
		end
	end
	return false
end

-- How good a target is, lower is better, or nil if it cannot be reached.
local function getScore(carrier: Body, victim: Body): number?
	local reach = GrabConfig.Reach
	local offset = victim.Root.Position - carrier.Root.Position
	local flat = offset * FLAT
	local distance = flat.Magnitude
	if distance > reach.Distance or math.abs(offset.Y) > reach.Height then
		return nil
	end

	local look = carrier.Root.CFrame.LookVector * FLAT
	local facing = if distance > 0 and look.Magnitude > 0 then look.Unit:Dot(flat.Unit) else 1
	if distance > reach.TouchingDistance and facing < math.cos(math.rad(reach.MaxAngle)) then
		return nil
	end

	local eyes = carrier.Root.Position + Vector3.yAxis * carrier.Root.Size.Y * reach.EyeHeight
	local params = Carry.MakeRaycastParams({ carrier.Model, victim.Model })
	if workspace:Raycast(eyes, victim.Root.Position - eyes, params) then
		return nil -- A wall in between
	end
	return distance * (2 - facing) -- Close, and where the monster looks
end

local function findVictim(carrier: Body): Body?
	local candidates: { Instance } = CollectionService:GetTagged(RoleConfig.SurvivorBotTag)
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(candidates, player.Character)
		end
	end

	local best: Body? = nil
	local bestScore = math.huge
	local now = os.clock()
	for _, candidate in candidates do
		local body = if candidate:IsA("Model") then getLivingBody(candidate) else nil
		if
			not body
			or not hasRole(body, "Survivor")
			or isHeldByAnyone(body.Model)
			or now < (safeUntil[body.Model] or 0)
		then
			continue
		end
		local score = getScore(carrier, body)
		if score and score < bestScore then
			best, bestScore = body, score
		end
	end
	return best
end

local function beginHold(carrier: Body, victim: Body)
	holds[carrier.Model] = { Carrier = carrier, Victim = victim }
	if not victim.Player then
		victim.Humanoid.PlatformStand = true -- Bots walk with the plain Humanoid
	end
	CollectionService:AddTag(victim.Model, RoleConfig.HeldTag)

	local carrierName = carrier.Model.Name
	local heldFrom = carrier.Root.CFrame:ToObjectSpace(victim.Root.CFrame)
	table.insert(queue, function()
		Carry.Begin(victim.Root, carrierName, heldFrom)
	end)
end

local function endHold(hold: Hold)
	local victim = hold.Victim
	holds[hold.Carrier.Model] = nil
	safeUntil[victim.Model] = os.clock() + GrabConfig.Timing.RegrabDelay
	if not victim.Player then
		victim.Humanoid.PlatformStand = false
	end
	CollectionService:RemoveTag(victim.Model, RoleConfig.HeldTag)
	table.insert(queue, function()
		Carry.End(victim.Root)
	end)
end

-- Grabs the best survivor within reach of a monster's character. False if there is none, or if the
-- monster cannot grab now.
function GrabService.TryGrab(carrierModel: Model): boolean
	local carrier = getLivingBody(carrierModel)
	if not carrier or not isPlaying() or holds[carrierModel] or not hasRole(carrier, "Monster") then
		return false
	end
	local victim = findVictim(carrier)
	if not victim then
		return false
	end
	beginHold(carrier, victim)
	return true
end

-- The character that this one holds, or nil.
function GrabService.GetVictim(carrierModel: Model): Model?
	local hold = holds[carrierModel]
	return if hold then hold.Victim.Model else nil
end

-- Lets go of whoever this character holds, if anyone.
function GrabService.Release(carrierModel: Model)
	local hold = holds[carrierModel]
	if hold then
		endHold(hold)
	end
end

local function onPress(player: Player, now: number)
	if now - (lastPressAt[player] or -math.huge) < GrabConfig.Timing.PressInterval then
		return
	end
	lastPressAt[player] = now
	local character = player.Character
	if character and holds[character] then
		GrabService.Release(character)
	else
		pressEndsAt[player] = now + GrabConfig.Timing.PressWindow
	end
end

local function decide()
	local playing = isPlaying()
	for _, hold in table.clone(holds) do
		if not playing or not isStillValid(hold.Carrier, "Monster") or not isStillValid(hold.Victim, "Survivor") then
			endHold(hold)
		end
	end

	local now = os.clock()
	for player in hasPressed do
		onPress(player, now)
	end
	table.clear(hasPressed)

	for player, endsAt in table.clone(pressEndsAt) do
		local character = player.Character
		if now > endsAt or not character or GrabService.TryGrab(character) then
			pressEndsAt[player] = nil
		end
	end
end

-- Inside the simulation, so only properties and methods with simulation access.
local function step(deltaTime: number)
	local changes = queue
	queue = {} -- First, so that an error cannot leave a change to be repeated on every step
	for _, change in changes do
		change()
	end

	for _, hold in holds do
		if not hold.Victim.Player then
			Carry.Simulate(hold.Victim.Root, deltaTime) -- Simulation only runs for players
		end
	end

	for _, player in Players:GetPlayers() do
		local context = player:FindFirstChild(CONTEXT_NAME)
		local action = context and context:FindFirstChild(ACTION_NAME) :: InputAction?
		local isHeld = action ~= nil and action:GetState() == true
		if isHeld and not wasKeyHeld[player] and RoleConfig.GetRole(player) == "Monster" then
			hasPressed[player] = true
		end
		wasKeyHeld[player] = isHeld
	end
end

function GrabService.Start()
	if started then
		return
	end
	started = true

	RunService:BindToSimulation(step, Enum.StepFrequency.Hz60, SIMULATION_PRIORITY)
	RunService.PostSimulation:Connect(decide)
	Players.PlayerRemoving:Connect(function(player)
		wasKeyHeld[player] = nil
		hasPressed[player] = nil
		lastPressAt[player] = nil
		pressEndsAt[player] = nil
	end)
end

return GrabService
