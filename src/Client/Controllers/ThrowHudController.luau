--!strict
-- For the monster's player: the throw key while they hold a survivor, and a crosshair while the throw
-- charges. The crosshair closes as the charge fills. Client-only and visual: ThrowService decides
-- the throw.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HudConfig = require(ReplicatedStorage.Shared.Config.HudConfig)
local ThrowConfig = require(ReplicatedStorage.Shared.Config.ThrowConfig)
local UiTheme = require(ReplicatedStorage.Shared.Config.UiTheme)
local MatchUi = require(script.Parent.MatchUi)
local ThrowController = require(script.Parent.ThrowController)
local KeyText = require(script.Parent.Parent.Utility.KeyText)

local PROMPT_NAME = "ThrowPrompt"
local CROSSHAIR_NAME = "ThrowCrosshair"
local CENTER = Vector2.new(0.5, 0.5)
local BAR_DIRECTIONS = { Vector2.new(1, 0), Vector2.new(-1, 0), Vector2.new(0, 1), Vector2.new(0, -1) }

type Prompt = {
	Gui: ScreenGui,
	Key: TextLabel,
	Label: TextLabel,
}

type Bar = {
	Frame: Frame,
	Direction: Vector2,
}

type Crosshair = {
	Gui: ScreenGui,
	Dot: Frame,
	Bars: { Bar },
}

local ThrowHudController = {}

local started = false

local function buildPrompt(): Prompt
	local config = HudConfig.ThrowPrompt
	local gui = MatchUi.CreateScreenGui(PROMPT_NAME, UiTheme.HudDisplayOrder)

	local container = Instance.new("Frame")
	container.Name = "Container"
	container.AnchorPoint = CENTER
	container.Position = UDim2.fromScale(0.5, config.HeightScale)
	container.AutomaticSize = Enum.AutomaticSize.XY
	container.BackgroundTransparency = 1
	container.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, UiTheme.Gap)
	layout.Parent = container

	-- A square, wider for long names.
	local key = Instance.new("TextLabel")
	key.Name = "Key"
	key.LayoutOrder = 1
	key.Size = UDim2.fromOffset(0, config.KeySize)
	key.AutomaticSize = Enum.AutomaticSize.X
	key.BackgroundColor3 = UiTheme.BackgroundColor
	key.BackgroundTransparency = UiTheme.BackgroundTransparency
	key.BorderSizePixel = 0
	key.Font = UiTheme.FontBold
	key.TextColor3 = UiTheme.TextColor
	key.TextSize = UiTheme.HeadingTextSize
	key.Text = ""
	key.Parent = container
	MatchUi.AddCorner(key)

	local minimum = Instance.new("UISizeConstraint")
	minimum.MinSize = Vector2.new(config.KeySize, config.KeySize)
	minimum.Parent = key

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, UiTheme.Gap)
	padding.PaddingRight = UDim.new(0, UiTheme.Gap)
	padding.Parent = key

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.LayoutOrder = 2
	label.Size = UDim2.fromOffset(0, config.KeySize)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.BackgroundTransparency = 1
	label.Font = UiTheme.FontBold
	label.TextColor3 = UiTheme.TextColor
	label.TextStrokeTransparency = config.LabelStrokeTransparency
	label.TextSize = UiTheme.HeadingTextSize
	label.Text = ""
	label.Parent = container

	return { Gui = gui, Key = key, Label = label }
end

local function addMark(name: string, size: Vector2, parent: Instance): Frame
	local mark = Instance.new("Frame")
	mark.Name = name
	mark.AnchorPoint = CENTER
	mark.Position = UDim2.fromScale(0.5, 0.5)
	mark.Size = UDim2.fromOffset(size.X, size.Y)
	mark.BorderSizePixel = 0
	mark.Parent = parent

	-- Dark outline, to see it over a bright map.
	local outline = Instance.new("UIStroke")
	outline.Color = UiTheme.BackgroundColor
	outline.Transparency = HudConfig.ThrowCrosshair.OutlineTransparency
	outline.Parent = mark
	return mark
end

local function buildCrosshair(): Crosshair
	local config = HudConfig.ThrowCrosshair
	local gui = MatchUi.CreateScreenGui(CROSSHAIR_NAME, UiTheme.HudDisplayOrder)
	-- The whole screen: its middle is where the camera looks.
	gui.ScreenInsets = Enum.ScreenInsets.None

	local bars: { Bar } = {}
	for _, direction in BAR_DIRECTIONS do
		local size = if direction.X ~= 0
			then Vector2.new(config.BarLength, config.Thickness)
			else Vector2.new(config.Thickness, config.BarLength)
		table.insert(bars, { Frame = addMark("Bar", size, gui), Direction = direction })
	end
	return { Gui = gui, Dot = addMark("Dot", Vector2.one * config.DotSize, gui), Bars = bars }
end

local function updatePrompt(prompt: Prompt)
	local text = if ThrowController.IsHolding() then KeyText.Get(ThrowConfig.Keys) else nil
	if text then
		local config = HudConfig.ThrowPrompt
		prompt.Key.Text = text
		prompt.Label.Text = if ThrowController.IsCharging() then config.ChargingLabel else config.Label
	end
	prompt.Gui.Enabled = text ~= nil
end

local function updateCrosshair(crosshair: Crosshair)
	local isCharging = ThrowController.IsCharging()
	crosshair.Gui.Enabled = isCharging
	if not isCharging then
		return
	end
	local config = HudConfig.ThrowCrosshair
	local charge = ThrowController.GetCharge()
	local color = if charge >= 1 then config.FullColor else config.Color
	local distance = config.EmptyGap + (config.FullGap - config.EmptyGap) * charge + config.BarLength / 2
	crosshair.Dot.BackgroundColor3 = color
	for _, bar in crosshair.Bars do
		local offset = bar.Direction * distance
		bar.Frame.BackgroundColor3 = color
		bar.Frame.Position = UDim2.new(0.5, offset.X, 0.5, offset.Y)
	end
end

function ThrowHudController.Start()
	if started then
		return
	end
	started = true
	local prompt = buildPrompt()
	local crosshair = buildCrosshair()
	RunService.RenderStepped:Connect(function()
		updatePrompt(prompt)
		updateCrosshair(crosshair)
	end)
end

return ThrowHudController
