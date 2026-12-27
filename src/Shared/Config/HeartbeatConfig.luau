--!strict
-- The player's own heartbeat (client-only, cosmetic): a survivor's when a monster is close, and the
-- monster's when a monkey is close. It mixes with the
-- monster's breathing (MonsterBreathConfig). Made from a landing sound that ships with Roblox,
-- slowed down and muffled. MonsterProximityConfig sets where it is loudest and where it stops. Distances are in studs and times in seconds.

return table.freeze({
	SoundId = "rbxasset://sounds/action_jump_land.mp3",

	StartDistance = 45, -- No heartbeat from here on. The breathing starts farther away
	Volume = 0.9, -- At its loudest
	EdgeVolume = 0.25, -- Fraction of the volume at StartDistance

	-- The rhythm never changes: only the volume follows the distance.
	BeatInterval = 1, -- From one beat to the next: 60 per minute
	SecondHitDelay = 0.27, -- A beat is two hits, "lub-dub"
	SecondHitVolume = 0.65, -- Relative to the first

	-- Each hit fades out within HitLength. Shorter than SecondHitDelay, so nothing overlaps.
	HitLength = 0.24,
	FadeTime = 0.16, -- The last part of HitLength

	FirstHitPitch = 0.36, -- Playback speed
	SecondHitPitch = 0.44,
	LowGain = 6, -- dB
	MidGain = -12,
	HighGain = -50,
})
