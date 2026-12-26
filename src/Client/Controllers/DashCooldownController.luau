--!strict
-- On-screen dash cooldown indicator: a small bar at the bottom center that fills up while the
-- dash recharges. Client-only and visual. It reads the local character's dash state and never
-- writes it, so it has no effect on the simulation or on what the server decides.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HudConfig = require(ReplicatedStorage.Shared.Config.HudConfig)
local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local MovementState = require(ReplicatedStorage.Shared.Simulation.MovementState)

local GUI_NAME = "DashIndicator"
-- Written by the simulation (MovementState). Read only.
local DASH_COOLDOWN_LEFT_ATTRIBUTE = "DashCooldownLeft"
local AIR_DASH_USED_ATTRIBUTE = "AirDashUsed"

local Config = HudConfig.DashIndicator

local DashCooldownController = {}

local localPlayer = Players.LocalPlayer
local started = false
local connection: RBXScriptConnection? = nil
local screenGui: ScreenGui? = nil
local container: Frame? = nil
local fill: Frame? = nil
local label: TextLabel? = nil
local readyFlash = 0
local wasReady = true

local function buildGui(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false -- Built once; it follows the current character by itself
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local frame = Instance.new("Frame")
	frame.Name = "Container"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -Config.BottomOffset)
	frame.Size = UDim2.fromOffset(Config.Width, Config.LabelHeight + Config.LabelGap + Config.BarHeight)
	frame.BackgroundTransparency = 1
	frame.Parent = gui

	local text = Instance.new("TextLabel")
	text.Name = "Label"
	text.Size = UDim2.new(1, 0, 0, Config.LabelHeight)
	text.BackgroundTransparency = 1
	text.Font = Config.Font
	text.TextScaled = true
	text.Text = Config.Label
	text.TextColor3 = Config.ReadyColor
	text.Parent = frame

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.fromScale(0, 1)
	bar.Size = UDim2.new(1, 0, 0, Config.BarHeight)
	bar.BackgroundColor3 = Config.BackgroundColor
	bar.BackgroundTransparency = Config.BackgroundTransparency
	bar.BorderSizePixel = 0
	bar.Parent = frame

	local barFill = Instance.new("Frame")
	barFill.Name = "Fill"
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Config.ReadyColor
	barFill.BorderSizePixel = 0
	barFill.Parent = bar

	container = frame
	fill = barFill
	label = text
	return gui
end

local function update(deltaTime: number)
	if not container or not fill or not label then
		return
	end

	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local canDash = RoleConfig.GetMovement(RoleConfig.GetRole(localPlayer)).Dash.Enabled
	if not root or not humanoid or humanoid.Health <= 0 or not canDash then
		container.Visible = false
		return
	end
	container.Visible = true

	local cooldownLeft = MovementState.Get(root, DASH_COOLDOWN_LEFT_ATTRIBUTE)
	local cooldown = MovementConfig.Dash.Cooldown
	local charge = 1
	if typeof(cooldownLeft) == "number" and cooldown > 0 then
		charge = 1 - math.clamp(cooldownLeft / cooldown, 0, 1)
	end
	local airDashSpent = MovementState.Get(root, AIR_DASH_USED_ATTRIBUTE) == true
	local ready = charge >= 1 and not airDashSpent

	if ready and not wasReady then
		readyFlash = 1
	end
	wasReady = ready
	readyFlash *= math.exp(-Config.ReadyFlashRate * deltaTime)

	local color = if airDashSpent then Config.SpentColor elseif ready then Config.ReadyColor else Config.ChargingColor
	fill.Size = UDim2.fromScale(charge, 1)
	fill.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), readyFlash)
	label.TextColor3 = color
	label.TextTransparency = if ready then Config.ReadyLabelTransparency else Config.ChargingLabelTransparency
end

function DashCooldownController.Start()
	if started or not Config.Enabled then
		return
	end
	started = true

	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = buildGui()
	gui.Parent = playerGui
	screenGui = gui
	connection = RunService.RenderStepped:Connect(update)
end

function DashCooldownController.Stop()
	if not started then
		return
	end
	started = false

	if connection then
		connection:Disconnect()
		connection = nil
	end
	if screenGui then
		screenGui:Destroy()
		screenGui = nil
	end
	container = nil
	fill = nil
	label = nil
	readyFlash = 0
	wasReady = true
end

return DashCooldownController
