--!strict
-- Builds the lobby menu's instances and fits them to the screen. Holds no menu logic:
-- LobbyMenuController decides what is enabled and what the texts say.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local UiTheme = require(ReplicatedStorage.Shared.Config.UiTheme)

local GUI_NAME = "LobbyMenu"
local BACKDROP_GUI_NAME = "LobbyMenuBackdrop"

-- Sizes in pixels, before the panel is scaled.
local PANEL_WIDTH = 440
local COMPACT_PANEL_WIDTH = 600 -- Short screens: the private room controls share one row
local SCREEN_MARGIN = 12
local TITLE_HEIGHT = 40
local ACCENT_LINE_HEIGHT = 2
local TAGLINE_HEIGHT = 20
local HEADING_HEIGHT = 20
local STATUS_HEIGHT = 36 -- Two lines of body text
local JOIN_BUTTON_WIDTH = 96
local STROKE_THICKNESS = 1
local SELECTION_STROKE_THICKNESS = 3
local KEYBOARD_GAP = 12 -- Between the code field and the on-screen keyboard

-- The panel grows on screens taller than this, up to MAX_SCALE.
local REFERENCE_SCREEN_HEIGHT = 1080
local MAX_SCALE = 2
-- How much hovering brightens the red button.
local ACCENT_HOVER_LERP = 0.12

export type MenuButton = {
	Instance: TextButton,
	SetEnabled: (isEnabled: boolean) -> (),
}

export type LobbyMenuView = {
	PublicButton: MenuButton,
	CreateButton: MenuButton,
	JoinButton: MenuButton,
	CodeBox: TextBox,
	SetVisible: (isVisible: boolean) -> (),
	SetLoading: (isLoading: boolean) -> (),
	SetStatus: (text: string, color: Color3) -> (),
	-- True for any object of this menu.
	Owns: (object: Instance?) -> boolean,
}

local LobbyMenuView = {}

local function addCorner(parent: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, UiTheme.CornerRadius)
	corner.Parent = parent
end

local function addStroke(parent: GuiObject, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = parent
end

local function addList(parent: GuiObject, direction: Enum.FillDirection): UIListLayout
	local list = Instance.new("UIListLayout")
	list.FillDirection = direction
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, UiTheme.Gap)
	list.Parent = parent
	return list
end

-- Outline shown around the object the gamepad has selected.
local function setSelectionOutline(object: GuiObject)
	local outline = Instance.new("Frame")
	outline.Size = UDim2.fromScale(1, 1)
	outline.BackgroundTransparency = 1
	addCorner(outline)
	addStroke(outline, UiTheme.TextColor, SELECTION_STROKE_THICKNESS)
	object.SelectionImageObject = outline
end

local function createLabel(name: string, text: string, height: number, textSize: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = UDim2.new(1, 0, 0, height)
	label.BackgroundTransparency = 1
	label.Font = UiTheme.Font
	label.Text = text
	label.TextSize = textSize
	label.TextColor3 = color
	return label
end

local function createRow(name: string, height: number): Frame
	local row = Instance.new("Frame")
	row.Name = name
	row.Size = UDim2.new(1, 0, 0, height)
	row.BackgroundTransparency = 1
	return row
end

local function createButton(name: string, text: string, color: Color3, hoverColor: Color3): MenuButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(1, 0, 0, UiTheme.ButtonHeight)
	button.AutoButtonColor = false
	button.BorderSizePixel = 0
	button.Font = UiTheme.FontBold
	button.Text = text
	button.TextSize = UiTheme.BodyTextSize
	addCorner(button)
	setSelectionOutline(button)

	local enabled = true
	local function refresh()
		local state = button.GuiState
		local isHot = state == Enum.GuiState.Hover or state == Enum.GuiState.Press
		button.BackgroundColor3 = if not enabled
			then UiTheme.ButtonDisabledColor
			elseif isHot then hoverColor
			else color
		button.TextColor3 = if enabled then UiTheme.TextColor else UiTheme.MutedTextColor
	end
	button:GetPropertyChangedSignal("GuiState"):Connect(refresh)
	refresh()

	return {
		Instance = button,
		SetEnabled = function(isEnabled: boolean)
			enabled = isEnabled
			-- Not Active: no Activated event. It stays selectable, so a gamepad keeps its place.
			button.Active = isEnabled
			refresh()
		end,
	}
end

local function createCodeBox(): TextBox
	local box = Instance.new("TextBox")
	box.Name = "CodeBox"
	box.Size = UDim2.new(1, -(JOIN_BUTTON_WIDTH + UiTheme.Gap), 1, 0)
	box.BackgroundColor3 = UiTheme.BackgroundColor
	box.BorderSizePixel = 0
	box.ClearTextOnFocus = false
	box.Font = UiTheme.FontBold
	box.PlaceholderText = "ROOM CODE"
	box.PlaceholderColor3 = UiTheme.MutedTextColor
	box.Text = ""
	box.TextColor3 = UiTheme.TextColor
	box.TextSize = UiTheme.HeadingTextSize
	addCorner(box)
	addStroke(box, UiTheme.ButtonHoverColor, STROKE_THICKNESS)
	setSelectionOutline(box)
	return box
end

function LobbyMenuView.new(playerGui: Instance): LobbyMenuView
	-- The backdrop covers the whole screen, notches included, and stops taps from reaching the
	-- game. The panel lives in its own ScreenGui, which stays inside the safe area.
	local backdropGui = Instance.new("ScreenGui")
	backdropGui.Name = BACKDROP_GUI_NAME
	backdropGui.ResetOnSpawn = false
	backdropGui.ScreenInsets = Enum.ScreenInsets.None
	backdropGui.DisplayOrder = UiTheme.MenuDisplayOrder - 1
	backdropGui.Enabled = false

	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = UiTheme.BackgroundColor
	backdrop.BackgroundTransparency = UiTheme.BackgroundTransparency
	backdrop.BorderSizePixel = 0
	backdrop.Active = true
	backdrop.Parent = backdropGui

	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = UiTheme.MenuDisplayOrder
	gui.Enabled = false

	local safeArea = Instance.new("Frame")
	safeArea.Name = "SafeArea"
	safeArea.Size = UDim2.fromScale(1, 1)
	safeArea.BackgroundTransparency = 1
	safeArea.Parent = gui

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.BackgroundColor3 = UiTheme.PanelColor
	panel.BackgroundTransparency = UiTheme.PanelTransparency
	panel.BorderSizePixel = 0
	addCorner(panel)
	addStroke(panel, UiTheme.ButtonColor, STROKE_THICKNESS)
	panel.Parent = safeArea

	local panelScale = Instance.new("UIScale")
	panelScale.Parent = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, UiTheme.Padding)
	padding.PaddingBottom = UDim.new(0, UiTheme.Padding)
	padding.PaddingLeft = UDim.new(0, UiTheme.Padding)
	padding.PaddingRight = UDim.new(0, UiTheme.Padding)
	padding.Parent = panel
	addList(panel, Enum.FillDirection.Vertical)

	-- Rows of the panel, top to bottom.
	local title = createLabel("Title", GameConfig.Name, TITLE_HEIGHT, UiTheme.TitleTextSize, UiTheme.TextColor)
	title.Font = UiTheme.FontBold
	title.TextScaled = true -- Shrinks on narrow phones
	local titleLimit = Instance.new("UITextSizeConstraint")
	titleLimit.MaxTextSize = UiTheme.TitleTextSize
	titleLimit.Parent = title

	local accentLine = Instance.new("Frame")
	accentLine.Name = "AccentLine"
	accentLine.Size = UDim2.new(1, 0, 0, ACCENT_LINE_HEIGHT)
	accentLine.BackgroundColor3 = UiTheme.AccentColor
	accentLine.BorderSizePixel = 0

	local tagline =
		createLabel("Tagline", "One of you is not human.", TAGLINE_HEIGHT, UiTheme.BodyTextSize, UiTheme.MutedTextColor)

	local publicButton = createButton(
		"PublicButton",
		"PLAY PUBLIC MATCH",
		UiTheme.AccentColor,
		UiTheme.AccentColor:Lerp(Color3.new(1, 1, 1), ACCENT_HOVER_LERP)
	)

	local heading =
		createLabel("PrivateHeading", "Play with friends", HEADING_HEIGHT, UiTheme.BodyTextSize, UiTheme.MutedTextColor)

	local privateRow = createRow("PrivateRow", 0)
	local privateList = addList(privateRow, Enum.FillDirection.Vertical)
	local createRoomButton =
		createButton("CreateButton", "CREATE PRIVATE ROOM", UiTheme.ButtonColor, UiTheme.ButtonHoverColor)
	createRoomButton.Instance.LayoutOrder = 1
	createRoomButton.Instance.Parent = privateRow

	local codeRow = createRow("CodeRow", UiTheme.ButtonHeight)
	codeRow.LayoutOrder = 2
	codeRow.Parent = privateRow
	local codeBox = createCodeBox()
	codeBox.Parent = codeRow
	local joinButton = createButton("JoinButton", "JOIN", UiTheme.ButtonColor, UiTheme.ButtonHoverColor)
	joinButton.Instance.AnchorPoint = Vector2.new(1, 0)
	joinButton.Instance.Position = UDim2.fromScale(1, 0)
	joinButton.Instance.Size = UDim2.new(0, JOIN_BUTTON_WIDTH, 1, 0)
	joinButton.Instance.Parent = codeRow

	local status = createLabel("Status", "", STATUS_HEIGHT, UiTheme.BodyTextSize, UiTheme.MutedTextColor)
	status.TextWrapped = true

	local rows: { GuiObject } =
		{ title, accentLine, tagline, publicButton.Instance, heading, privateRow, status }
	for index, row in rows do
		row.LayoutOrder = index
		row.Parent = panel
	end

	local isLoading = false

	-- Shows the rows for this mode and returns the panel height they need, before scaling.
	local function arrange(isCompact: boolean): number
		tagline.Visible = not isCompact and not isLoading
		heading.Visible = not isCompact and not isLoading
		publicButton.Instance.Visible = not isLoading
		privateRow.Visible = not isLoading

		local buttonWidth = if isCompact then UDim.new(0.5, -UiTheme.Gap / 2) else UDim.new(1, 0)
		local buttonHeight = UDim.new(0, UiTheme.ButtonHeight)
		privateList.FillDirection = if isCompact then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		createRoomButton.Instance.Size = UDim2.new(buttonWidth, buttonHeight)
		codeRow.Size = UDim2.new(buttonWidth, buttonHeight)
		local privateHeight = if isCompact then UiTheme.ButtonHeight else UiTheme.ButtonHeight * 2 + UiTheme.Gap
		privateRow.Size = UDim2.new(1, 0, 0, privateHeight)

		local height = UiTheme.Padding * 2 - UiTheme.Gap
		for _, row in rows do
			if row.Visible then
				height += row.Size.Y.Offset + UiTheme.Gap
			end
		end
		return height
	end

	local function layout()
		local available = safeArea.AbsoluteSize - Vector2.one * SCREEN_MARGIN * 2
		if available.X <= 0 or available.Y <= 0 then
			return -- Not laid out yet
		end

		local width = PANEL_WIDTH
		local height = arrange(false)
		if height > available.Y and available.X > PANEL_WIDTH then
			width = COMPACT_PANEL_WIDTH
			height = arrange(true)
		end

		-- A narrow screen makes the panel narrower; only a short one shrinks the controls.
		local growth = math.clamp(safeArea.AbsoluteSize.Y / REFERENCE_SCREEN_HEIGHT, 1, MAX_SCALE)
		local scale = math.min(growth, available.Y / height)
		panelScale.Scale = scale
		panel.Size = UDim2.fromOffset(math.min(width, available.X / scale), height)
	end

	-- Lifts the panel when the on-screen keyboard would cover the code field.
	local function avoidKeyboard()
		local lift = 0
		if UserInputService.OnScreenKeyboardVisible and codeBox:IsFocused() then
			-- AbsolutePosition starts below the top bar; the keyboard position counts from the top.
			local topInset = GuiService:GetGuiInset().Y
			local currentLift = -panel.Position.Y.Offset
			local fieldBottom = codeBox.AbsolutePosition.Y + codeBox.AbsoluteSize.Y + topInset + currentLift
			lift = math.max(fieldBottom + KEYBOARD_GAP - UserInputService.OnScreenKeyboardPosition.Y, 0)
		end
		panel.Position = UDim2.new(0.5, 0, 0.5, -lift)
	end

	safeArea:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	for _, property in { "OnScreenKeyboardVisible", "OnScreenKeyboardPosition" } do
		UserInputService:GetPropertyChangedSignal(property):Connect(avoidKeyboard)
	end
	codeBox.Focused:Connect(avoidKeyboard)
	codeBox.FocusLost:Connect(avoidKeyboard)

	backdropGui.Parent = playerGui
	gui.Parent = playerGui
	layout()

	return {
		PublicButton = publicButton,
		CreateButton = createRoomButton,
		JoinButton = joinButton,
		CodeBox = codeBox,
		SetVisible = function(isVisible: boolean)
			backdropGui.Enabled = isVisible
			gui.Enabled = isVisible
			if isVisible then
				layout()
			end
		end,
		SetLoading = function(loading: boolean)
			isLoading = loading
			layout()
		end,
		SetStatus = function(text: string, color: Color3)
			status.Text = text
			status.TextColor3 = color
		end,
		Owns = function(object: Instance?): boolean
			return object ~= nil and object:IsDescendantOf(gui)
		end,
	}
end

return LobbyMenuView
