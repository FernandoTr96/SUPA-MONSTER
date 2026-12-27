--!strict
-- The monster's body: a pale, starved thing with very long arms, bloody up to the elbows, that
-- ends in a torn waist. RoleService builds it on the server. Units as in SkinShape, for a body of
-- normal size: RoleConfig.MonsterBody makes it larger.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkinShape = require(ReplicatedStorage.Shared.Config.SkinShape)

local SHAPES: { SkinShape.Shape } = {
	-- Torso. It ends at the waist: the legs are hidden.
	{ Name = "RibCage", Attach = "UpperTorso", Size = Vector3.new(1.75, 1.55, 1.05), Offset = Vector3.new(0, 0.15, 0), Tint = "Hide", CastShadow = true },
	{ Name = "Hump", Attach = "UpperTorso", Size = Vector3.new(1.75, 0.7, 0.9), Offset = Vector3.new(0, 0.55, 0.2), Tint = "Hide", CastShadow = true },
	{ Name = "Waist", Attach = "UpperTorso", Size = Vector3.new(0.95, 1.4, 0.65), Offset = Vector3.new(0, -0.5, 0.05), Tint = "Hide", CastShadow = true },
	{ Name = "Neck", Attach = "UpperTorso", Size = Vector3.new(0.65, 0.95, 0.65), Offset = Vector3.new(0, 0.85, -0.15), Rotation = Vector3.new(-25, 0, 0), Tint = "Hide", CastShadow = true },
	{ Name = "Collarbone", Attach = "UpperTorso", Size = Vector3.new(0.85, 0.12, 0.16), Offset = Vector3.new(0.45, 0.55, -0.36), Rotation = Vector3.new(0, -18, 10), Tint = "Hide", Mirrored = true },
	{ Name = "UpperRib", Attach = "UpperTorso", Size = Vector3.new(0.8, 0.1, 0.16), Offset = Vector3.new(0.38, 0.22, -0.43), Rotation = Vector3.new(0, -24, -14), Tint = "Hide", Mirrored = true },
	{ Name = "MiddleRib", Attach = "UpperTorso", Size = Vector3.new(0.75, 0.1, 0.16), Offset = Vector3.new(0.36, 0.01, -0.44), Rotation = Vector3.new(0, -24, -18), Tint = "Hide", Mirrored = true },
	{ Name = "LowerRib", Attach = "UpperTorso", Size = Vector3.new(0.65, 0.1, 0.16), Offset = Vector3.new(0.33, -0.2, -0.4), Rotation = Vector3.new(0, -26, -22), Tint = "Hide", Mirrored = true },
	{ Name = "UpperSpine", Attach = "UpperTorso", Size = Vector3.new(0.2, 0.32, 0.45), Offset = Vector3.new(0, 0.65, 0.55), Rotation = Vector3.new(35, 0, 0), Tint = "Bone" },
	{ Name = "MiddleSpine", Attach = "UpperTorso", Size = Vector3.new(0.2, 0.3, 0.42), Offset = Vector3.new(0, 0.3, 0.5), Rotation = Vector3.new(20, 0, 0), Tint = "Bone" },
	{ Name = "LowerSpine", Attach = "UpperTorso", Size = Vector3.new(0.18, 0.28, 0.36), Offset = Vector3.new(0, -0.1, 0.42), Tint = "Bone" },
	{ Name = "ChestStain", Attach = "UpperTorso", Size = Vector3.new(0.6, 0.75, 0.3), Offset = Vector3.new(0.18, 0.28, -0.4), Rotation = Vector3.new(0, 0, 25), Tint = "Blood" },
	{ Name = "BellyStain", Attach = "UpperTorso", Size = Vector3.new(0.4, 0.7, 0.2), Offset = Vector3.new(-0.14, -0.55, -0.22), Tint = "Blood" },
	{ Name = "TornWaist", Attach = "UpperTorso", Size = Vector3.new(0.95, 0.6, 0.66), Offset = Vector3.new(0, -0.9, 0.05), Tint = "DriedBlood", CastShadow = true },
	{ Name = "SideShred", Attach = "UpperTorso", Size = Vector3.new(0.26, 0.6, 0.2), Offset = Vector3.new(0.32, -1.1, -0.03), Rotation = Vector3.new(0, 0, 8), Tint = "DriedBlood", Mirrored = true },
	{ Name = "FrontShred", Attach = "UpperTorso", Size = Vector3.new(0.28, 0.75, 0.2), Offset = Vector3.new(0.1, -1.2, -0.12), Rotation = Vector3.new(0, 0, -6), Tint = "DriedBlood" },
	{ Name = "BackShred", Attach = "UpperTorso", Size = Vector3.new(0.3, 0.6, 0.2), Offset = Vector3.new(-0.14, -1.15, 0.22), Tint = "DriedBlood" },

	-- Head: round and bald, with empty sockets.
	{ Name = "Skull", Attach = "Head", Size = Vector3.new(1.32, 1.44, 1.24), Offset = Vector3.new(0, 0.12, -0.18), Tint = "Hide", CastShadow = true },
	{ Name = "SocketRim", Attach = "Head", Size = Vector3.new(0.37, 0.45, 0.12), Offset = Vector3.new(0.25, 0.38, -0.678), Rotation = Vector3.new(19, -23, 18), Tint = "Grime", Mirrored = true },
	{ Name = "Socket", Attach = "Head", Size = Vector3.new(0.3, 0.38, 0.12), Offset = Vector3.new(0.25, 0.38, -0.698), Rotation = Vector3.new(19, -23, 18), Tint = "Dark", Mirrored = true },
	{ Name = "Nostril", Attach = "Head", Size = Vector3.new(0.05, 0.11, 0.05), Offset = Vector3.new(0.05, 0.15, -0.793), Rotation = Vector3.new(2, -4, -15), Tint = "Dark", Mirrored = true },

	-- A huge grin that curves up to the cheeks. The teeth follow the curve of the skull.
	{ Name = "CenterGum", Attach = "Head", Size = Vector3.new(0.27, 0.51, 0.12), Offset = Vector3.new(0, -0.22, -0.712), Rotation = Vector3.new(-25, 0, 0), Tint = "Grime" },
	{ Name = "InnerGum", Attach = "Head", Size = Vector3.new(0.27, 0.498, 0.12), Offset = Vector3.new(0.13, -0.2, -0.707), Rotation = Vector3.new(-23, -12, 17), Tint = "Grime", Mirrored = true },
	{ Name = "MiddleGum", Attach = "Head", Size = Vector3.new(0.27, 0.461, 0.12), Offset = Vector3.new(0.26, -0.139, -0.689), Rotation = Vector3.new(-19, -24, 32), Tint = "Grime", Mirrored = true },
	{ Name = "OuterGum", Attach = "Head", Size = Vector3.new(0.27, 0.402, 0.12), Offset = Vector3.new(0.37, -0.056, -0.656), Rotation = Vector3.new(-12, -34, 42), Tint = "Grime", Mirrored = true },
	{ Name = "CornerGum", Attach = "Head", Size = Vector3.new(0.17, 0.331, 0.12), Offset = Vector3.new(0.45, 0.023, -0.611), Rotation = Vector3.new(-7, -42, 47), Tint = "Grime", Mirrored = true },
	{ Name = "CenterMouth", Attach = "Head", Size = Vector3.new(0.22, 0.42, 0.12), Offset = Vector3.new(0, -0.22, -0.727), Rotation = Vector3.new(-25, 0, 0), Tint = "Dark" },
	{ Name = "InnerMouth", Attach = "Head", Size = Vector3.new(0.22, 0.408, 0.12), Offset = Vector3.new(0.13, -0.2, -0.722), Rotation = Vector3.new(-23, -12, 17), Tint = "Dark", Mirrored = true },
	{ Name = "MiddleMouth", Attach = "Head", Size = Vector3.new(0.22, 0.371, 0.12), Offset = Vector3.new(0.26, -0.139, -0.704), Rotation = Vector3.new(-19, -24, 32), Tint = "Dark", Mirrored = true },
	{ Name = "OuterMouth", Attach = "Head", Size = Vector3.new(0.22, 0.312, 0.12), Offset = Vector3.new(0.37, -0.056, -0.671), Rotation = Vector3.new(-12, -34, 42), Tint = "Dark", Mirrored = true },
	{ Name = "CornerMouth", Attach = "Head", Size = Vector3.new(0.12, 0.241, 0.12), Offset = Vector3.new(0.45, 0.023, -0.626), Rotation = Vector3.new(-7, -42, 47), Tint = "Dark", Mirrored = true },
	{ Name = "UpperTooth1", Attach = "Head", Size = Vector3.new(0.128, 0.212, 0.07), Offset = Vector3.new(0.035, -0.127, -0.811), Rotation = Vector3.new(-17, -3, 6), Tint = "Tooth", Mirrored = true },
	{ Name = "LowerTooth1", Attach = "Head", Size = Vector3.new(0.128, 0.212, 0.07), Offset = Vector3.new(0.055, -0.308, -0.726), Rotation = Vector3.new(-32, -6, 6), Tint = "Tooth", Mirrored = true },
	{ Name = "UpperTooth2", Attach = "Head", Size = Vector3.new(0.121, 0.206, 0.07), Offset = Vector3.new(0.108, -0.114, -0.807), Rotation = Vector3.new(-17, -9, 18), Tint = "Tooth", Mirrored = true },
	{ Name = "LowerTooth2", Attach = "Head", Size = Vector3.new(0.121, 0.206, 0.07), Offset = Vector3.new(0.162, -0.282, -0.721), Rotation = Vector3.new(-30, -16, 18), Tint = "Tooth", Mirrored = true },
	{ Name = "UpperTooth3", Attach = "Head", Size = Vector3.new(0.114, 0.194, 0.07), Offset = Vector3.new(0.181, -0.089, -0.798), Rotation = Vector3.new(-15, -16, 28), Tint = "Tooth", Mirrored = true },
	{ Name = "LowerTooth3", Attach = "Head", Size = Vector3.new(0.114, 0.194, 0.07), Offset = Vector3.new(0.259, -0.235, -0.711), Rotation = Vector3.new(-26, -25, 28), Tint = "Tooth", Mirrored = true },
	{ Name = "UpperTooth4", Attach = "Head", Size = Vector3.new(0.107, 0.175, 0.07), Offset = Vector3.new(0.256, -0.051, -0.782), Rotation = Vector3.new(-12, -22, 36), Tint = "Tooth", Mirrored = true },
	{ Name = "LowerTooth4", Attach = "Head", Size = Vector3.new(0.107, 0.175, 0.07), Offset = Vector3.new(0.344, -0.173, -0.695), Rotation = Vector3.new(-21, -33, 36), Tint = "Tooth", Mirrored = true },
	{ Name = "UpperTooth5", Attach = "Head", Size = Vector3.new(0.1, 0.152, 0.07), Offset = Vector3.new(0.327, -0.007, -0.757), Rotation = Vector3.new(-9, -29, 42), Tint = "Tooth", Mirrored = true },
	{ Name = "LowerTooth5", Attach = "Head", Size = Vector3.new(0.1, 0.152, 0.07), Offset = Vector3.new(0.413, -0.105, -0.673), Rotation = Vector3.new(-16, -39, 42), Tint = "Tooth", Mirrored = true },
	{ Name = "UpperTooth6", Attach = "Head", Size = Vector3.new(0.093, 0.124, 0.07), Offset = Vector3.new(0.392, 0.039, -0.724), Rotation = Vector3.new(-6, -35, 46), Tint = "Tooth", Mirrored = true },
	{ Name = "LowerTooth6", Attach = "Head", Size = Vector3.new(0.093, 0.124, 0.07), Offset = Vector3.new(0.468, -0.035, -0.646), Rotation = Vector3.new(-11, -45, 46), Tint = "Tooth", Mirrored = true },

	-- Filth on the chin
	{ Name = "ChinGrime", Attach = "Head", Size = Vector3.new(0.45, 0.12, 0.1), Offset = Vector3.new(0.05, -0.47, -0.512), Rotation = Vector3.new(-51, -7, 4), Tint = "Grime" },

	-- Arms: thin, with the claws almost on the ground.
	{ Name = "Shoulder", Attach = "RightUpperArm", Size = Vector3.new(0.7, 0.66, 0.68), Offset = Vector3.new(-0.42, 0.3, 0), Tint = "Hide", Mirrored = true, CastShadow = true },
	{ Name = "UpperArm", Attach = "RightUpperArm", Size = Vector3.new(0.38, 1.4, 0.42), Offset = Vector3.new(-0.25, -0.2, 0), Tint = "Hide", Mirrored = true, CastShadow = true },
	{ Name = "ShoulderStain", Attach = "RightUpperArm", Size = Vector3.new(0.26, 0.4, 0.26), Offset = Vector3.new(-0.32, 0.25, -0.2), Tint = "Blood" },
	{ Name = "Elbow", Attach = "RightLowerArm", Size = Vector3.new(0.36, 0.46, 0.44), Offset = Vector3.new(-0.25, 0.2, 0.03), Tint = "Hide", Mirrored = true, CastShadow = true },
	{ Name = "Forearm", Attach = "RightLowerArm", Size = Vector3.new(0.33, 2.1, 0.37), Offset = Vector3.new(-0.25, -0.6, 0), Tint = "Hide", Mirrored = true, CastShadow = true },
	{ Name = "BloodyForearm", Attach = "RightLowerArm", Size = Vector3.new(0.36, 1.6, 0.4), Offset = Vector3.new(-0.25, -0.9, 0), Tint = "Blood", Mirrored = true, CastShadow = true },
	{ Name = "FrontDrip", Attach = "RightLowerArm", Size = Vector3.new(0.2, 0.9, 0.2), Offset = Vector3.new(-0.28, -0.22, -0.11), Tint = "Blood", Mirrored = true },
	{ Name = "BackDrip", Attach = "RightLowerArm", Size = Vector3.new(0.2, 0.7, 0.2), Offset = Vector3.new(-0.2, -0.3, 0.12), Tint = "Blood", Mirrored = true },
	{ Name = "Palm", Attach = "RightLowerArm", Size = Vector3.new(0.42, 0.62, 0.26), Offset = Vector3.new(-0.25, -1.72, 0), Tint = "Blood", Mirrored = true, CastShadow = true },
	{ Name = "InnerFinger", Attach = "RightLowerArm", Size = Vector3.new(0.14, 0.7, 0.15), Offset = Vector3.new(-0.42, -2.08, -0.05), Rotation = Vector3.new(8, 0, -16), Tint = "Blood", Mirrored = true, CastShadow = true },
	{ Name = "MiddleFinger", Attach = "RightLowerArm", Size = Vector3.new(0.14, 0.78, 0.15), Offset = Vector3.new(-0.25, -2.13, -0.05), Rotation = Vector3.new(8, 0, 0), Tint = "Blood", Mirrored = true, CastShadow = true },
	{ Name = "OuterFinger", Attach = "RightLowerArm", Size = Vector3.new(0.14, 0.7, 0.15), Offset = Vector3.new(-0.08, -2.08, -0.05), Rotation = Vector3.new(8, 0, 16), Tint = "Blood", Mirrored = true, CastShadow = true },
	{ Name = "Thumb", Attach = "RightLowerArm", Size = Vector3.new(0.14, 0.6, 0.15), Offset = Vector3.new(-0.52, -1.78, -0.1), Rotation = Vector3.new(10, 0, -40), Tint = "Blood", Mirrored = true, CastShadow = true },
	{ Name = "InnerClaw", Attach = "RightLowerArm", Size = Vector3.new(0.09, 0.32, 0.1), Offset = Vector3.new(-0.51, -2.4, -0.1), Rotation = Vector3.new(8, 0, -16), Tint = "Dark", Mirrored = true },
	{ Name = "MiddleClaw", Attach = "RightLowerArm", Size = Vector3.new(0.09, 0.32, 0.1), Offset = Vector3.new(-0.25, -2.5, -0.1), Rotation = Vector3.new(8, 0, 0), Tint = "Dark", Mirrored = true },
	{ Name = "OuterClaw", Attach = "RightLowerArm", Size = Vector3.new(0.09, 0.32, 0.1), Offset = Vector3.new(0.01, -2.4, -0.1), Rotation = Vector3.new(8, 0, 16), Tint = "Dark", Mirrored = true },
	{ Name = "ThumbClaw", Attach = "RightLowerArm", Size = Vector3.new(0.09, 0.28, 0.1), Offset = Vector3.new(-0.7, -1.99, -0.14), Rotation = Vector3.new(10, 0, -40), Tint = "Dark", Mirrored = true },
}

return table.freeze({
	ModelName = "MonsterSkin",
	Shapes = SHAPES,

	-- The first-person arms use Hide and Blood too.
	Colors = {
		Hide = Color3.fromRGB(128, 140, 152),
		Blood = Color3.fromRGB(104, 26, 28),
		DriedBlood = Color3.fromRGB(62, 18, 20),
		Bone = Color3.fromRGB(205, 192, 160),
		Dark = Color3.fromRGB(14, 11, 13),
		Tooth = Color3.fromRGB(232, 226, 208),
		Grime = Color3.fromRGB(66, 62, 62),
	} :: { [string]: Color3 },

	Materials = {
		Hide = Enum.Material.Slate,
		Blood = Enum.Material.SmoothPlastic,
		DriedBlood = Enum.Material.Slate,
		Bone = Enum.Material.SmoothPlastic,
		Dark = Enum.Material.SmoothPlastic,
		Tooth = Enum.Material.SmoothPlastic,
		Grime = Enum.Material.Slate,
	} :: { [string]: Enum.Material },
})
