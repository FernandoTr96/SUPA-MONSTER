--!strict
-- A bot that stands still in developer test matches, to try things on. It has a survivor's body,
-- never moves by itself, is never picked as the monster and other bots ignore it. If it dies, it
-- comes back to the same place.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevConfig = require(ReplicatedStorage.Shared.Config.DevConfig)
local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local MapService = require(script.Parent.MapService)
local SkinService = require(script.Parent.SkinService)

type Body = {
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
}

local Config = DevConfig.StillBot
local NAME = "Still bot"
local IDLE_ANIMATION = "rbxassetid://507766388" -- Roblox's default R15 one
local CHECK_INTERVAL = 0.25
local GROUND_CLEARANCE = 0.5
local WALL_CLEARANCE = 2
local GROUND_SEARCH_DEPTH = 100

local StillBotService = {}

-- Replaced to stop the bot, also while it is still being created.
local session = {}
local currentBody: Body? = nil
-- The ground point where it stands, and comes back to.
local home: CFrame? = nil

-- Yields. nil if Roblox could not build the character.
local function createBody(): Body?
	local ok, result = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(
			SkinService.MakeDescription(),
			Enum.HumanoidRigType.R15
		)
	end)
	if not ok then
		warn(`[StillBotService] Could not create the bot: {result}`)
		return nil
	end
	local model = result :: Model
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not humanoid or not root then
		warn("[StillBotService] The bot has no Humanoid or root part")
		model:Destroy()
		return nil
	end
	model.Name = "StillBot"
	humanoid.DisplayName = NAME
	humanoid.WalkSpeed = 0
	SkinService.Dress(model, SkinService.GetRandomFurColor())
	CollectionService:AddTag(model, RoleConfig.SurvivorBotTag) -- The monster can grab it
	-- Same group as players, who pass through it like through each other.
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = MovementConfig.Collision.PlayerGroup
		end
	end
	return { Model = model, Humanoid = humanoid, Root = root }
end

local function standAt(body: Body, ground: CFrame)
	local height = body.Root.Size.Y / 2 + body.Humanoid.HipHeight + GROUND_CLEARANCE
	body.Model:PivotTo(ground + Vector3.yAxis * height)
	body.Root.AssemblyLinearVelocity = Vector3.zero
	body.Root.AssemblyAngularVelocity = Vector3.zero
end

local function playIdle(humanoid: Humanoid)
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local animation = Instance.new("Animation")
	animation.AnimationId = IDLE_ANIMATION
	local track = (animator :: Animator):LoadAnimation(animation)
	track.Looped = true
	track:Play()
end

-- Keeps one bot standing at home until the session changes. Yields.
local function run(ownSession: any)
	while session == ownSession do
		local body = createBody()
		if not body then
			return
		end
		local ground = if session == ownSession then home or MapService.ClaimBotSpawn(body.Model, "Survivor") else nil
		if not ground then
			body.Model:Destroy()
			return
		end
		home = ground
		currentBody = body
		standAt(body, ground)
		body.Model.Parent = workspace
		playIdle(body.Humanoid)

		while session == ownSession and body.Humanoid.Health > 0 and body.Root:IsDescendantOf(workspace) do
			task.wait(CHECK_INTERVAL)
		end
		if session ~= ownSession then
			return -- Clear removed it
		end
		task.wait(Players.RespawnTime) -- Time to see how it fell
		body.Model:Destroy()
	end
end

-- Needs a loaded map.
function StillBotService.Spawn()
	StillBotService.Clear()
	task.spawn(run, session)
end

function StillBotService.Clear()
	session = {}
	home = nil
	if currentBody then
		currentBody.Model:Destroy()
		currentBody = nil
	end
end

-- Stands the bot in front of the player, facing them. Does nothing if there is no ground there.
function StillBotService.BringTo(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not root or not home then
		return
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude == 0 then
		return
	end
	local direction = look.Unit

	-- The players' group, so the rays go through characters.
	local params = RaycastParams.new()
	params.CollisionGroup = MovementConfig.Collision.PlayerGroup
	params.RespectCanCollide = true
	local wall = workspace:Raycast(root.Position, direction * (Config.BringDistance + WALL_CLEARANCE), params)
	local distance = if wall then math.max(wall.Distance - WALL_CLEARANCE, 0) else Config.BringDistance
	local above = root.Position + direction * distance
	local floor = workspace:Raycast(above, -Vector3.yAxis * GROUND_SEARCH_DEPTH, params)
	if not floor then
		return
	end

	local ground = CFrame.lookAlong(floor.Position, -direction)
	home = ground
	local body = currentBody
	-- Dead: it comes back at the new place.
	if body and body.Humanoid.Health > 0 and body.Root:IsDescendantOf(workspace) then
		standAt(body, ground)
	end
end

return StillBotService
