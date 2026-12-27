--!strict
-- Draws the expression of every other monkey, and moves its mouth while its player talks.
-- Client-only and cosmetic: it changes only the SpecialMesh of the face shapes, never their parts
-- or welds, so it cannot affect the movement.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MonkeyFaceConfig = require(ReplicatedStorage.Shared.Config.MonkeyFaceConfig)
local MonkeySkinConfig = require(ReplicatedStorage.Shared.Config.MonkeySkinConfig)
local VoiceLevel = require(script.Parent.Parent.Utility.VoiceLevel)

type Expression = MonkeyFaceConfig.Expression

local HEAD_NAME = "Head"
local SETTLED_DISTANCE = 1e-3 -- Below this, a shape is where its expression wants it

type Face = {
	TimeOffset: number, -- So that faces do not shiver in step
	MouthOpen: number, -- By talking: 0 closed, 1 fully open
}

local FaceController = {}

local localPlayer = Players.LocalPlayer
local faces: { [Instance]: Face } = {}
local connections: { RBXScriptConnection } = {}
local started = false
-- What moves the bots' mouths in a developer test. nil: they stay closed.
local botVoice: (() -> number)? = nil
local isBotTalkSimulated = false

-- Every shape that some expression changes.
local animatedShapes: { [string]: boolean } = {}
for _, pose in MonkeyFaceConfig.Poses do
	for name in pose do
		animatedShapes[name] = true
	end
end

animatedShapes[MonkeyFaceConfig.Talk.Shape] = true

local trembles: { [string]: boolean } = {}
for _, name in MonkeyFaceConfig.Tremble.Shapes do
	trembles[name] = true
end

local function getExpression(skin: Instance): Expression
	local value = skin:GetAttribute(MonkeyFaceConfig.ExpressionAttribute) :: any
	return if MonkeyFaceConfig.Poses[value] then value else MonkeyFaceConfig.DefaultExpression
end

-- 0 to 1, from how loud the character's player is talking.
local function getTalkLevel(character: Instance, face: Face): number
	local talk = MonkeyFaceConfig.Talk
	local player = Players:GetPlayerFromCharacter(character :: Model)
	local volume = 0
	if player then
		volume = VoiceLevel.Get(player)
	elseif isBotTalkSimulated then
		local time = os.clock() + face.TimeOffset
		return math.abs(math.sin(time * talk.SimulatedSyllables * math.pi))
	elseif botVoice then
		volume = botVoice()
	end
	local range = talk.Level
	return math.clamp((volume - range.Min) / (range.Max - range.Min), 0, 1)
end

local function updateFace(skin: Instance, face: Face, alpha: number, talkAlpha: number)
	local talk = MonkeyFaceConfig.Talk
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
		local shapeAlpha = alpha
		if name == talk.Shape and face.MouthOpen > 0 then
			offset += talk.Offset * face.MouthOpen
			scale += talk.Scale * face.MouthOpen
			shapeAlpha = talkAlpha
		end
		if (mesh.Offset - offset).Magnitude > SETTLED_DISTANCE then
			mesh.Offset = mesh.Offset:Lerp(offset, shapeAlpha)
		end
		if (mesh.Scale - scale).Magnitude > SETTLED_DISTANCE then
			mesh.Scale = mesh.Scale:Lerp(scale, shapeAlpha)
		end
	end
end

local function onRenderStepped(deltaTime: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local cameraPosition = camera.CFrame.Position
	local talk = MonkeyFaceConfig.Talk
	local alpha = 1 - math.exp(-MonkeyFaceConfig.BlendRate * deltaTime)
	local talkAlpha = 1 - math.exp(-talk.BlendRate * deltaTime)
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
			-- Opens at once and closes gradually, so it does not flutter within a word.
			local closing = face.MouthOpen - talk.CloseSpeed * deltaTime
			face.MouthOpen = math.max(getTalkLevel(character, face), closing, 0)
			updateFace(skin, face, alpha, talkAlpha)
		end
	end
end

-- For the dev tools, on this client only: bots pretend to talk, or their mouths follow a volume.
function FaceController.SetBotTalk(isSimulated: boolean, getVolume: (() -> number)?)
	isBotTalkSimulated = isSimulated
	botVoice = getVolume
end

function FaceController.Start()
	if started then
		return
	end
	started = true

	local function onSkinAdded(skin: Instance)
		faces[skin] = { TimeOffset = math.random(), MouthOpen = 0 }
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
