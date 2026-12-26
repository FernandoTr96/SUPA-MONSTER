--!strict
-- Tells the player who the monster is, in large text for a few seconds, each time the server
-- chooses one. MatchHudController keeps the name on screen afterwards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HudConfig = require(ReplicatedStorage.Shared.Config.HudConfig)
local UiTheme = require(ReplicatedStorage.Shared.Config.UiTheme)
local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local MatchUi = require(script.Parent.MatchUi)

local GUI_NAME = "MonsterReveal"

local Config = HudConfig.MonsterReveal

local MonsterRevealController = {}

local started = false

local function setUp()
	local state = MatchState.GetFolder()
	local gui = MatchUi.CreateScreenGui(GUI_NAME, UiTheme.HudDisplayOrder)

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.fromScale(0.5, Config.TopScale)
	panel.Size = UDim2.new(1, -2 * UiTheme.Gap, 0, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundTransparency = UiTheme.BackgroundTransparency
	panel.BorderSizePixel = 0
	panel.Parent = gui
	MatchUi.AddCorner(panel)

	local widthLimit = Instance.new("UISizeConstraint")
	widthLimit.MaxSize = Vector2.new(Config.MaxWidth, math.huge)
	widthLimit.Parent = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, UiTheme.Padding)
	padding.PaddingRight = UDim.new(0, UiTheme.Padding)
	padding.PaddingTop = UDim.new(0, UiTheme.Gap)
	padding.PaddingBottom = UDim.new(0, UiTheme.Gap)
	padding.Parent = panel

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel

	local title = MatchUi.CreateLabel("Title", UiTheme.TitleTextSize, UiTheme.FontBold, UiTheme.TextColor)
	title.LayoutOrder = 1
	title.Parent = panel
	local detail = MatchUi.CreateLabel("Detail", UiTheme.BodyTextSize, UiTheme.Font, UiTheme.TextColor)
	detail.LayoutOrder = 2
	detail.Parent = panel

	local hideTimer: thread? = nil
	local function hide()
		if hideTimer then
			task.cancel(hideTimer)
			hideTimer = nil
		end
		gui.Enabled = false
	end

	local function show()
		hide()
		local name = MatchState.GetMonsterName()
		if name == "" or MatchState.GetPhase() ~= "Playing" then
			return
		end
		local isLocal = MatchState.IsLocalPlayerMonster()
		title.Text = if isLocal then "YOU ARE THE MONSTER" else `{name} is the monster`
		detail.Text = if isLocal then "Hunt the survivors" else "Do not let it reach you"
		panel.BackgroundColor3 = if isLocal then UiTheme.AccentColor else UiTheme.BackgroundColor
		gui.Enabled = true
		hideTimer = task.delay(Config.Duration, function()
			hideTimer = nil
			gui.Enabled = false
		end)
	end

	state:GetAttributeChangedSignal("MonsterPick"):Connect(show)
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		if MatchState.GetPhase() ~= "Playing" then
			hide()
		end
	end)
	show() -- The player may join in the middle of a match
end

function MonsterRevealController.Start()
	if started then
		return
	end
	started = true
	task.spawn(setUp) -- Waits for the server's state; never blocks the other controllers
end

return MonsterRevealController
