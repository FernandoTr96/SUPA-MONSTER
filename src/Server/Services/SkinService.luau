--!strict
-- Gives every survivor the monkey body, in a random color kept while the player is in this server.
-- The R15 body stays underneath, invisible: it still does the moving, colliding and animating. The
-- monster's body belongs to RoleService.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonkeySkinConfig = require(ReplicatedStorage.Shared.Config.MonkeySkinConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)

type Shape = MonkeySkinConfig.Shape

local HUMANOID_TIMEOUT = 10
local APPEARANCE_TIMEOUT = 10
local ROOT_PART_NAME = "HumanoidRootPart"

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

local function hideBody(character: Model)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Name ~= ROOT_PART_NAME then
			descendant.Transparency = 1
		elseif descendant:IsA("Decal") then
			descendant.Transparency = 1 -- The face
		end
	end
end

local function addShape(shape: Shape, name: string, bodyPart: BasePart, offset: Vector3, color: Color3, parent: Model)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = shape.Size
	part.Color = color
	part.Material = MonkeySkinConfig.Materials[shape.Tint]
	part.CastShadow = shape.CastShadow == true
	-- Only for show: the shapes never touch anything or change how the character moves.
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = bodyPart.CFrame * CFrame.new(offset)

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part

	local weld = Instance.new("Weld")
	weld.Part0 = bodyPart
	weld.Part1 = part
	weld.C0 = CFrame.new(offset)
	weld.Parent = part

	part.Parent = parent
end

-- After MakeDescription is applied. Also used for the survivor bots.
function SkinService.Dress(character: Model, furColor: Color3)
	local previous = character:FindFirstChild(MonkeySkinConfig.ModelName)
	if previous then
		previous:Destroy()
	end
	hideBody(character)

	local colors = {
		Fur = furColor,
		Skin = MonkeySkinConfig.GetSkinColor(furColor),
		EyeWhite = MonkeySkinConfig.EyeWhiteColor,
		Pupil = MonkeySkinConfig.PupilColor,
		Mouth = MonkeySkinConfig.MouthColor,
	}
	local skin = Instance.new("Model")
	skin.Name = MonkeySkinConfig.ModelName

	local function attach(shape: Shape, name: string, bodyPartName: string, offset: Vector3)
		local bodyPart = character:FindFirstChild(bodyPartName)
		if bodyPart and bodyPart:IsA("BasePart") then
			addShape(shape, name, bodyPart, offset, colors[shape.Tint], skin)
		else
			warn(`[SkinService] {character.Name} has no {bodyPartName} for {name}`)
		end
	end
	for _, shape in MonkeySkinConfig.Shapes do
		if shape.Mirrored then
			local leftPart = string.gsub(shape.Attach, "^Right", "Left")
			attach(shape, "Right" .. shape.Name, shape.Attach, shape.Offset)
			attach(shape, "Left" .. shape.Name, leftPart, shape.Offset * Vector3.new(-1, 1, 1))
		else
			attach(shape, shape.Name, shape.Attach, shape.Offset)
		end
	end
	CollectionService:AddTag(skin, MonkeySkinConfig.Tag) -- For the facial expressions
	skin.Parent = character
end

-- Yields. The player keeps their own avatar if this fails.
local function applySkin(player: Player, character: Model, furColor: Color3)
	local humanoid = character:WaitForChild("Humanoid", HUMANOID_TIMEOUT)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	-- An avatar that arrives later would show over the skin.
	local deadline = os.clock() + APPEARANCE_TIMEOUT
	while player.Character == character and not player:HasAppearanceLoaded() and os.clock() < deadline do
		task.wait()
	end
	if player.Character ~= character then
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
