--!strict
-- Breathing for every monster, player or bot, to build tension: it gets louder and faster as the
-- monster comes closer. Client-only and cosmetic. Each client works it out from its own camera, so
-- every player hears their own danger. A monster does not hear itself. It fades out once the
-- monster is next to the listener (MonsterProximity).
-- Roblox's own footsteps are silent on monsters. The server tags monster characters (RoleService).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MonsterBreathConfig = require(ReplicatedStorage.Shared.Config.MonsterBreathConfig)
local MonsterProximityConfig = require(ReplicatedStorage.Shared.Config.MonsterProximityConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local CharacterSoundMuter = require(script.Parent.Parent.Utility.CharacterSoundMuter)
local MonsterProximity = require(script.Parent.Parent.Utility.MonsterProximity)

local MUTE_REASON = "Monster"
local FOOTSTEPS_NAME = "Running" -- Footsteps, set by RbxCharacterSounds
local ROOT_NAME = "HumanoidRootPart"
local MIN_AUDIBLE = 0.001 -- Closeness or presence below this stops the sound

type Breath = {
	Root: BasePart,
	Sound: Sound,
	Closeness: number, -- 0 at StartDistance, 1 at FullDistance or nearer. Smoothed
	Presence: number, -- 1 normally, 0 when it is next to the listener or dead. Smoothed
	Phase: number, -- 0 to 1 within the current breath
}

local MonsterBreathController = {}

local started = false
local breaths: { [Instance]: Breath } = {}

local function createBreath(root: BasePart): Breath
	local sound = Instance.new("Sound")
	sound.Name = "MonsterBreath"
	sound.SoundId = MonsterBreathConfig.SoundId
	sound.Looped = true
	sound.Volume = 0
	-- The volume is set here from the distance. Roblox only gives the direction it comes from.
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = MonsterBreathConfig.StartDistance
	sound.RollOffMaxDistance = MonsterBreathConfig.StartDistance * 2

	local equalizer = Instance.new("EqualizerSoundEffect")
	equalizer.LowGain = MonsterBreathConfig.LowGain
	equalizer.MidGain = MonsterBreathConfig.MidGain
	equalizer.HighGain = MonsterBreathConfig.HighGain
	equalizer.Parent = sound
	sound.Parent = root
	return { Root = root, Sound = sound, Closeness = 0, Presence = 0, Phase = 0 }
end

-- Closeness and presence for the current distance.
local function getTargets(character: Instance, root: BasePart): (number, number)
	local config = MonsterBreathConfig
	local camera = workspace.CurrentCamera
	if not camera then
		return 0, 0
	end
	local distance = (root.Position - camera.CFrame.Position).Magnitude
	local closeness = (config.StartDistance - distance) / (config.StartDistance - MonsterProximityConfig.FullDistance)
	return math.clamp(closeness, 0, 1), MonsterProximity.GetPresence(character, distance)
end

-- Volume (0 to 1) and playback speed at a point of the breath: in, short pause, out, silence.
local function getBreathShape(phase: number): (number, number)
	local config = MonsterBreathConfig
	if phase < config.InhalePart then
		return math.sin(math.pi * phase / config.InhalePart) * config.InhaleVolume, config.InhalePitch
	end
	local exhale = (phase - config.InhalePart - config.PausePart) / config.ExhalePart
	if exhale > 0 and exhale < 1 then
		return math.sin(math.pi * exhale), config.ExhalePitch
	end
	return 0, config.ExhalePitch
end

local function updateBreath(breath: Breath, closeness: number, presence: number, deltaTime: number)
	local keep = math.exp(-deltaTime / MonsterBreathConfig.SmoothTime)
	breath.Closeness = closeness + (breath.Closeness - closeness) * keep
	breath.Presence = presence + (breath.Presence - presence) * keep

	local sound = breath.Sound
	if math.min(breath.Closeness, breath.Presence) < MIN_AUDIBLE then
		if sound.Playing then
			sound:Stop()
		end
		breath.Phase = 0
		return
	end

	local far, near = MonsterBreathConfig.FarBreathTime, MonsterBreathConfig.NearBreathTime
	breath.Phase = (breath.Phase + deltaTime / (far + (near - far) * breath.Closeness)) % 1
	local shape, pitch = getBreathShape(breath.Phase)
	local loudness = breath.Closeness ^ MonsterBreathConfig.DistanceCurve * breath.Presence
	sound.Volume = MonsterBreathConfig.Volume * loudness * shape
	sound.PlaybackSpeed = pitch
	if not sound.Playing then
		sound:Play()
	end
end

local function updateMonster(character: Instance, deltaTime: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild(ROOT_NAME)
	if not humanoid or not root or not root:IsA("BasePart") then
		return
	end
	CharacterSoundMuter.SetMuted(root, FOOTSTEPS_NAME, MUTE_REASON, true)
	if character == Players.LocalPlayer.Character then
		return
	end

	local breath = breaths[character]
	if not breath or breath.Root ~= root then
		breath = createBreath(root)
		breaths[character] = breath
	end
	local closeness, presence = getTargets(character, root)
	-- A dead monster fades to silence.
	updateBreath(breath, closeness, if humanoid.Health > 0 then presence else 0, deltaTime)
end

function MonsterBreathController.Start()
	if started then
		return
	end
	started = true
	-- The sound lives in the root part and goes away with it.
	CollectionService:GetInstanceRemovedSignal(RoleConfig.MonsterTag):Connect(function(character)
		breaths[character] = nil
	end)
	RunService.RenderStepped:Connect(function(deltaTime)
		for _, character in CollectionService:GetTagged(RoleConfig.MonsterTag) do
			if character:IsDescendantOf(workspace) then
				updateMonster(character, deltaTime)
			end
		end
	end)
end

return MonsterBreathController
