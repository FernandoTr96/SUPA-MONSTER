--!strict
-- Tunable values for the footsteps during a slide (client-only, cosmetic). Times are in seconds.
-- The sound a slide plays when it starts is set in CharacterSoundsConfig.JumpSound.

return table.freeze({
	-- Footsteps stay silent this long after the slide ends, so they do not cut back in on the
	-- exact frame it stops.
	FootstepsTailTime = 0.2,
})
