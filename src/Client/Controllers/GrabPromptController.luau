--!strict
-- Shows the monster's player the grab key while a survivor is within reach, and hides it while they
-- hold one. Client-only and visual: it uses the server's own rules (GrabTargeting) on what this
-- client sees, but GrabService alone decides whether a press grabs.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local GrabConfig = require(ReplicatedStorage.Shared.Config.GrabConfig)
local HudConfig = require(ReplicatedStorage.Shared.Config.HudConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local UiTheme = require(ReplicatedStorage.Shared.Config.UiTheme)
local GrabTargeting = require(ReplicatedStorage.Shared.Match.GrabTargeting)
local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local Carry = require(ReplicatedStorage.Shared.Simulation.Carry)
local MatchUi = require(script.Parent.MatchUi)

local GUI_NAME = "GrabPrompt"
local ROOT_NAME = "HumanoidRootPart"
-- Gamepad buttons are named ButtonX, ButtonSquare and so on; keyboard keys never start like this.
local GAMEPAD_KEY_PREFIX = "Button"

local Config = HudConfig.GrabPrompt

local GrabPromptController = {}

local localPlayer = Players.LocalPlayer
local started = false
-- Until when a released character cannot be grabbed again, as in GrabService.
local safeUntil: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Name of the grab key on the device in use, or nil on touch, which has no way to grab yet.
local function getKeyText(): string?
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Touch then
		return nil
	end
	local wantsGamepad = preferred == Enum.PreferredInput.Gamepad
	for _, key in GrabConfig.Keys do
		local isGamepadKey = string.find(key.Name, GAMEPAD_KEY_PREFIX, 1, true) == 1
		if isGamepadKey == wantsGamepad then
			-- What is printed on this player's keyboard or gamepad.
			local text = UserInputService:GetStringForKeyCode(key)
			if text == "" then
				text = key.Name
			end
			return (string.gsub(text, `^{GAMEPAD_KEY_PREFIX}`, ""))
		end
	end
	return nil
end

local function isHolding(character: Model): boolean
	for _, victim in CollectionService:GetTagged(RoleConfig.HeldTag) do
		local root = victim:FindFirstChild(ROOT_NAME)
		if root and root:IsA("BasePart") and Carry.GetCarrier(root) == character then
			return true
		end
	end
	return false
end

local function isAvailable(victim: Model): boolean
	return not CollectionService:HasTag(victim, RoleConfig.HeldTag) and os.clock() >= (safeUntil[victim] or 0)
end

local function canGrab(): boolean
	if RoleConfig.GetRole(localPlayer) ~= "Monster" or MatchState.GetPhase() ~= "Playing" then
		return false
	end
	local carrier = GrabTargeting.GetLivingBody(localPlayer.Character)
	return carrier ~= nil
		and not isHolding(carrier.Model)
		and GrabTargeting.FindVictim(carrier, isAvailable) ~= nil
end

local function buildGui(): (ScreenGui, TextLabel)
	local gui = MatchUi.CreateScreenGui(GUI_NAME, UiTheme.HudDisplayOrder)

	local container = Instance.new("Frame")
	container.Name = "Container"
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Position = UDim2.fromScale(0.5, Config.HeightScale)
	container.AutomaticSize = Enum.AutomaticSize.XY
	container.BackgroundTransparency = 1
	container.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, UiTheme.Gap)
	layout.Parent = container

	-- A square, wider for long names such as "Square".
	local key = Instance.new("TextLabel")
	key.Name = "Key"
	key.LayoutOrder = 1
	key.Size = UDim2.fromOffset(0, Config.KeySize)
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
	minimum.MinSize = Vector2.new(Config.KeySize, Config.KeySize)
	minimum.Parent = key

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, UiTheme.Gap)
	padding.PaddingRight = UDim.new(0, UiTheme.Gap)
	padding.Parent = key

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.LayoutOrder = 2
	label.Size = UDim2.fromOffset(0, Config.KeySize)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.BackgroundTransparency = 1
	label.Font = UiTheme.FontBold
	label.TextColor3 = UiTheme.TextColor
	label.TextStrokeTransparency = Config.LabelStrokeTransparency
	label.TextSize = UiTheme.HeadingTextSize
	label.Text = Config.Label
	label.Parent = container

	return gui, key
end

local function setUp()
	MatchState.GetFolder() -- Waits for it here, so that no frame has to
	local gui, key = buildGui()

	CollectionService:GetInstanceRemovedSignal(RoleConfig.HeldTag):Connect(function(victim)
		safeUntil[victim] = os.clock() + GrabConfig.Timing.RegrabDelay
	end)
	RunService.RenderStepped:Connect(function()
		local text = if canGrab() then getKeyText() else nil
		if text then
			key.Text = text
		end
		gui.Enabled = text ~= nil
	end)
end

function GrabPromptController.Start()
	if started then
		return
	end
	started = true
	task.spawn(setUp) -- Waits for the server's state; never blocks the other controllers
end

return GrabPromptController
