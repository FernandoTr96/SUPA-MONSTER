--!strict
-- The jump sound belongs to the dash: normal jumps are silent, and a dash or jump-dash plays the
-- character's jump sound. Client-only and cosmetic. It runs for every player's character.
--
-- The jump sound is the "Jumping" object that Roblox's RbxCharacterSounds script creates in every
-- root part (a Sound, or an AudioPlayer with SoundService.CharacterSoundsUseNewApi). That script
-- plays it on every jump, so it is kept muted through CharacterSoundMuter. On a dash:
-- - Sound: a new Sound with the same settings plays at the original volume, so a jump right
--   after the dash stays silent.
-- - AudioPlayer: copying it would also need its wires and emitter, so the original is unmuted
--   for as long as the sound lasts and played. A jump in that window is heard.
-- Dash starts come from DashStartDetector, outside the simulation, so rollbacks and
-- resimulation never replay the sound.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CharacterSoundsConfig = require(ReplicatedStorage.Shared.Config.CharacterSoundsConfig)
local CharacterSoundMuter = require(script.Parent.Parent.Utility.CharacterSoundMuter)
local DashStartDetector = require(script.Parent.Parent.Utility.DashStartDetector)

local JUMP_SOUND_NAME = "Jumping" -- Set by RbxCharacterSounds
local DASH_COPY_NAME = "DashJumpSound"
local MUTE_REASON = "JumpOnlyOnDash"
local ROOT_NAME = "HumanoidRootPart"

local Config = CharacterSoundsConfig.JumpSound

local DashJumpSoundController = {}

local started = false
local renderConnection: RBXScriptConnection? = nil
local clock = 0
-- One detector per root part. A new root (respawn) gets a fresh detector, whose first sample
-- only takes a baseline, so respawning never plays the sound.
local detectors: { [BasePart]: DashStartDetector.Detector } = {}
-- AudioPlayer case only: the clock time until which the original stays unmuted.
local unmutedUntil: { [BasePart]: number } = {}

local function getLength(timeLength: number, playbackSpeed: number): number
	if timeLength > 0 and playbackSpeed > 0 then
		return timeLength / playbackSpeed
	end
	return Config.FallbackLength -- Not loaded yet, or unknown
end

local function playOnDash(root: BasePart)
	local found = root:FindFirstChild(JUMP_SOUND_NAME)
	if found and found:IsA("Sound") then
		-- A new Sound with the same settings. Clone() would return nil: RbxCharacterSounds makes
		-- its sounds non-Archivable.
		local copy = Instance.new("Sound")
		copy.Name = DASH_COPY_NAME
		copy.Archivable = false
		copy.SoundId = found.SoundId
		copy.Volume = CharacterSoundMuter.GetUnmutedVolume(root, JUMP_SOUND_NAME) or found.Volume
		copy.PlaybackSpeed = found.PlaybackSpeed
		copy.RollOffMode = found.RollOffMode
		copy.RollOffMinDistance = found.RollOffMinDistance
		copy.RollOffMaxDistance = found.RollOffMaxDistance
		copy.SoundGroup = found.SoundGroup
		copy.Looped = false
		copy.Parent = root
		copy:Play()
		Debris:AddItem(copy, getLength(copy.TimeLength, copy.PlaybackSpeed) + Config.CleanupMargin)
	elseif found and found:IsA("AudioPlayer") then
		unmutedUntil[root] = clock + getLength(found.TimeLength, found.PlaybackSpeed)
		CharacterSoundMuter.SetMuted(root, JUMP_SOUND_NAME, MUTE_REASON, false)
		found.TimePosition = 0
		found:Play()
	end
end

local function isAlive(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function onRenderStepped(deltaTime: number)
	clock += deltaTime

	for _, player in Players:GetPlayers() do
		local character = player.Character
		local found = character and character:FindFirstChild(ROOT_NAME)
		if character and found and found:IsA("BasePart") then
			local root = found
			local detector = detectors[root]
			if not detector then
				detector = DashStartDetector.new()
				detectors[root] = detector
			end
			local dashStarted = DashStartDetector.Update(detector, root, clock)
			if dashStarted and Config.PlayOnDash and isAlive(character) then
				playOnDash(root)
			end

			local untilTime = unmutedUntil[root]
			if untilTime and clock >= untilTime then
				unmutedUntil[root] = nil
				untilTime = nil
			end
			-- Normal jumps stay silent, except while a dash plays the original (AudioPlayer case).
			CharacterSoundMuter.SetMuted(root, JUMP_SOUND_NAME, MUTE_REASON, Config.SilenceJumps and untilTime == nil)
		end
	end

	-- Forget roots that left the game (respawn, streaming out, player leaving). CharacterSoundMuter
	-- forgets them on its own.
	for root in detectors do
		if root.Parent == nil then
			detectors[root] = nil
			unmutedUntil[root] = nil
		end
	end
end

function DashJumpSoundController.Start()
	if started or not (Config.SilenceJumps or Config.PlayOnDash) then
		return
	end
	started = true
	renderConnection = RunService.RenderStepped:Connect(onRenderStepped)
end

function DashJumpSoundController.Stop()
	if not started then
		return
	end
	started = false
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end
	table.clear(detectors)
	table.clear(unmutedUntil)
	CharacterSoundMuter.ClearReason(JUMP_SOUND_NAME, MUTE_REASON)
end

return DashJumpSoundController
