--!strict
-- The monster's footsteps (client-only, cosmetic): a deep hit with a low rumble under it, made
-- from two sounds that ship with Roblox, slowed down and with the high tones cut.

return table.freeze({
	StrideLength = 17, -- Studs between two steps: about 2 per second walking and 3 sprinting
	MinSpeed = 4, -- Slower than this makes no steps
	FullVolumeSpeed = 44, -- At this speed or faster, steps are at full volume
	WalkVolume = 0.7, -- Fraction of the volume at low speed
	OwnVolume = 0.6, -- Fraction of the volume of your own steps when you are the monster
	PitchVariation = 0.07, -- Each step is up to this much higher or lower

	MinAirTime = 0.25, -- Seconds in the air before landing counts as a heavy step
	LandingVolume = 1.4, -- Relative to a full step

	FullVolumeDistance = 25, -- Studs. Farther away the steps get quieter
	MaxDistance = 260, -- Studs. Silent from here on

	Layers = table.freeze({
		table.freeze({ -- The hit of the foot
			SoundId = "rbxasset://sounds/action_jump_land.mp3",
			PlaybackSpeed = 0.38,
			Volume = 3,
			LowGain = 8, -- dB
			MidGain = -4,
			HighGain = -30,
		}),
		table.freeze({ -- The ground shaking under it
			SoundId = "rbxasset://sounds/impact_explosion_03.mp3",
			PlaybackSpeed = 0.5,
			Volume = 1.1,
			LowGain = 8,
			MidGain = -14,
			HighGain = -50,
		}),
	}),
})
