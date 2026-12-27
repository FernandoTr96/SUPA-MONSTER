--!strict
-- Hides a character's R15 body and welds the shapes of a skin to it. The hidden body still does the
-- moving, colliding and animating. SkinService dresses the survivors, RoleService the monster.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkinShape = require(ReplicatedStorage.Shared.Config.SkinShape)

type Shape = SkinShape.Shape

export type Skin = {
	ModelName: string,
	Shapes: { Shape },
	Colors: { [string]: Color3 }, -- By Shape.Tint
	Materials: { [string]: Enum.Material }, -- By Shape.Tint
}

local APPEARANCE_TIMEOUT = 10
local ROOT_PART_NAME = "HumanoidRootPart"
local HEAD_NAME = "Head"

local SkinBuilder = {}

local function hideBody(character: Model)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Name ~= ROOT_PART_NAME then
			descendant.Transparency = 1
		elseif descendant:IsA("Decal") then
			descendant.Transparency = 1 -- The face
		end
	end
end

local function addShape(skin: Skin, shape: Shape, name: string, bodyPart: BasePart, offset: CFrame, scale: Vector3, parent: Model)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = shape.Size * scale
	part.Color = skin.Colors[shape.Tint]
	part.Material = skin.Materials[shape.Tint]
	part.CastShadow = shape.CastShadow == true
	-- Only for show: the shapes never touch anything or change how the character moves.
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = bodyPart.CFrame * offset

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part

	local weld = Instance.new("Weld")
	weld.Part0 = bodyPart
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part

	part.Parent = parent
end

-- Yields until the player's avatar has loaded: one that arrives later would show over the skin.
-- False if the character was replaced meanwhile.
function SkinBuilder.WaitForAppearance(player: Player, character: Model): boolean
	local deadline = os.clock() + APPEARANCE_TIMEOUT
	while player.Character == character and not player:HasAppearanceLoaded() and os.clock() < deadline do
		task.wait()
	end
	return player.Character == character
end

-- Replaces an earlier skin with the same name. bodyScale and headScale: size of the body compared
-- with a normal one, 1 if left out.
function SkinBuilder.Dress(character: Model, skin: Skin, bodyScale: Vector3?, headScale: number?)
	local previous = character:FindFirstChild(skin.ModelName)
	if previous then
		previous:Destroy()
	end
	hideBody(character)

	local model = Instance.new("Model")
	model.Name = skin.ModelName

	-- side: 1 as written, -1 mirrored to the left
	local function attach(shape: Shape, name: string, bodyPartName: string, side: number)
		local bodyPart = character:FindFirstChild(bodyPartName)
		if not bodyPart or not bodyPart:IsA("BasePart") then
			warn(`[SkinBuilder] {character.Name} has no {bodyPartName} for {name}`)
			return
		end
		local scale = if bodyPartName == HEAD_NAME
			then Vector3.one * (headScale or 1)
			else bodyScale or Vector3.one
		local rotation = shape.Rotation or Vector3.zero
		local offset = CFrame.new(shape.Offset * scale * Vector3.new(side, 1, 1))
			* CFrame.Angles(math.rad(rotation.X), math.rad(rotation.Y * side), math.rad(rotation.Z * side))
		addShape(skin, shape, name, bodyPart, offset, scale, model)
	end
	for _, shape in skin.Shapes do
		if shape.Mirrored then
			local leftPart = string.gsub(shape.Attach, "^Right", "Left")
			attach(shape, "Right" .. shape.Name, shape.Attach, 1)
			attach(shape, "Left" .. shape.Name, leftPart, -1)
		else
			attach(shape, shape.Name, shape.Attach, 1)
		end
	end
	model.Parent = character
end

return SkinBuilder
