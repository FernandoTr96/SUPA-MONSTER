--!strict
-- Draws the expression of every other monkey. Client-only and cosmetic: it changes only the
-- SpecialMesh of the face shapes, never their parts or welds, so it cannot affect the movement.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MonkeyFaceConfig = require(ReplicatedStorage.Shared.Config.MonkeyFaceConfig)
local MonkeySkinConfig = require(ReplicatedStorage.Shared.Config.MonkeySkinConfig)

type Expression = MonkeyFaceConfig.Expression

local HEAD_NAME = "Head"
local SETTLED_DISTANCE = 1e-3 -- Below this, a shape is where its expression wants it

type Face = {
	TimeOffset: number, -- So that faces do not shiver in step
}

local FaceController = {}

local localPlayer = Players.LocalPlayer
local faces: { [Instance]: Face } = {}
local connections: { RBXScriptConnection } = {}
local started = false

-- Every shape that some expression changes.
local animatedShapes: { [string]: boolean } = {}
for _, pose in MonkeyFaceConfig.Poses do
	for name in pose do
		animatedShapes[name] = true
	end
end

local trembles: { [string]: boolean } = {}
for _, name in MonkeyFaceConfig.Tremble.Shapes do
	trembles[name] = true
end

local function getExpression(skin: Instance): Expression
	local value = skin:GetAttribute(MonkeyFaceConfig.ExpressionAttribute) :: any
	return if MonkeyFaceConfig.Poses[value] then value else MonkeyFaceConfig.DefaultExpression
end

local function updateFace(skin: Instance, face: Face, alpha: number)
	local expression = getExpression(skin)
	local pose = MonkeyFaceConfig.Poses[expression]
	local tremble = MonkeyFaceConfig.Tremble
	local shiver = Vector3.zero
	if expression == tremble.Expression then
		local angle = (os.clock() + face.TimeOffset) * tremble.Speed * 2 * math.pi
		shiver = Vector3.xAxis * math.sin(angle) * tremble.Amplitude
	end

	for name in animatedShapes do
		-- Looked up each time: with streaming, shapes can arrive late or leave.
		local part = skin:FindFirstChild(name)
		local mesh = part and part:FindFirstChildOfClass("SpecialMesh")
		if not mesh then
			continue
		end
		local change = pose[name]
		local offset = (change and change.Offset or Vector3.zero) + (if trembles[name] then shiver else Vector3.zero)
		local scale = change and change.Scale or Vector3.one
		if (mesh.Offset - offset).Magnitude > SETTLED_DISTANCE then
			mesh.Offset = mesh.Offset:Lerp(offset, alpha)
		end
		if (mesh.Scale - scale).Magnitude > SETTLED_DISTANCE then
			mesh.Scale = mesh.Scale:Lerp(scale, alpha)
		end
	end
end

local function onRenderStepped(deltaTime: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local cameraPosition = camera.CFrame.Position
	local alpha = 1 - math.exp(-MonkeyFaceConfig.BlendRate * deltaTime)
	for skin, face in faces do
		local character = skin.Parent
		-- The local player's own face is never in view.
		if not character or character == localPlayer.Character then
			continue
		end
		local head = character:FindFirstChild(HEAD_NAME)
		if
			head
			and head:IsA("BasePart")
			and (head.Position - cameraPosition).Magnitude <= MonkeyFaceConfig.MaxDistance
		then
			updateFace(skin, face, alpha)
		end
	end
end

function FaceController.Start()
	if started then
		return
	end
	started = true

	local function onSkinAdded(skin: Instance)
		faces[skin] = { TimeOffset = math.random() }
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(MonkeySkinConfig.Tag):Connect(onSkinAdded))
	table.insert(
		connections,
		CollectionService:GetInstanceRemovedSignal(MonkeySkinConfig.Tag):Connect(function(skin)
			faces[skin] = nil
		end)
	)
	for _, skin in CollectionService:GetTagged(MonkeySkinConfig.Tag) do
		onSkinAdded(skin)
	end
	table.insert(connections, RunService.RenderStepped:Connect(onRenderStepped))
end

function FaceController.Stop()
	if not started then
		return
	end
	started = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(faces)
end

return FaceController
