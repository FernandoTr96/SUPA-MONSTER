--!strict
-- Look shared by the menus and the match HUD, so they read as one interface. Sizes in pixels.

return table.freeze({
	Font = Enum.Font.Gotham,
	FontBold = Enum.Font.GothamBold,

	TitleTextSize = 36,
	HeadingTextSize = 22,
	BodyTextSize = 16,

	BackgroundColor = Color3.fromRGB(12, 10, 10),
	BackgroundTransparency = 0.25,
	PanelColor = Color3.fromRGB(26, 22, 21),
	PanelTransparency = 0.05,

	TextColor = Color3.fromRGB(226, 214, 190), -- Bone white
	MutedTextColor = Color3.fromRGB(150, 140, 126),
	ErrorTextColor = Color3.fromRGB(214, 84, 70),

	ButtonColor = Color3.fromRGB(58, 48, 44),
	ButtonHoverColor = Color3.fromRGB(78, 64, 58),
	ButtonDisabledColor = Color3.fromRGB(38, 34, 33),
	AccentColor = Color3.fromRGB(130, 32, 26), -- Dried-blood red: main action, selected map

	CornerRadius = 6,
	Padding = 16,
	Gap = 10,
	ButtonHeight = 48, -- Large enough for touch

	-- DisplayOrder of each ScreenGui. Higher is drawn on top.
	HudDisplayOrder = 10,
	MenuDisplayOrder = 20,
})
