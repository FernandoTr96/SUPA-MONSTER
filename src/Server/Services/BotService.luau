--!strict
-- Simple bots for developer test matches: survivors that wander and run from monsters, and a
-- monster that chases the nearest survivor. They only walk, run and jump along Roblox's paths, not
-- through the movement simulation, so they do not climb, dash or slide like a player.

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevConfig = require(ReplicatedStorage.Shared.Config.DevConfig)
local GrabConfig = require(ReplicatedStorage.Shared.Config.GrabConfig)
local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local Carry = require(ReplicatedStorage.Shared.Simulation.Carry)
local Thrown = require(ReplicatedStorage.Shared.Simulation.Thrown)
local GrabService = require(script.Parent.GrabService)
local MapService = require(script.Parent.MapService)
local RoleService = require(script.Parent.RoleService)
local SkinService = require(script.Parent.SkinService)
local ThrowService = require(script.Parent.ThrowService)

type Role = RoleConfig.Role

type Bot = {
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Role: Role,
}

local Config = DevConfig.Bot
-- Roblox's default R15 animations.
local IDLE_ANIMATION = "rbxassetid://507766388"
local RUN_ANIMATION = "rbxassetid://507767714"
local MIN_RUN_SPEED = 1
-- Speed at which the run animation of a normal body matches the ground.
local RUN_ANIMATION_SPEED = 16
local MAX_FLEE_TURN = math.rad(60) -- Random turn while fleeing, so bots do not all run one way
local SPAWN_LIFT = 1 -- Of the feet above the ground

local BotService = {}

local random = Random.new()
local bots: { Bot } = {}
-- Replaced to stop every bot, including those still being created.
local session = {}

local function isAlive(humanoid: Humanoid?): boolean
	return humanoid ~= nil and humanoid.Health > 0
end

-- In a monster's hand, or thrown.
local function isHelpless(root: BasePart): boolean
	return Carry.IsHeld(root) or Thrown.IsThrown(root)
end

-- Positions of the living players and bots with a role, except those held or thrown.
local function getPositions(role: Role): { Vector3 }
	local positions = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = humanoid and humanoid.RootPart
		if root and isAlive(humanoid) and not isHelpless(root) and RoleService.GetRole(player) == role then
			table.insert(positions, root.Position)
		end
	end
	for _, bot in bots do
		if bot.Role == role and isAlive(bot.Humanoid) and not isHelpless(bot.Root) then
			table.insert(positions, bot.Root.Position)
		end
	end
	return positions
end

local function getNearest(from: Vector3, positions: { Vector3 }): (Vector3?, number)
	local nearest: Vector3? = nil
	local distance = math.huge
	for _, position in positions do
		local candidate = (position - from).Magnitude
		if candidate < distance then
			nearest, distance = position, candidate
		end
	end
	return nearest, distance
end

local function getRandomDirection(): Vector3
	local angle = random:NextNumber(0, 2 * math.pi)
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

-- Where the bot wants to go now, and whether it runs.
local function decide(bot: Bot): (Vector3?, boolean)
	local position = bot.Root.Position
	if bot.Role == "Monster" then
		local prey = getNearest(position, getPositions("Survivor"))
		return prey, true
	end

	local monster, distance = getNearest(position, getPositions("Monster"))
	if monster and distance <= Config.FleeDistance then
		local away = Vector3.new(position.X - monster.X, 0, position.Z - monster.Z)
		local direction = if away.Magnitude > 0 then away.Unit else getRandomDirection()
		local turn = CFrame.Angles(0, random:NextNumber(-MAX_FLEE_TURN, MAX_FLEE_TURN), 0)
		return position + turn:VectorToWorldSpace(direction) * Config.FleeStep, true
	end
	return position + getRandomDirection() * Config.WanderDistance, false
end

local function playAnimations(humanoid: Humanoid, bodyScale: number)
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local function load(id: string): AnimationTrack
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local track = (animator :: Animator):LoadAnimation(animation)
		track.Looped = true
		return track
	end
	local idle, run = load(IDLE_ANIMATION), load(RUN_ANIMATION)
	idle:Play()
	humanoid.Running:Connect(function(speed)
		if speed > MIN_RUN_SPEED and not run.IsPlaying then
			run:Play()
		elseif speed <= MIN_RUN_SPEED and run.IsPlaying then
			run:Stop()
		end
		if run.IsPlaying then
			run:AdjustSpeed(speed / (RUN_ANIMATION_SPEED * bodyScale)) -- Long legs move slower
		end
	end)
end

-- Above the bot's head, and in the announcement when it is the monster.
function BotService.GetName(number: number): string
	return `Bot {number}`
end

-- Yields. nil if Roblox could not build the character.
local function createBot(role: Role, number: number): Bot?
	local description: HumanoidDescription
	if role == "Monster" then
		description = RoleService.MakeMonsterDescription()
	else
		description = SkinService.MakeDescription()
	end
	local ok, result = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
	end)
	if not ok then
		warn(`[BotService] Could not create a bot: {result}`)
		return nil
	end

	local model = result :: Model
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not humanoid or not root then
		warn("[BotService] The bot has no Humanoid or root part")
		model:Destroy()
		return nil
	end
	model.Name = `{role}Bot{number}`
	humanoid.DisplayName = BotService.GetName(number)
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = Config.JumpHeight
	if role == "Survivor" then
		SkinService.Dress(model, SkinService.GetRandomFurColor())
		CollectionService:AddTag(model, RoleConfig.SurvivorBotTag)
	end
	-- Same group as players: bumping into a bot would cause corrections on the player's screen.
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = MovementConfig.Collision.PlayerGroup
		end
	end
	if role == "Monster" then
		RoleService.FinishMonsterBody(model, humanoid)
		CollectionService:AddTag(model, RoleConfig.MonsterTag)
	end
	return { Model = model, Humanoid = humanoid, Root = root, Role = role }
end

-- Walks a path until it ends, the bot gets stuck or it is time to decide again. Yields.
local function follow(bot: Bot, destination: Vector3, isCurrent: () -> boolean)
	local agent = if bot.Role == "Monster" then Config.Agent.Monster else Config.Agent.Survivor
	local path = PathfindingService:CreatePath({
		AgentRadius = agent.Radius,
		AgentHeight = agent.Height,
		AgentCanJump = true,
	})
	local ok = pcall(function()
		path:ComputeAsync(bot.Root.Position, destination)
	end)
	if not isCurrent() or isHelpless(bot.Root) then
		return
	end
	if not ok or path.Status ~= Enum.PathStatus.Success then
		-- No way there on foot: go straight for a moment, which also gets it off odd spots.
		bot.Humanoid:MoveTo(destination)
		task.wait(Config.ThinkInterval)
		return
	end

	local startedAt = os.clock()
	for index, waypoint in path:GetWaypoints() do
		if index == 1 then
			continue -- Where the bot already is
		end
		if waypoint.Action == Enum.PathWaypointAction.Jump then
			bot.Humanoid.Jump = true
		end
		bot.Humanoid:MoveTo(waypoint.Position)
		local closest = math.huge
		local closestAt = os.clock()
		while true do
			local offset = waypoint.Position - bot.Root.Position
			local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
			if distance <= Config.ArriveDistance then
				break
			end
			if distance < closest - 0.5 then
				closest, closestAt = distance, os.clock()
			elseif os.clock() - closestAt > Config.StuckTime then
				bot.Humanoid.Jump = true
				return
			end
			-- Monsters aim at a moving player, and survivors react to one that gets close.
			if os.clock() - startedAt > Config.ThinkInterval and (bot.Role == "Monster" or select(2, decide(bot))) then
				return
			end
			task.wait()
			if not isCurrent() or isHelpless(bot.Root) then
				return
			end
		end
	end
end

local function runBot(bot: Bot, isCurrent: () -> boolean)
	local ground = RoleConfig.GetMovement(bot.Role).Ground
	while isCurrent() do
		if isHelpless(bot.Root) then
			task.wait()
			continue
		end
		local destination, isRunning = decide(bot)
		bot.Humanoid.WalkSpeed = if isRunning then ground.SprintSpeed else ground.WalkSpeed
		if destination then
			follow(bot, destination, isCurrent)
		end
		task.wait() -- Never loops without yielding
	end
end

-- A monster bot grabs whoever it reaches, carries them for a while and throws them at another
-- survivor, or straight ahead, so that being held and thrown can be tested alone. GrabService and
-- ThrowService apply the same rules as for a player.
local function runGrabs(bot: Bot, isCurrent: () -> boolean)
	local config = Config.Grab
	while isCurrent() do
		if GrabService.TryGrab(bot.Model) then
			task.wait(config.HoldTime)
			local target = if config.Throws then getNearest(bot.Root.Position, getPositions("Survivor")) else nil
			local eyes = bot.Root.Position + Vector3.yAxis * bot.Root.Size.Y * GrabConfig.Reach.EyeHeight
			local offset = if target then target - eyes else Vector3.zero
			local aim = if offset.Magnitude > 0 then offset.Unit else nil
			local charge = random:NextNumber(config.ThrowCharge.Min, config.ThrowCharge.Max)
			if not config.Throws or not ThrowService.Throw(bot.Model, charge, aim) then
				GrabService.Release(bot.Model)
			end
			task.wait(config.RestTime)
		else
			task.wait(config.TryInterval)
		end
	end
end

local function spawnBot(role: Role, number: number, ownSession: any)
	local bot = createBot(role, number)
	if not bot then
		return
	end
	local ground = if session == ownSession then MapService.ClaimBotSpawn(bot.Model, role) else nil
	if not ground then
		bot.Model:Destroy()
		return
	end
	local height = bot.Root.Size.Y / 2 + bot.Humanoid.HipHeight + SPAWN_LIFT
	bot.Model:PivotTo(ground + Vector3.yAxis * height)
	bot.Model.Parent = workspace
	playAnimations(bot.Humanoid, if role == "Monster" then RoleConfig.MonsterBody.HeightScale else 1)
	table.insert(bots, bot)

	local function isCurrent(): boolean
		return session == ownSession and bot.Model.Parent ~= nil and isAlive(bot.Humanoid)
	end
	if role == "Monster" and Config.Grab.Enabled then
		task.spawn(runGrabs, bot, isCurrent)
	end
	runBot(bot, isCurrent)

	-- Died or fell out of the map: replace it while the match goes on.
	if session == ownSession then
		local index = table.find(bots, bot)
		if index then
			table.remove(bots, index)
		end
		bot.Model:Destroy()
		task.wait(Players.RespawnTime)
		if session == ownSession then
			spawnBot(role, number, ownSession)
		end
	end
end

-- Removes every bot.
function BotService.Clear()
	session = {}
	for _, bot in bots do
		bot.Model:Destroy()
	end
	table.clear(bots)
end

-- Replaces the bots. monsterNumber: which one is the monster, if any. Needs a loaded map. For
-- MonsterService.
function BotService.Spawn(count: number, monsterNumber: number?)
	BotService.Clear()
	local ownSession = session
	for number = 1, count do
		local role: Role = if number == monsterNumber then "Monster" else "Survivor"
		task.spawn(spawnBot, role, number, ownSession)
	end
end

return BotService
