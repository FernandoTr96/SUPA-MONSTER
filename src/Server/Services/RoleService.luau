--!strict
-- Decides who is a survivor and who is the monster, and gives the monster its body. The simulation
-- reads the role to choose the movement values (RoleConfig).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonsterSkinConfig = require(ReplicatedStorage.Shared.Config.MonsterSkinConfig)
local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local SkinBuilder = require(script.Parent.Parent.Utility.SkinBuilder)

type Role = RoleConfig.Role

local HUMANOID_TIMEOUT = 10
-- How Roblox's camera places itself on a normal R15 body, in studs. For a tall body it adds only
-- half of the extra root part height, which would leave the view at the monster's neck.
local CAMERA_HEAD_HEIGHT = 1.5
local NORMAL_ROOT_HEIGHT = 2
local GROUND_SEARCH_UP = 1

local RoleService = {}

local started = false

-- A plain R15 body, larger and without clothes or accessories. The skin's shapes are placed for its
-- proportions, so nothing comes from the player's avatar. Also used for the monster bot.
function RoleService.MakeMonsterDescription(): HumanoidDescription
	local body = RoleConfig.MonsterBody
	local description = Instance.new("HumanoidDescription")
	description.HeightScale = body.HeightScale
	description.WidthScale = body.WidthScale
	description.DepthScale = body.DepthScale
	description.HeadScale = body.HeadScale
	description.BodyTypeScale = 0
	description.ProportionScale = 0
	return description
end

-- After the description is applied: weight, camera height and skin. Also used for the monster bot.
function RoleService.FinishMonsterBody(character: Model, humanoid: Humanoid)
	local body = RoleConfig.MonsterBody
	-- Keeps the weight of a normal body: the character controller has limited force and torque, and
	-- a body many times heavier would turn badly or fall over.
	local volume = body.HeightScale * body.WidthScale * body.DepthScale
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			local current = part.CurrentPhysicalProperties
			part.CustomPhysicalProperties = PhysicalProperties.new(
				current.Density / volume,
				current.Friction,
				current.Elasticity,
				current.FrictionWeight,
				current.ElasticityWeight
			)
		end
	end

	local root = humanoid.RootPart
	if root then
		local cameraHeight = CAMERA_HEAD_HEIGHT + (root.Size.Y - NORMAL_ROOT_HEIGHT) / 2
		humanoid.CameraOffset = Vector3.yAxis * (CAMERA_HEAD_HEIGHT * body.HeightScale - cameraHeight)
	end

	local bodyScale = Vector3.new(body.WidthScale, body.HeightScale, body.DepthScale)
	SkinBuilder.Dress(character, MonsterSkinConfig, bodyScale, body.HeadScale)
end

-- The body grows from its center, which can leave the feet inside the floor.
local function liftOutOfGround(character: Model, humanoid: Humanoid)
	local root = humanoid.RootPart
	if not root then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	params.CollisionGroup = MovementConfig.Collision.PlayerGroup
	local standingHeight = root.Size.Y / 2 + humanoid.HipHeight
	local origin = root.Position + Vector3.yAxis * GROUND_SEARCH_UP
	local hit = workspace:Raycast(origin, -Vector3.yAxis * (standingHeight + GROUND_SEARCH_UP), params)
	if hit then
		local lift = hit.Position.Y + standingHeight - root.Position.Y
		character:PivotTo(character:GetPivot() + Vector3.yAxis * lift)
	end
end

-- Yields. The character already moves like the monster if this fails.
local function applyMonsterBody(player: Player, character: Model)
	CollectionService:AddTag(character, RoleConfig.MonsterTag)
	local humanoid = character:WaitForChild("Humanoid", HUMANOID_TIMEOUT)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	if not SkinBuilder.WaitForAppearance(player, character) then
		return
	end
	local ok, problem = pcall(function()
		humanoid:ApplyDescriptionAsync(RoleService.MakeMonsterDescription())
		RoleService.FinishMonsterBody(character, humanoid)
		liftOutOfGround(character, humanoid)
	end)
	-- Failing because the character is gone is normal.
	if not ok and character.Parent then
		warn(`[RoleService] Could not apply the monster body to {player.Name}: {problem}`)
	end
end

function RoleService.GetRole(player: Player): Role
	return RoleConfig.GetRole(player)
end

-- Changing the role respawns the player, so a body never keeps the state of the other role.
function RoleService.SetRole(player: Player, role: Role)
	if player.Parent ~= Players or RoleConfig.GetRole(player) == role then
		return
	end
	player:SetAttribute(RoleConfig.RoleAttribute, role)
	task.spawn(function()
		player:LoadCharacterAsync()
	end)
end

function RoleService.Start()
	if started then
		return
	end
	started = true

	local function onPlayerAdded(player: Player)
		player.CharacterAdded:Connect(function(character)
			if RoleConfig.GetRole(player) == "Monster" then
				applyMonsterBody(player, character)
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return RoleService
