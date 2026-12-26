--!strict
-- Speed lines when the local character starts a dash or jump-dash: thin streaks around the edges
-- of the screen shoot outward and fade, as if the world rushes past. Client-only and visual.
-- It reads the dash start from root part attributes (DashStartDetector) and never writes
-- movement state, so rollbacks and resimulation never replay it.
--
-- The streaks are plain Frames, so no image asset is needed. Each one is rotated to point away
-- from the screen center, and a UIGradient fades its inner end so it tapers toward the middle.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local ScreenEffectsConfig = require(ReplicatedStorage.Shared.Config.ScreenEffectsConfig)
local CameraSmoothingController = require(script.Parent.CameraSmoothingController)
local DashStartDetector = require(script.Parent.Parent.Utility.DashStartDetector)
local Envelope = require(script.Parent.Parent.Utility.Envelope)

local GUI_NAME = "DashSpeedLines"
local RENDER_STEP_NAME = "DashSpeedLines"
-- After the camera and its effects have moved (Camera + 2), so the first-person check sees
-- this frame's camera.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 4
-- Gradient along a streak, from its inner end (toward the center) to its outer end.
local STREAK_TRANSPARENCY = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.6, 0),
	NumberSequenceKeypoint.new(1, 0.3),
})

local Config = ScreenEffectsConfig.DashSpeedLines

type Streak = {
	frame: Frame,
	angle: number, -- Radians, 0 pointing right, growing clockwise on screen
	length: number, -- Fraction of half the screen diagonal
	thickness: number, -- Pixels
}

local DashSpeedLinesController = {}

local localPlayer = Players.LocalPlayer
local started = false
local screenGui: ScreenGui? = nil
local streaks: { Streak } = {}
local random = Random.new()

local clock = 0
local dashDetector = DashStartDetector.new()
local dashStartedAt = -math.huge
local trackedRoot: BasePart? = nil
local linesVisible = false

local function buildGui(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false -- Built once; it follows the current character by itself
	gui.IgnoreGuiInset = true -- Cover the whole screen, behind the top bar too
	gui.DisplayOrder = Config.DisplayOrder
	gui.Enabled = false

	for index = 1, Config.Count do
		local frame = Instance.new("Frame")
		frame.Name = `Streak{index}`
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BackgroundColor3 = Config.Color
		frame.BorderSizePixel = 0
		frame.Parent = gui

		local gradient = Instance.new("UIGradient")
		gradient.Transparency = STREAK_TRANSPARENCY
		gradient.Parent = frame

		table.insert(streaks, {
			frame = frame,
			angle = 0,
			length = 0,
			thickness = 1,
		})
	end
	return gui
end

-- New random layout for each dash, so two dashes never look the same.
local function scatterStreaks()
	local gap = 2 * math.pi / math.max(#streaks, 1)
	for index, streak in streaks do
		streak.angle = (index - 1) * gap + random:NextNumber(-0.5, 0.5) * gap * Config.AngleJitter
		streak.length = random:NextNumber(Config.LengthMin, Config.LengthMax)
		streak.thickness = random:NextInteger(Config.ThicknessMin, Config.ThicknessMax)
	end
end

local function setVisible(visible: boolean)
	if screenGui and linesVisible ~= visible then
		linesVisible = visible
		screenGui.Enabled = visible
	end
end

-- The local character's root, but only while the camera follows it in first person.
local function getFirstPersonRoot(camera: Camera): BasePart?
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or camera.CameraSubject ~= humanoid then
		return nil
	end
	-- Same first-person check as CursorController, undoing the correction smoothing offset.
	local cameraPosition = camera.CFrame.Position - CameraSmoothingController.GetOffset()
	if (cameraPosition - camera.Focus.Position).Magnitude > CameraConfig.FirstPersonMaxDistance then
		return nil
	end
	return humanoid.RootPart
end

local function drawStreaks(strength: number, progress: number)
	local gui = screenGui
	if not gui then
		return
	end
	local screenSize = gui.AbsoluteSize
	local center = screenSize / 2
	local halfDiagonal = center.Magnitude
	local transparency = 1 - (1 - Config.Transparency) * strength
	local innerRadius = (Config.InnerRadius + Config.Travel * progress) * halfDiagonal

	for _, streak in streaks do
		local direction = Vector2.new(math.cos(streak.angle), math.sin(streak.angle))
		local lengthPixels = streak.length * halfDiagonal
		local middle = center + direction * (innerRadius + lengthPixels / 2)
		local frame = streak.frame
		frame.Position = UDim2.fromOffset(middle.X, middle.Y)
		frame.Size = UDim2.fromOffset(lengthPixels, streak.thickness)
		frame.Rotation = math.deg(streak.angle)
		frame.BackgroundTransparency = transparency
	end
end

local function onRenderStep(deltaTime: number)
	clock += deltaTime
	local camera = Workspace.CurrentCamera
	local root = camera and getFirstPersonRoot(camera)
	if not root then
		trackedRoot = nil
		setVisible(false)
		return
	end
	if root ~= trackedRoot then
		trackedRoot = root -- New character, or back in first person: take a fresh baseline
		DashStartDetector.Reset(dashDetector)
		dashStartedAt = -math.huge
	end
	if DashStartDetector.Update(dashDetector, root, clock) then
		dashStartedAt = clock
		scatterStreaks()
	end

	local elapsed = clock - dashStartedAt
	local strength = Envelope.AttackHoldRelease(elapsed, Config.AttackTime, Config.HoldTime, Config.ReleaseTime)
	if strength <= 0 then
		setVisible(false)
		return
	end
	local duration = Envelope.Duration(Config.AttackTime, Config.HoldTime, Config.ReleaseTime)
	setVisible(true)
	drawStreaks(strength, math.clamp(elapsed / duration, 0, 1))
end

function DashSpeedLinesController.Start()
	if started or not Config.Enabled then
		return
	end
	started = true

	local gui = buildGui()
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	screenGui = gui
	RunService:BindToRenderStep(RENDER_STEP_NAME, RENDER_PRIORITY, onRenderStep)
end

function DashSpeedLinesController.Stop()
	if not started then
		return
	end
	started = false

	RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	if screenGui then
		screenGui:Destroy()
		screenGui = nil
	end
	table.clear(streaks)
	trackedRoot = nil
	linesVisible = false
	DashStartDetector.Reset(dashDetector)
	dashStartedAt = -math.huge
end

return DashSpeedLinesController
