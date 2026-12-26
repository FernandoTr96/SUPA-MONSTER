--!strict
-- THROWAWAY SPIKE (phase 1): finds out how an on-screen GuiButton can drive the server-made
-- DashAction under Server Authority. Started by Main.client.luau only on touch devices.
--
-- The server creates Player.GameplayContext (see Shared/Simulation/init.luau) with keyboard and
-- gamepad bindings only. A server-made binding cannot point at a button that exists only in this
-- client's PlayerGui, so this controller adds its own InputBinding under the replicated
-- DashAction. It never changes the server's bindings, the context or the simulation.
-- Mode is chosen in TouchInputSpikeConfig:
--   A "UIButtonBinding": Automatic binding with UIButton = the button; the engine drives it.
--   B "ScriptableFire":  Scriptable binding; this script calls Fire(true/false) on press/release.
-- Docs: https://create.roblox.com/docs/reference/engine/classes/InputBinding

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TouchInputSpikeConfig = require(ReplicatedStorage.Shared.Config.TouchInputSpikeConfig)

local CONTEXT_NAME = "GameplayContext" -- Made by Shared/Simulation on the server
local ACTION_NAME = "DashAction" -- Declared in Shared/Simulation/PlayerMovement
local GUI_NAME = "TouchInputSpike"
local LOG_PREFIX = "[TouchInputSpike]"

local Config = TouchInputSpikeConfig
local ButtonConfig = TouchInputSpikeConfig.Button

local TouchInputSpikeController = {}

local localPlayer = Players.LocalPlayer
local started = false

local function buildButton(): (ScreenGui, TextButton)
	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false -- The binding keeps pointing at this button across respawns
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local button = Instance.new("TextButton")
	button.Name = "DashButton"
	button.AnchorPoint = Vector2.new(1, 1) -- Positioned by its bottom right corner (layoutButton)
	button.BackgroundColor3 = ButtonConfig.BackgroundColor
	button.BackgroundTransparency = ButtonConfig.BackgroundTransparency
	button.AutoButtonColor = false
	button.Font = ButtonConfig.Font
	button.Text = ButtonConfig.Label
	button.TextColor3 = ButtonConfig.TextColor
	button.TextScaled = true
	button.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0) -- Round button
	corner.Parent = button

	return gui, button
end

-- Same size as Roblox's default touch jump button, in the same row, just left of it.
local function layoutButton(gui: ScreenGui, button: TextButton)
	local screen = gui.AbsoluteSize
	local isSmall = math.min(screen.X, screen.Y) <= ButtonConfig.SmallScreenMaxSide
	local size = if isSmall then ButtonConfig.SmallJumpSize else ButtonConfig.LargeJumpSize
	local jumpRight = ButtonConfig.JumpRightFactor * size - ButtonConfig.JumpRightInset
	local jumpBottom = if isSmall then ButtonConfig.SmallJumpBottom else ButtonConfig.LargeJumpBottomFactor * size
	local dashRight = jumpRight + size + ButtonConfig.GapFraction * size
	button.Size = UDim2.fromOffset(size, size)
	button.Position = UDim2.new(1, -dashRight, 1, -jumpBottom)
end

-- Visual feedback only, so the tester can tell a press reached the button.
local function showPressed(button: TextButton, isPressed: boolean)
	button.BackgroundColor3 = if isPressed then ButtonConfig.PressedBackgroundColor else ButtonConfig.BackgroundColor
end

local function isPressInput(input: InputObject): boolean
	-- Device Emulator turns mouse clicks into touches, but accept the mouse too for desktop checks.
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

-- Calls back once when the press that began on the button ends, even if the finger slid off it.
local function trackPress(button: TextButton, onChanged: (isPressed: boolean) -> ())
	local activeInput: InputObject? = nil
	local endConnection: RBXScriptConnection? = nil

	button.InputBegan:Connect(function(input: InputObject)
		if activeInput or not isPressInput(input) or input.UserInputState ~= Enum.UserInputState.Begin then
			return
		end
		activeInput = input
		onChanged(true)
		endConnection = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			if input.UserInputState ~= Enum.UserInputState.End and input.UserInputState ~= Enum.UserInputState.Cancel then
				return
			end
			if endConnection then
				endConnection:Disconnect()
				endConnection = nil
			end
			activeInput = nil
			onChanged(false)
		end)
	end)
end

-- A: the engine reads the button for us.
local function wireUIButtonBinding(action: InputAction, button: TextButton)
	local binding = Instance.new("InputBinding")
	binding.Name = Config.BindingName
	binding.UIButton = button
	binding.Parent = action
	trackPress(button, function(isPressed)
		showPressed(button, isPressed)
	end)
	print(`{LOG_PREFIX} Mode A: added an InputBinding with UIButton under {ACTION_NAME}`)
end

-- B: this script drives the binding itself.
local function wireScriptableFire(action: InputAction, button: TextButton)
	local binding = Instance.new("InputBinding")
	binding.Name = Config.BindingName
	binding.Type = Enum.InputBindingType.Scriptable
	binding.Parent = action
	trackPress(button, function(isPressed)
		showPressed(button, isPressed)
		local ok, err = pcall(function()
			binding:Fire(isPressed)
		end)
		if not ok then
			warn(`{LOG_PREFIX} Mode B: InputBinding:Fire({isPressed}) failed: {err}`)
		end
	end)
	print(`{LOG_PREFIX} Mode B: added a Scriptable InputBinding under {ACTION_NAME}`)
end

local function logActionState(action: InputAction)
	action.StateChanged:Connect(function(state)
		print(`{LOG_PREFIX} {ACTION_NAME} state on client: {state}`)
	end)
end

local function setUp()
	local context = localPlayer:WaitForChild(CONTEXT_NAME, Config.ReplicationTimeout)
	local actionInstance = context and context:WaitForChild(ACTION_NAME, Config.ReplicationTimeout)
	if not actionInstance or not actionInstance:IsA("InputAction") then
		warn(`{LOG_PREFIX} {CONTEXT_NAME}.{ACTION_NAME} did not replicate; no touch dash button`)
		return
	end
	local action = actionInstance :: InputAction

	if action:FindFirstChild(Config.BindingName) then
		warn(`{LOG_PREFIX} A spike binding already exists under {ACTION_NAME}; not adding another`)
		return
	end

	local gui, button = buildButton()
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	layoutButton(gui, button)
	-- Rotating the phone or resizing the window changes the screen size.
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layoutButton(gui, button)
	end)

	logActionState(action)
	if Config.Mode == "UIButtonBinding" then
		wireUIButtonBinding(action, button)
	elseif Config.Mode == "ScriptableFire" then
		wireScriptableFire(action, button)
	else
		warn(`{LOG_PREFIX} Unknown Mode {Config.Mode}`)
	end
end

function TouchInputSpikeController.Start()
	if started or not Config.Enabled then
		return
	end
	started = true
	task.spawn(setUp) -- Waits for replication; never block the other controllers
end

return TouchInputSpikeController
