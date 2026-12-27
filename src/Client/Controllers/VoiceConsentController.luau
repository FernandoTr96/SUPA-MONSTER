--!strict
-- Asks the player, once per visit, whether the game may distort and measure their voice, and sends
-- the answer to VoiceService. Only players with voice chat are asked. The answer goes along on
-- teleports between the lobby and matches; until there is one, nothing is done to their voice.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local VoiceChatService = game:GetService("VoiceChatService")

local UiTheme = require(ReplicatedStorage.Shared.Config.UiTheme)
local VoiceConfig = require(ReplicatedStorage.Shared.Config.VoiceConfig)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local CursorController = require(script.Parent.CursorController)
local MatchUi = require(script.Parent.MatchUi)

local GUI_NAME = "VoiceConsent"
local ANSWER_SETTING = "VoiceEffectAnswer"
local DISPLAY_ORDER = UiTheme.MenuDisplayOrder + 1 -- Above the other menus

local VoiceConsentController = {}

local started = false

local function askPlayer(onAnswer: (isAccepted: boolean) -> ())
	local Prompt = VoiceConfig.Prompt
	local gui = MatchUi.CreateScreenGui(GUI_NAME, DISPLAY_ORDER)

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(1, -2 * UiTheme.Gap, 0, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.Active = true
	panel.BackgroundColor3 = UiTheme.PanelColor
	panel.BackgroundTransparency = UiTheme.PanelTransparency
	panel.BorderSizePixel = 0
	MatchUi.AddCorner(panel)

	local widthLimit = Instance.new("UISizeConstraint")
	widthLimit.MaxSize = Vector2.new(Prompt.Width, math.huge)
	widthLimit.Parent = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, UiTheme.Padding)
	padding.PaddingRight = UDim.new(0, UiTheme.Padding)
	padding.PaddingTop = UDim.new(0, UiTheme.Padding)
	padding.PaddingBottom = UDim.new(0, UiTheme.Padding)
	padding.Parent = panel

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, UiTheme.Gap)
	list.Parent = panel

	local title = MatchUi.CreateLabel("Title", UiTheme.HeadingTextSize, UiTheme.FontBold, UiTheme.TextColor)
	title.Text = Prompt.Title

	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 0)
	text.AutomaticSize = Enum.AutomaticSize.Y
	text.BackgroundTransparency = 1
	text.Font = UiTheme.Font
	text.Text = Prompt.Text
	text.TextColor3 = UiTheme.TextColor
	text.TextSize = UiTheme.BodyTextSize
	text.TextWrapped = true

	-- Same color: neither answer is pushed.
	local accept = MatchUi.CreateButton("Accept", Prompt.AcceptText, UiTheme.ButtonColor)
	local decline = MatchUi.CreateButton("Decline", Prompt.DeclineText, UiTheme.ButtonColor)

	local rows: { GuiObject } = { title, text, accept, decline }
	for index, row in rows do
		row.LayoutOrder = index
		row.Parent = panel
	end
	panel.Parent = gui

	local isAnswered = false
	local function answer(isAccepted: boolean)
		if isAnswered then
			return
		end
		isAnswered = true
		MatchUi.ClearSelection(gui)
		CursorController.SetMenuOpen(GUI_NAME, false)
		gui:Destroy()
		onAnswer(isAccepted)
	end
	accept.Activated:Connect(function()
		answer(true)
	end)
	decline.Activated:Connect(function()
		answer(false)
	end)

	gui.Enabled = true
	CursorController.SetMenuOpen(GUI_NAME, true)
	MatchUi.SelectForGamepad(decline, function()
		return not isAnswered
	end)
end

local function setUp()
	local remote = Remotes.Get("SetVoiceEffect")

	local earlierAnswer: unknown = TeleportService:GetTeleportSetting(ANSWER_SETTING)
	if type(earlierAnswer) == "boolean" then
		remote:FireServer(earlierAnswer)
		return
	end

	local ok, result = pcall(function()
		return VoiceChatService:IsVoiceEnabledForUserIdAsync(Players.LocalPlayer.UserId)
	end)
	if not ok then
		warn(`[VoiceConsentController] Could not check voice chat, so the voice stays normal: {result}`)
		return
	end
	if not result then
		return
	end

	askPlayer(function(isAccepted)
		TeleportService:SetTeleportSetting(ANSWER_SETTING, isAccepted)
		remote:FireServer(isAccepted)
	end)
end

function VoiceConsentController.Start()
	if started or not VoiceConfig.Enabled then
		return
	end
	started = true
	task.spawn(setUp) -- Yields; never blocks the other controllers
end

return VoiceConsentController
