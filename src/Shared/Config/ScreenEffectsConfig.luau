--!strict
-- Tunable values for full-screen effects (client-only, visual). They never affect gameplay.
-- Times are in seconds. Each effect plays an envelope: it rises over AttackTime, stays at full
-- strength for HoldTime, then fades over ReleaseTime. AttackTime + HoldTime + ReleaseTime should
-- stay below MovementConfig.Dash.Cooldown, so one dash's effect ends before the next can start.

return table.freeze({
	-- Speed lines when a dash or jump-dash starts: thin streaks around the edges of the screen
	-- that shoot outward, as if the world rushes past.
	DashSpeedLines = table.freeze({
		Enabled = true,
		Count = 28,
		Color = Color3.fromRGB(226, 214, 190), -- Bone white, like the HUD
		-- Transparency of a streak at full strength (0 opaque, 1 invisible). Keep it subtle so
		-- the lines never hide what is ahead.
		Transparency = 0.45,
		ThicknessMin = 1, -- Pixels
		ThicknessMax = 3,
		-- Distances are fractions of half the screen diagonal (0 center, 1 corner).
		InnerRadius = 0.5, -- Where a streak's inner end starts; the center of the view stays clear
		Travel = 0.35, -- How far a streak moves outward over the effect
		LengthMin = 0.15,
		LengthMax = 0.35,
		AngleJitter = 0.6, -- Random spread around evenly spaced angles, as a fraction of the gap
		AttackTime = 0.04,
		HoldTime = 0.08,
		ReleaseTime = 0.28,
		DisplayOrder = -1, -- Below the HUD
	}),

	-- Extra field of view on a dash, added on top of the speed-based field of view
	-- (MovementConfig.Camera). Applied by SpeedFovController, the only writer of FieldOfView.
	DashFovKick = table.freeze({
		Enabled = true,
		Degrees = 8,
		AttackTime = 0.05,
		HoldTime = 0.06,
		ReleaseTime = 0.3,
	}),
})
