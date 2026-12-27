--!strict
-- The monster's own footsteps (client-only, cosmetic). Only the player who is the monster hears
-- them, and they are meant to stay subtle. Made from a landing sound that ships with Roblox, slowed
-- down and muffled into a heavy thud. Distances are in studs and speeds in studs per second.

return table.freeze({
	Enabled = true,
	SoundId = "rbxasset://sounds/action_jump_land.mp3",

	-- Volume of a step and distance between two steps, at walk speed and at sprint speed. Speeds in
	-- between are blended.
	WalkVolume = 0.3,
	SprintVolume = 0.45,
	WalkStepLength = 13,
	SprintStepLength = 16,

	MinSpeed = 4, -- No footsteps below this speed
	MaxStepsPerSecond = 3.5, -- However fast it moves
	-- How much of the first step is already done when it starts to move or lands: 0 to 1.
	FirstStepProgress = 0.6,

	Pitch = 0.45, -- Playback speed. Lower is heavier
	-- Random change of each step, as a fraction, so they do not all sound the same.
	PitchVariation = 0.08,
	VolumeVariation = 0.15,

	LowGain = 6, -- dB
	MidGain = -8,
	HighGain = -35,
})
