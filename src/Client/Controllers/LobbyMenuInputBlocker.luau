--!strict
-- Keeps the character still while the lobby menu is open. It adds a client-only InputContext that
-- sinks the movement keys before Roblox's controls and GameplayContext see them, and hides the
-- touch controls. The simulation just reads "nothing pressed", so client and server still agree;
-- GameplayContext itself is replicated and is never changed here.
-- https://create.roblox.com/docs/input/input-action-system#input-contexts

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local GAMEPLAY_CONTEXT_NAME = "GameplayContext" -- Made by Shared/Simulation on the server
local GAMEPLAY_CONTEXT_TIMEOUT = 30

local CONTEXT_NAME = "LobbyMenuContext"
-- The value Roblox's guide uses to run before the default PlayerScripts contexts. The default,
-- which GameplayContext has, is 1000.
local CONTEXT_PRIORITY = 2000

-- Keys of Roblox's own walking and jumping. The game's keys are copied from GameplayContext.
local MOVEMENT_KEYS: { Enum.KeyCode } = {
	Enum.KeyCode.W,
	Enum.KeyCode.A,
	Enum.KeyCode.S,
	Enum.KeyCode.D,
	Enum.KeyCode.Up,
	Enum.KeyCode.Down,
	Enum.KeyCode.Left,
	Enum.KeyCode.Right,
	Enum.KeyCode.Space,
	Enum.KeyCode.ButtonA,
}

local LobbyMenuInputBlocker = {}

local localPlayer = Players.LocalPlayer
local context: InputContext? = nil
local hidTouchControls = false

local function addAction(parent: InputContext, key: Enum.KeyCode, actionType: Enum.InputActionType)
	if parent:FindFirstChild(key.Name) then
		return
	end
	local action = Instance.new("InputAction")
	action.Name = key.Name
	action.Type = actionType
	local binding = Instance.new("InputBinding")
	binding.KeyCode = key
	binding.Parent = action
	action.Parent = parent
end

local function copyGameplayKeys(parent: InputContext)
	local gameplay = localPlayer:WaitForChild(GAMEPLAY_CONTEXT_NAME, GAMEPLAY_CONTEXT_TIMEOUT)
	if not gameplay then
		warn(`[LobbyMenu] {GAMEPLAY_CONTEXT_NAME} did not replicate; its keys still work in the lobby menu`)
		return
	end
	local function copy(instance: Instance)
		if instance:IsA("InputBinding") and instance.KeyCode ~= Enum.KeyCode.None then
			addAction(parent, instance.KeyCode, Enum.InputActionType.Bool)
		end
	end
	gameplay.DescendantAdded:Connect(copy)
	for _, instance in gameplay:GetDescendants() do
		copy(instance)
	end
end

local function createContext(): InputContext
	local newContext = Instance.new("InputContext")
	newContext.Name = CONTEXT_NAME
	newContext.Priority = CONTEXT_PRIORITY
	newContext.Sink = true
	newContext.Enabled = false
	for _, key in MOVEMENT_KEYS do
		addAction(newContext, key, Enum.InputActionType.Bool)
	end
	addAction(newContext, Enum.KeyCode.Thumbstick1, Enum.InputActionType.Direction2D)
	newContext.Parent = localPlayer:WaitForChild("PlayerScripts")
	task.spawn(copyGameplayKeys, newContext)
	return newContext
end

function LobbyMenuInputBlocker.SetBlocked(isBlocked: boolean)
	if not context and not isBlocked then
		return
	end
	local current = context or createContext()
	context = current
	current.Enabled = isBlocked

	-- Give the touch controls back only if this module took them away.
	if isBlocked and UserInputService.TouchEnabled and GuiService.TouchControlsEnabled then
		GuiService.TouchControlsEnabled = false
		hidTouchControls = true
	elseif not isBlocked and hidTouchControls then
		GuiService.TouchControlsEnabled = true
		hidTouchControls = false
	end
end

return LobbyMenuInputBlocker
