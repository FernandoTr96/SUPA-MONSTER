--!strict
-- Subtle, heavy footsteps that only the monster's own player hears. Client-only and cosmetic: the
-- sounds are created on that player's client, so they never reach anyone else, and they have no
-- direction. For everybody else, monsters stay without footsteps (MonsterBreathController mutes
-- Roblox's own). The steps follow the distance covered on the ground. The server tags monster
-- characters (RoleService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local MonsterFootstepsConfig = require(ReplicatedStorage.Shared.Config.MonsterFootstepsConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)

local ROOT_NAME = "HumanoidRootPart"
-- A step can start before the last one has ended, so they take turns.
local SOUND_COUNT = 2

local MonsterFootstepsController = {}

local started = false
local random = Random.new()
local sounds: { Sound } = {}
local nextSound = 1
local stepProgress = MonsterFootstepsConfig.FirstStepProgress -- A step plays each time it reaches 1

local function createSound(): Sound
	local sound = Instance.new("Sound")
	sound.Name = "MonsterFootstep"
	sound.SoundId = MonsterFootstepsConfig.SoundId

	local equalizer = Instance.new("EqualizerSoundEffect")
	equalizer.LowGain = MonsterFootstepsConfig.LowGain
	equalizer.MidGain = MonsterFootstepsConfig.MidGain
	equalizer.HighGain = MonsterFootstepsConfig.HighGain
	equalizer.Parent = sound
	sound.Parent = SoundService
	return sound
end

-- 1, changed at random by up to this fraction.
local function vary(variation: number): number
	return 1 + random:NextNumber(-variation, variation)
end

local function playStep(volume: number)
	local sound = sounds[nextSound]
	nextSound = nextSound % #sounds + 1
	sound.Volume = volume * vary(MonsterFootstepsConfig.VolumeVariation)
	sound.PlaybackSpeed = MonsterFootstepsConfig.Pitch * vary(MonsterFootstepsConfig.PitchVariation)
	sound.TimePosition = 0
	sound:Play()
end

-- Speed over the ground of the local player's living monster. 0 for a survivor, in the air and on
-- a wall.
local function getMonsterGroundSpeed(): number
	local character = Players.LocalPlayer.Character
	if not character or not character:HasTag(RoleConfig.MonsterTag) then
		return 0
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild(ROOT_NAME)
	-- The Character Controller Library does not keep Humanoid.FloorMaterial up to date.
	local controllerManager = character:FindFirstChildOfClass("ControllerManager")
	local active = controllerManager and controllerManager.ActiveController
	if
		not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or not active
		or not active:IsA("GroundController")
	then
		return 0
	end
	local velocity = root.AssemblyLinearVelocity
	return Vector3.new(velocity.X, 0, velocity.Z).Magnitude
end

local function onRenderStepped(deltaTime: number)
	local config = MonsterFootstepsConfig
	local speed = getMonsterGroundSpeed()
	if speed < config.MinSpeed then
		stepProgress = config.FirstStepProgress
		return
	end

	local ground = RoleConfig.GetMovement("Monster").Ground
	local sprintBlend = math.clamp((speed - ground.WalkSpeed) / (ground.SprintSpeed - ground.WalkSpeed), 0, 1)
	local stepLength = config.WalkStepLength + (config.SprintStepLength - config.WalkStepLength) * sprintBlend
	stepProgress += math.min(speed / stepLength, config.MaxStepsPerSecond) * deltaTime
	if stepProgress >= 1 then
		stepProgress %= 1 -- After a long frame, one step and not several at once
		playStep(config.WalkVolume + (config.SprintVolume - config.WalkVolume) * sprintBlend)
	end
end

function MonsterFootstepsController.Start()
	if started or not MonsterFootstepsConfig.Enabled then
		return
	end
	started = true
	for _ = 1, SOUND_COUNT do
		table.insert(sounds, createSound())
	end
	RunService.RenderStepped:Connect(onRenderStepped)
end

return MonsterFootstepsController
