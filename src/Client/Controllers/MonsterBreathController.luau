--!strict
-- Breathing for every monster, player or bot, to build tension: it gets louder and faster as the
-- monster comes closer. Client-only and cosmetic. Each client works it out from its own camera, so
-- every player hears their own danger. A monster does not hear itself. Silent while the player and
-- the monster are face to face (EyeContact).
-- Roblox's own footsteps are silent on monsters. The server tags monster characters (RoleService).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MonsterBreathConfig = require(ReplicatedStorage.Shared.Config.MonsterBreathConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local CharacterSoundMuter = require(script.Parent.Parent.Utility.CharacterSoundMuter)
local EyeContact = require(script.Parent.Parent.Utility.EyeContact)

local MUTE_REASON = "Monster"
local FOOTSTEPS_NAME = "Running" -- Footsteps, set by RbxCharacterSounds
local ROOT_NAME = "HumanoidRootPart"
local MIN_CLOSENESS = 0.001 -- Below this the sound is stopped

type Breath = {
	Root: BasePart,
	Sound: Sound,
	Closeness: number, -- 0 at StartDistance, 1 at FullDistance. Smoothed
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
	return { Root = root, Sound = sound, Closeness = 0, Phase = 0 }
end

local function getCloseness(root: BasePart): number
	local camera = workspace.CurrentCamera
	if not camera then
		return 0
	end
	local distance = (root.Position - camera.CFrame.Position).Magnitude
	local range = MonsterBreathConfig.StartDistance - MonsterBreathConfig.FullDistance
	return math.clamp((MonsterBreathConfig.StartDistance - distance) / range, 0, 1)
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

local function updateBreath(breath: Breath, target: number, deltaTime: number)
	local keep = math.exp(-deltaTime / MonsterBreathConfig.SmoothTime)
	breath.Closeness = target + (breath.Closeness - target) * keep

	local sound = breath.Sound
	if breath.Closeness < MIN_CLOSENESS then
		if sound.Playing then
			sound:Stop()
		end
		breath.Phase = 0
		return
	end

	local far, near = MonsterBreathConfig.FarBreathTime, MonsterBreathConfig.NearBreathTime
	breath.Phase = (breath.Phase + deltaTime / (far + (near - far) * breath.Closeness)) % 1
	local shape, pitch = getBreathShape(breath.Phase)
	sound.Volume = MonsterBreathConfig.Volume * breath.Closeness ^ MonsterBreathConfig.DistanceCurve * shape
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
	-- Fades to silence when the monster is dead or face to face with the player.
	local isHeard = humanoid.Health > 0 and not EyeContact.HasWith(character, root)
	updateBreath(breath, if isHeard then getCloseness(root) else 0, deltaTime)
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
