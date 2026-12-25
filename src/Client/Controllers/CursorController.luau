--!strict
-- Hides the mouse cursor while the camera is in first person, and shows it again when the
-- camera leaves first person or the Roblox menu is open. Purely visual: it does not change
-- how the mouse moves the camera.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)

local RENDER_STEP_NAME = "CursorController"
-- Run right after the camera moves, so the check sees this frame's camera, and before
-- CameraSmoothingController (Camera + 2) offsets it from its focus.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 1

local CursorController = {}

local started = false

local function isFirstPerson(): boolean
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	local distance = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	return distance < CameraConfig.FirstPersonMaxDistance
end

local function update()
	local shouldShow = GuiService.MenuIsOpen or not isFirstPerson()
	-- Write only on change, so other code can read the property without it flickering.
	if UserInputService.MouseIconEnabled ~= shouldShow then
		UserInputService.MouseIconEnabled = shouldShow
	end
end

function CursorController.Start()
	if started then
		return
	end
	started = true
	RunService:BindToRenderStep(RENDER_STEP_NAME, RENDER_PRIORITY, update)
end

return CursorController
