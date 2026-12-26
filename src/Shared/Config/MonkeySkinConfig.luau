--!strict
-- The survivors' monkey body: its colors and its shapes. SkinService builds it on the server.
-- Sizes and offsets are in studs, relative to the center of a part of a normal R15 body: X right,
-- Y up, -Z forward.

export type Tint = "Fur" | "Skin" | "EyeWhite" | "Pupil" | "Mouth"

export type Shape = {
	Name: string,
	Attach: string, -- Body part it moves with
	Size: Vector3, -- Every shape is an ellipsoid
	Offset: Vector3,
	Tint: Tint,
	-- Adds a second one on the left: X is flipped, and a "Right" body part becomes the "Left" one.
	Mirrored: boolean?,
	CastShadow: boolean?,
}

-- On the Player, written by SkinService. The first-person arms use the same color.
local FUR_COLOR_ATTRIBUTE = "FurColor"

-- Random fur colors: any hue, but never so dark, pale or bright that the face is hard to read or
-- the survivor looks like the monster.
local FUR_SATURATION = NumberRange.new(0.25, 0.7)
local FUR_VALUE = NumberRange.new(0.55, 0.9)
-- Bare skin (face, chest and hands) is a darker, grayer version of the fur.
local SKIN_SATURATION_FACTOR = 0.6
local SKIN_VALUE_FACTOR = 0.5

local SHAPES: { Shape } = {
	-- Torso. It ends at the hips: the legs are hidden.
	{ Name = "Chest", Attach = "UpperTorso", Size = Vector3.new(2.3, 1.9, 1.35), Offset = Vector3.new(0, 0.05, 0), Tint = "Fur", CastShadow = true },
	{ Name = "Belly", Attach = "UpperTorso", Size = Vector3.new(1.8, 1.9, 1.25), Offset = Vector3.new(0, -0.65, 0), Tint = "Fur", CastShadow = true },
	{ Name = "ChestPatch", Attach = "UpperTorso", Size = Vector3.new(1, 1.5, 0.5), Offset = Vector3.new(0, -0.25, -0.5), Tint = "Skin" },

	-- Head
	{ Name = "Skull", Attach = "Head", Size = Vector3.new(1.35, 1.4, 1.3), Offset = Vector3.new(0, 0.1, 0), Tint = "Fur", CastShadow = true },
	{ Name = "Face", Attach = "Head", Size = Vector3.new(1.05, 0.8, 0.4), Offset = Vector3.new(0, 0.18, -0.5), Tint = "Skin" },
	{ Name = "Muzzle", Attach = "Head", Size = Vector3.new(0.85, 0.6, 0.6), Offset = Vector3.new(0, -0.2, -0.52), Tint = "Skin" },
	{ Name = "Mouth", Attach = "Head", Size = Vector3.new(0.5, 0.07, 0.1), Offset = Vector3.new(0, -0.27, -0.8), Tint = "Mouth" },
	{ Name = "Nostril", Attach = "Head", Size = Vector3.new(0.07, 0.05, 0.05), Offset = Vector3.new(0.08, -0.03, -0.79), Tint = "Pupil", Mirrored = true },
	{ Name = "Eye", Attach = "Head", Size = Vector3.new(0.34, 0.36, 0.2), Offset = Vector3.new(0.24, 0.28, -0.62), Tint = "EyeWhite", Mirrored = true },
	{ Name = "Pupil", Attach = "Head", Size = Vector3.new(0.2, 0.22, 0.1), Offset = Vector3.new(0.23, 0.27, -0.69), Tint = "Pupil", Mirrored = true },
	-- Each brow is two pieces, so that expressions can tilt it (MonkeyFaceConfig).
	{ Name = "InnerBrow", Attach = "Head", Size = Vector3.new(0.2, 0.08, 0.14), Offset = Vector3.new(0.17, 0.5, -0.6), Tint = "Pupil", Mirrored = true },
	{ Name = "OuterBrow", Attach = "Head", Size = Vector3.new(0.2, 0.08, 0.14), Offset = Vector3.new(0.3, 0.5, -0.57), Tint = "Pupil", Mirrored = true },
	{ Name = "Ear", Attach = "Head", Size = Vector3.new(0.18, 0.45, 0.4), Offset = Vector3.new(0.7, 0.15, 0.05), Tint = "Fur", Mirrored = true },
	{ Name = "InnerEar", Attach = "Head", Size = Vector3.new(0.1, 0.3, 0.26), Offset = Vector3.new(0.76, 0.15, 0), Tint = "Skin", Mirrored = true },

	-- Arms. The forearm is much longer than the body's own, so the hands hang near the ground.
	{ Name = "Shoulder", Attach = "RightUpperArm", Size = Vector3.new(0.8, 0.85, 0.8), Offset = Vector3.new(-0.35, 0.3, 0), Tint = "Fur", Mirrored = true, CastShadow = true },
	{ Name = "UpperArm", Attach = "RightUpperArm", Size = Vector3.new(0.62, 1.5, 0.62), Offset = Vector3.new(-0.25, -0.05, 0), Tint = "Fur", Mirrored = true, CastShadow = true },
	{ Name = "Forearm", Attach = "RightLowerArm", Size = Vector3.new(0.55, 2.2, 0.55), Offset = Vector3.new(-0.25, -0.6, 0), Tint = "Fur", Mirrored = true, CastShadow = true },
	{ Name = "Palm", Attach = "RightLowerArm", Size = Vector3.new(0.55, 0.65, 0.35), Offset = Vector3.new(-0.25, -1.75, 0), Tint = "Skin", Mirrored = true, CastShadow = true },
	{ Name = "InnerFinger", Attach = "RightLowerArm", Size = Vector3.new(0.16, 0.55, 0.17), Offset = Vector3.new(-0.42, -2.1, 0), Tint = "Skin", Mirrored = true },
	{ Name = "MiddleFinger", Attach = "RightLowerArm", Size = Vector3.new(0.16, 0.6, 0.17), Offset = Vector3.new(-0.25, -2.15, 0), Tint = "Skin", Mirrored = true },
	{ Name = "OuterFinger", Attach = "RightLowerArm", Size = Vector3.new(0.16, 0.55, 0.17), Offset = Vector3.new(-0.08, -2.1, 0), Tint = "Skin", Mirrored = true },
	{ Name = "Thumb", Attach = "RightLowerArm", Size = Vector3.new(0.16, 0.42, 0.17), Offset = Vector3.new(-0.53, -1.8, -0.08), Tint = "Skin", Mirrored = true },
}

local MonkeySkinConfig = {
	FurColorAttribute = FUR_COLOR_ATTRIBUTE,
	ModelName = "MonkeySkin",
	-- CollectionService tag of every skin model, on players and bots.
	Tag = "MonkeySkin",
	Shapes = SHAPES,

	Materials = {
		Fur = Enum.Material.Fabric,
		Skin = Enum.Material.SmoothPlastic,
		EyeWhite = Enum.Material.SmoothPlastic,
		Pupil = Enum.Material.SmoothPlastic,
		Mouth = Enum.Material.SmoothPlastic,
	} :: { [Tint]: Enum.Material },

	EyeWhiteColor = Color3.fromRGB(236, 230, 214),
	PupilColor = Color3.fromRGB(18, 14, 14),
	MouthColor = Color3.fromRGB(120, 34, 36),
}

function MonkeySkinConfig.GetRandomFurColor(random: Random): Color3
	return Color3.fromHSV(
		random:NextNumber(),
		random:NextNumber(FUR_SATURATION.Min, FUR_SATURATION.Max),
		random:NextNumber(FUR_VALUE.Min, FUR_VALUE.Max)
	)
end

function MonkeySkinConfig.GetSkinColor(furColor: Color3): Color3
	local hue, saturation, value = furColor:ToHSV()
	return Color3.fromHSV(hue, saturation * SKIN_SATURATION_FACTOR, value * SKIN_VALUE_FACTOR)
end

-- nil until the server has chosen it.
function MonkeySkinConfig.GetFurColor(player: Player): Color3?
	local color: unknown = player:GetAttribute(FUR_COLOR_ATTRIBUTE)
	return if typeof(color) == "Color3" then color else nil
end

return table.freeze(MonkeySkinConfig)
