--!strict
-- What a throw looks and sounds like (client-only, cosmetic). The rules are in ThrowConfig.
-- Distances in studs, times in seconds, speeds in studs per second. The sounds ship with Roblox and
-- are changed in pitch and tone.

export type ImpactSound = {
	SoundId: string,
	Volume: number, -- In the hardest impact
	Pitch: number,
	MinStrength: number, -- Silent in softer impacts
	LowGain: number, -- dB
	HighGain: number,
}

return table.freeze({
	-- The body in the air.
	Flight = table.freeze({
		TurnsPerStud = 0.018, -- It tumbles forward: almost 3 turns per second at full speed
		SettleTime = 0.15, -- To come upright after the hit
		TrailMinSpeed = 60,
		TrailLifetime = 0.25,
		TrailHalfWidth = 0.8,
		TrailTransparency = 0.65,
		TrailColor = Color3.fromRGB(214, 206, 196),
	}),

	-- Strength of an impact, from 0 at MinSpeed to 1 at FullSpeed. Same range as the damage.
	Strength = table.freeze({ MinSpeed = 25, FullSpeed = 120 }),

	ImpactSounds = table.freeze({
		{ -- The body against the wall
			SoundId = "rbxasset://sounds/action_jump_land.mp3",
			Volume = 2,
			Pitch = 0.55,
			MinStrength = 0,
			LowGain = 8,
			HighGain = -12,
		},
		{ -- A short boom under it
			SoundId = "rbxasset://sounds/impact_explosion_03.mp3",
			Volume = 0.7,
			Pitch = 1.6,
			MinStrength = 0.35,
			LowGain = 4,
			HighGain = -20,
		},
		{ -- Wet, with the blood
			SoundId = "rbxasset://sounds/impact_water.mp3",
			Volume = 0.8,
			Pitch = 1.5,
			MinStrength = 0.4,
			LowGain = 2,
			HighGain = -6,
		},
	}) :: { ImpactSound },
	ImpactSoundRange = table.freeze({
		SoftVolume = 0.35, -- Part of the volume in the softest impact
		PitchVariation = 0.08,
		NearDistance = 20,
		FarDistance = 220,
	}),

	Dust = table.freeze({
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = Color3.fromRGB(150, 142, 130),
		Count = 30, -- In the hardest impact
		Size = 3.4,
		Lifetime = NumberRange.new(0.35, 0.7),
		Speed = NumberRange.new(10, 28),
		Transparency = 0.55,
	}),

	-- Stylized: a short burst and a few flat stains that go away.
	Blood = table.freeze({
		MinStrength = 0.4, -- Only hard impacts: from about 63 studs per second
		-- Violet, because Roblox's content ratings treat blood in an unnatural color as unrealistic.
		-- Red would be realistic, with a higher rating.
		Color = Color3.fromRGB(104, 36, 168),
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Count = 40, -- In the hardest impact
		Size = 0.45,
		Lifetime = NumberRange.new(0.35, 0.75),
		Speed = NumberRange.new(14, 38),
		Fall = 90, -- Downward acceleration
		Spread = 60, -- Degrees to each side, away from the surface

		MinStains = 3,
		MaxStains = 8, -- In the hardest impact
		StainSize = NumberRange.new(0.4, 1.7),
		StainThickness = 0.08,
		StainReach = 9, -- How far from the impact they can land
		StainSpread = 0.9, -- 0 puts them all in one place
		StainLifetime = 20,
		StainFadeTime = 2,
		MaxStainCount = 40, -- On each client. The oldest go first
	}),

	-- Amounts from 0 to 1. They add up, at most 1.
	Shake = table.freeze({
		Launch = 0.45, -- For the monster, with a full charge
		Impact = 0.8, -- For whoever is next to the hardest impact
		OwnImpact = 1, -- For the thrown player, whatever the strength
		Distance = 90, -- Nothing is felt from here on
		MaxOffset = 0.35, -- Studs
		MaxRoll = 4, -- Degrees
		Speed = 22, -- Higher shakes faster
		DecayRate = 2.6, -- Per second
	}),
})
