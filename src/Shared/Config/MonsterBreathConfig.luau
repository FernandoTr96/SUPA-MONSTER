--!strict
-- The monster's breathing (client-only, cosmetic). It gets louder and faster as the monster comes
-- closer to the listener, up to
-- MonsterProximityConfig.FullDistance, and goes silent next to it. Made from the wind sound that ships with Roblox, shaped into breaths.
-- Distances are in studs and times in seconds.

return table.freeze({
	SoundId = "rbxasset://sounds/action_falling.ogg",

	StartDistance = 90, -- Silent from here on
	Volume = 0.9, -- At its loudest
	-- Above 1, the breathing stays faint for longer and swells when the monster is close.
	DistanceCurve = 1.6,
	-- For the player who is the monster: their own breathing never gets fainter or slower than at
	-- this closeness (0 at StartDistance, 1 at its closest), so they hear it with no monkey around.
	-- 0 makes it silent far away, as it is for survivors.
	OwnMinCloseness = 0.5,
	SmoothTime = 0.25, -- How quickly it follows a change of distance

	FarBreathTime = 3.4, -- Length of one breath, in and out, when the monster is far
	NearBreathTime = 1.5, -- The same at its closest

	-- Parts of one breath, as fractions of its length. The rest is silence between them.
	InhalePart = 0.36,
	PausePart = 0.06,
	ExhalePart = 0.46,

	InhaleVolume = 0.6, -- Relative to breathing out
	InhalePitch = 0.95, -- Playback speed
	ExhalePitch = 0.6, -- Lower and heavier

	LowGain = 6, -- dB
	MidGain = 0,
	HighGain = -14,
})
