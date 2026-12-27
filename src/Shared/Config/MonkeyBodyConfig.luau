--!strict
-- The loose body that a dead monkey leaves behind. Sizes and offsets are in studs, in the frame of
-- the R15 body part that each piece replaces. Times in seconds, speeds in studs per second.
-- Right side only: the left one is mirrored.

export type Piece = {
	Limb: string, -- Body part whose shapes it carries
	Size: Vector3, -- What collides. A little smaller than the shapes, which are round
	Offset: Vector3,
}

export type Joint = {
	Parent: string,
	Child: string,
	Point: Vector3, -- In the frame of the child
	Along: number, -- Where the child points from the joint: 1 up, -1 down
	Angle: number, -- Degrees it can bend to any side
}

return table.freeze({
	Tag = "MonkeyBody", -- CollectionService tag of every body
	FolderName = "MonkeyBodies", -- In Workspace

	-- Bodies stay until the match ends. This only protects slow devices: past it, the oldest goes.
	MaxCount = 60,

	-- A body that has come to rest stops being simulated, so that it costs nothing.
	RestSpeed = 0.5,
	RestTime = 1,
	MaxLooseTime = 15,

	-- Losing this much speed at once is a hit, which everyone hears and sees.
	HitSpeed = 35,
	HitInterval = 0.2,
	HitShare = 0.8, -- Part of the lost speed that counts as the strength of the hit

	DeathSpin = 14, -- Radians per second, forward
	SpinMinSpeed = 20, -- Slower bodies just collapse

	Density = 0.7,
	Friction = 0.6,
	Elasticity = 0.4,
	JointFriction = 5,

	Pieces = {
		{ Limb = "UpperTorso", Size = Vector3.new(1.8, 2.3, 1.05), Offset = Vector3.new(0, -0.3, 0) },
		{ Limb = "Head", Size = Vector3.new(1.05, 1.1, 1.05), Offset = Vector3.new(0, 0.1, 0) },
		{ Limb = "RightUpperArm", Size = Vector3.new(0.5, 1, 0.5), Offset = Vector3.new(-0.25, 0, 0) },
		{ Limb = "RightLowerArm", Size = Vector3.new(0.45, 2.3, 0.4), Offset = Vector3.new(-0.25, -0.85, 0) },
	} :: { Piece },

	Joints = {
		{ Parent = "UpperTorso", Child = "Head", Point = Vector3.new(0, -0.6, 0), Along = 1, Angle = 45 },
		{ Parent = "UpperTorso", Child = "RightUpperArm", Point = Vector3.new(-0.25, 0.4, 0), Along = -1, Angle = 110 },
		{ Parent = "RightUpperArm", Child = "RightLowerArm", Point = Vector3.new(-0.25, 0.26, 0), Along = -1, Angle = 75 },
	} :: { Joint },
})
