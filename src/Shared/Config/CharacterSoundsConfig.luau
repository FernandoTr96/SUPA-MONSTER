--!strict
-- Tunable values for character sounds (client-only, cosmetic). Times are in seconds.

return table.freeze({
	-- Footsteps are silent during a ground dash, for every player's character. An air dash has
	-- no footsteps anyway.
	DashFootsteps = table.freeze({
		Enabled = true,
		-- Footsteps stay silent this long after the dash ends, so they do not cut back in on the
		-- exact frame the burst stops.
		TailTime = 0.1,
	}),

	-- The jump sound belongs to the dash and the slide: normal jumps are silent, and a dash,
	-- jump-dash or slide plays the character's own jump sound from Roblox's RbxCharacterSounds
	-- when it starts. For every player's character.
	JumpSound = table.freeze({
		SilenceJumps = true, -- false gives normal jumps their sound back
		PlayOnDash = true,
		PlayOnSlide = true, -- Same sound as the dash
		-- Used when the sound's length is not known yet (not loaded).
		FallbackLength = 0.6,
		-- Extra time before the copy of the sound is destroyed, after it ends.
		CleanupMargin = 0.5,
	}),
})
