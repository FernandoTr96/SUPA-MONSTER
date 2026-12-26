--!strict
-- Building blocks shared by MapVoteController and MatchHudController. No state of its own.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UiTheme = require(ReplicatedStorage.Shared.Config.UiTheme)

-- Label height for a text size, so letters such as "g" are not cut.
local LINE_HEIGHT_FACTOR = 1.25
-- A dimmer reaches this far past the safe area, to cover the top bar strip and notches too.
local DIMMER_OVERSCAN = 200

local MatchUi = {}

-- Height at the top of the screen that belongs to the HUD while the vote is open. The vote
-- screen stays below it, so the room code and the menu button remain visible.
MatchUi.VOTE_HUD_HEIGHT = 48

function MatchUi.LineHeight(textSize: number): number
	return math.ceil(textSize * LINE_HEIGHT_FACTOR)
end

-- m:ss, for example 7:05.
function MatchUi.FormatTime(seconds: number): string
	local whole = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- Hidden at first. Stays inside the area free of notches and Roblox's top bar.
function MatchUi.CreateScreenGui(name: string, displayOrder: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = displayOrder
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

-- Darkens the whole screen and stops clicks and touches from reaching the game behind it.
function MatchUi.AddDimmer(gui: ScreenGui)
	local dimmer = Instance.new("Frame")
	dimmer.Name = "Dimmer"
	dimmer.Active = true
	dimmer.Position = UDim2.fromOffset(-DIMMER_OVERSCAN, -DIMMER_OVERSCAN)
	dimmer.Size = UDim2.new(1, 2 * DIMMER_OVERSCAN, 1, 2 * DIMMER_OVERSCAN)
	dimmer.BackgroundColor3 = UiTheme.BackgroundColor
	dimmer.BackgroundTransparency = UiTheme.BackgroundTransparency
	dimmer.BorderSizePixel = 0
	dimmer.ZIndex = 0
	dimmer.Parent = gui
end

function MatchUi.AddCorner(parent: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, UiTheme.CornerRadius)
	corner.Parent = parent
end

-- One line of text, as wide as its parent. It shrinks to fit instead of being cut.
function MatchUi.CreateLabel(name: string, textSize: number, font: Enum.Font, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = UDim2.new(1, 0, 0, MatchUi.LineHeight(textSize))
	label.BackgroundTransparency = 1
	label.Font = font
	label.Text = ""
	label.TextColor3 = color
	label.TextScaled = true

	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MaxTextSize = textSize
	constraint.Parent = label
	return label
end

function MatchUi.CreateButton(name: string, text: string, color: Color3): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(1, 0, 0, UiTheme.ButtonHeight)
	button.AutoButtonColor = false
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Font = UiTheme.FontBold
	button.Text = text
	button.TextColor3 = UiTheme.TextColor
	button.TextSize = UiTheme.BodyTextSize
	MatchUi.AddCorner(button)

	button:GetPropertyChangedSignal("GuiState"):Connect(function()
		local state = button.GuiState
		if state == Enum.GuiState.NonInteractable then
			button.BackgroundColor3 = UiTheme.ButtonDisabledColor
		elseif state == Enum.GuiState.Hover or state == Enum.GuiState.Press then
			button.BackgroundColor3 = UiTheme.ButtonHoverColor
		else
			button.BackgroundColor3 = color
		end
	end)
	return button
end

function MatchUi.IsGamepadPreferred(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

-- Moves the gamepad selection to a button, once it has been laid out on screen. isStillWanted
-- is asked then, because the screen may have closed in between.
function MatchUi.SelectForGamepad(button: GuiObject, isStillWanted: () -> boolean)
	if not MatchUi.IsGamepadPreferred() then
		return
	end
	task.defer(function()
		if isStillWanted() then
			GuiService.SelectedObject = button
		end
	end)
end

-- Drops the gamepad selection if it is inside gui. A selection left on a hidden button would keep
-- the gamepad out of the game.
function MatchUi.ClearSelection(gui: ScreenGui)
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
end

return MatchUi
