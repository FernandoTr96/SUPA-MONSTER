--!strict
-- Gives every survivor the monkey body, in a random color kept while the player is in this server.
-- The R15 body stays underneath, invisible: it still does the moving, colliding and animating. The
-- monster's body belongs to RoleService.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonkeySkinConfig = require(ReplicatedStorage.Shared.Config.MonkeySkinConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local SkinBuilder = require(script.Parent.Parent.Utility.SkinBuilder)

local HUMANOID_TIMEOUT = 10

local SkinService = {}

local started = false
local random = Random.new()

function SkinService.GetRandomFurColor(): Color3
	return MonkeySkinConfig.GetRandomFurColor(random)
end

-- A plain R15 body without clothes or accessories. The shapes are placed for its proportions, and
-- every survivor gets the same size whatever their avatar is.
function SkinService.MakeDescription(): HumanoidDescription
	local description = Instance.new("HumanoidDescription")
	description.BodyTypeScale = 0
	description.ProportionScale = 0
	return description
end

-- After MakeDescription is applied. Also used for the survivor bots.
function SkinService.Dress(character: Model, furColor: Color3)
	SkinBuilder.Dress(character, {
		ModelName = MonkeySkinConfig.ModelName,
		Shapes = MonkeySkinConfig.Shapes,
		Materials = MonkeySkinConfig.Materials,
		Colors = {
			Fur = furColor,
			Skin = MonkeySkinConfig.GetSkinColor(furColor),
			EyeWhite = MonkeySkinConfig.EyeWhiteColor,
			Pupil = MonkeySkinConfig.PupilColor,
			Mouth = MonkeySkinConfig.MouthColor,
		},
	})
	local skin = character:FindFirstChild(MonkeySkinConfig.ModelName)
	if skin then
		CollectionService:AddTag(skin, MonkeySkinConfig.Tag) -- For the facial expressions
	end
end

-- Yields. The player keeps their own avatar if this fails.
local function applySkin(player: Player, character: Model, furColor: Color3)
	local humanoid = character:WaitForChild("Humanoid", HUMANOID_TIMEOUT)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	if not SkinBuilder.WaitForAppearance(player, character) then
		return
	end

	local ok, problem = pcall(function()
		humanoid:ApplyDescriptionAsync(SkinService.MakeDescription())
		SkinService.Dress(character, furColor)
	end)
	-- Failing because the character is gone is normal.
	if not ok and character.Parent then
		warn(`[SkinService] Could not apply the skin to {player.Name}: {problem}`)
	end
end

function SkinService.Start()
	if started then
		return
	end
	started = true

	local function onPlayerAdded(player: Player)
		local furColor = SkinService.GetRandomFurColor()
		player:SetAttribute(MonkeySkinConfig.FurColorAttribute, furColor)

		local function onCharacterAdded(character: Model)
			-- A role change always comes with a new character.
			if RoleConfig.GetRole(player) == "Survivor" then
				applySkin(player, character, furColor)
			end
		end
		player.CharacterAdded:Connect(onCharacterAdded)
		if player.Character then
			task.spawn(onCharacterAdded, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return SkinService
