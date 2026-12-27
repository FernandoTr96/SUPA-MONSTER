--!strict
-- What a skin is made of: ellipsoids that move with the parts of a normal R15 body. Used by
-- MonkeySkinConfig and MonsterSkinConfig, and built on the server by SkinBuilder.
-- Sizes and offsets are in studs, relative to the center of the body part: X right, Y up, -Z forward.

export type Shape = {
	Name: string,
	Attach: string, -- Body part it moves with
	Size: Vector3,
	Offset: Vector3,
	Rotation: Vector3?, -- Degrees around X, Y and Z
	Tint: string, -- Key of the skin's colors and materials
	-- Adds a second one on the left: X is flipped, and a "Right" body part becomes the "Left" one.
	Mirrored: boolean?,
	CastShadow: boolean?,
}

return table.freeze({})
