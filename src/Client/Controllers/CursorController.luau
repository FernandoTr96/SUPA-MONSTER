--!strict
-- Hides the mouse cursor while the camera is in first person, and shows it again when the
-- camera leaves first person, the Roblox menu is open or one of the game's menus is open. An
-- open game menu also frees the mouse from the first-person lock.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)

local RENDER_STEP_NAME = "CursorController"
-- Run right after the camera moves, so the check sees this frame's camera, and before
-- CameraSmoothingController (Camera + 2) offsets it from its focus.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 1

local GUI_NAME = "CursorUnlock"
local GUI_DISPLAY_ORDER = -1 -- Below every other ScreenGui

local CursorController = {}

local started = false
-- Names of the menus that are open and need the cursor.
local openMenus: { [string]: boolean } = {}
local modalButton: TextButton? = nil

local function isFirstPerson(): boolean
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	local distance = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	return distance < CameraConfig.FirstPersonMaxDistance
end

-- The mouse is not locked while a GuiButton with Modal on is visible, even in first person.
-- https://create.roblox.com/docs/reference/engine/classes/GuiButton#Modal
-- One transparent pixel is enough. It is behind every menu and takes no clicks or selection.
local function createModalButton(): TextButton
	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false
	gui.DisplayOrder = GUI_DISPLAY_ORDER

	local button = Instance.new("TextButton")
	button.Name = "ModalButton"
	button.Size = UDim2.fromOffset(1, 1)
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.Text = ""
	button.AutoButtonColor = false
	button.Active = false
	button.Selectable = false
	button.Visible = false
	button.Modal = true
	button.Parent = gui

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return button
end

local function update()
	local isMenuOpen = next(openMenus) ~= nil
	if modalButton and modalButton.Visible ~= isMenuOpen then
		modalButton.Visible = isMenuOpen
	end

	local shouldShow = GuiService.MenuIsOpen or isMenuOpen or not isFirstPerson()
	-- Write only on change, so other code can read the property without it flickering.
	if UserInputService.MouseIconEnabled ~= shouldShow then
		UserInputService.MouseIconEnabled = shouldShow
	end
end

-- Menus call this when they open and close, each with its own name, so closing one does not hide
-- the cursor another still needs. Takes effect on the next frame.
function CursorController.SetMenuOpen(name: string, isOpen: boolean)
	openMenus[name] = if isOpen then true else nil
end

function CursorController.Start()
	if started then
		return
	end
	started = true
	modalButton = createModalButton()
	RunService:BindToRenderStep(RENDER_STEP_NAME, RENDER_PRIORITY, update)
end

return CursorController
