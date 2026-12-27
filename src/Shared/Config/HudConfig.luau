--!strict
-- Tunable values for the on-screen HUD (client-only, visual). Sizes and offsets are in pixels.

return table.freeze({
	-- Who the monster is, shown when it is chosen.
	MonsterReveal = table.freeze({
		Duration = 6, -- Seconds
		TopScale = 0.22, -- Height of the screen above it, from 0 to 1
		MaxWidth = 560,
	}),

	-- The grab key, shown to the monster's player while a survivor is within reach.
	GrabPrompt = table.freeze({
		Label = "Grab",
		HeightScale = 0.68, -- Middle of the prompt, from the top (0) to the bottom (1) of the screen
		KeySize = 40,
		LabelStrokeTransparency = 0.5, -- Dark outline, to read it over a bright map
	}),

	DashIndicator = table.freeze({
		Enabled = true,
		Label = "DASH",
		-- Bottom center of the screen, this far above the bottom edge.
		BottomOffset = 64,
		Width = 140,
		BarHeight = 5,
		LabelHeight = 14,
		LabelGap = 3, -- Between the label and the bar
		Font = Enum.Font.GothamBold,
		BackgroundColor = Color3.fromRGB(12, 10, 10),
		BackgroundTransparency = 0.35,
		ReadyColor = Color3.fromRGB(226, 214, 190), -- Bone white: a dash is available
		ChargingColor = Color3.fromRGB(130, 32, 26), -- Dried-blood red while the cooldown runs
		-- In the air after the jump-dash: no dash until landing, even when the cooldown is over.
		SpentColor = Color3.fromRGB(70, 66, 62),
		ReadyLabelTransparency = 0.1,
		ChargingLabelTransparency = 0.55,
		-- Brief brightening of the bar when the dash becomes ready again. Rate is per second.
		ReadyFlashRate = 6,
	}),
})
