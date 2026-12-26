--!strict
-- Decides who is a survivor and who is the monster, and gives the monster its body. The simulation
-- reads the role to choose the movement values (RoleConfig).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)

type Role = RoleConfig.Role

local HUMANOID_TIMEOUT = 10

local RoleService = {}

local started = false

-- Turns a description into the monster's: larger, dark and without clothes or accessories. Also
-- used for the monster bot.
function RoleService.MakeMonsterDescription(description: HumanoidDescription)
	local body = RoleConfig.MonsterBody
	description.HeightScale *= body.Scale
	description.WidthScale *= body.Scale
	description.DepthScale *= body.Scale
	description.HeadScale *= body.Scale
	description.HeadColor = body.Color
	description.TorsoColor = body.Color
	description.LeftArmColor = body.Color
	description.RightArmColor = body.Color
	description.LeftLegColor = body.Color
	description.RightLegColor = body.Color
	description.Shirt = 0
	description.Pants = 0
	description.GraphicTShirt = 0
	description:SetAccessories({}, true)
end

-- Yields. The character already moves like the monster if this fails.
local function applyMonsterBody(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", HUMANOID_TIMEOUT)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	local ok, problem = pcall(function()
		local description = humanoid:GetAppliedDescription()
		RoleService.MakeMonsterDescription(description)
		humanoid:ApplyDescriptionAsync(description)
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
