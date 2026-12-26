--!strict
-- Tunable values for the walkable lobby. Distances in studs, times in seconds.

export type SpotKind = "Public" | "Private"

return table.freeze({
	-- Far from the scene saved in the place and from the match maps (MapService), so none of them
	-- can be seen from the lobby.
	Position = Vector3.new(-5000, 0, 0),

	Spots = table.freeze({
		PromptDistance = 12, -- How close a player has to be to see the prompt
		-- Added by the server to that distance when it checks a request. It covers latency and a
		-- dash that was still moving the player.
		CheckTolerance = 20,
		KeyboardKey = Enum.KeyCode.E,
		GamepadKey = Enum.KeyCode.ButtonX, -- A, B, Y and L3 are movement
	}),

	-- The room used while there is no ServerStorage.Lobby. See LobbyService.
	Placeholder = table.freeze({
		Width = 120,
		Height = 40,
		SpotSpacing = 40, -- Between the two spots
		FloorColor = Color3.fromRGB(52, 48, 46),
		WallColor = Color3.fromRGB(38, 34, 33),
		LightColor = Color3.fromRGB(255, 214, 170),
		LightBrightness = 1.2,
	}),

	ErrorTime = 6, -- How long an error stays on screen while the private room panel is closed
})
