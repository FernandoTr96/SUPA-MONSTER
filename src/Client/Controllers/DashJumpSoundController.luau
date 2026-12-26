--!strict
-- The jump sound belongs to the dash and the slide: normal jumps are silent, and a dash, jump-dash
-- or slide plays the character's jump sound when it starts. Client-only and
-- cosmetic. It runs for every player's character.
--
-- The jump sound is the "Jumping" object that Roblox's RbxCharacterSounds script creates in every
-- root part (a Sound, or an AudioPlayer with SoundService.CharacterSoundsUseNewApi). That script
-- plays it on every jump, so it is kept muted through CharacterSoundMuter. On a dash or slide:
-- - Sound: a new Sound with the same settings plays at the original volume, so a jump right
--   after the move stays silent.
-- - AudioPlayer: copying it would also need its wires and emitter, so the original is unmuted
--   for as long as the sound lasts and played. A jump in that window is heard.
-- Dash starts come from DashStartDetector and slide starts from detectSlideStart, both outside the
-- simulation, so rollbacks and resimulation never replay the sound.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CharacterSoundsConfig = require(ReplicatedStorage.Shared.Config.CharacterSoundsConfig)
local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local CharacterSoundMuter = require(script.Parent.Parent.Utility.CharacterSoundMuter)
local DashStartDetector = require(script.Parent.Parent.Utility.DashStartDetector)
local MovementState = require(ReplicatedStorage.Shared.Simulation.MovementState)

local JUMP_SOUND_NAME = "Jumping" -- Set by RbxCharacterSounds
local JUMP_COPY_NAME = "MoveJumpSound"
local MUTE_REASON = "SilentJumps"
local ROOT_NAME = "HumanoidRootPart"
local SLIDING_ATTRIBUTE = "IsSliding" -- Written by the Slide simulation module. Read only.
-- A real slide only starts a full cooldown after the last one ended. IsSliding turning on again
-- sooner than this fraction of the cooldown is a prediction correction of the same slide.
local SLIDE_RESTART_FRACTION = 0.5

local Config = CharacterSoundsConfig.JumpSound

type SlideDetector = {
	wasSliding: boolean,
	lastSlidingAt: number, -- Clock time of the last frame seen sliding
}

local DashJumpSoundController = {}

local started = false
local renderConnection: RBXScriptConnection? = nil
local clock = 0
-- One detector per root part. A new root (respawn) gets a fresh detector, whose first sample
-- only takes a baseline, so respawning never plays the sound.
local detectors: { [BasePart]: DashStartDetector.Detector } = {}
local slideDetectors: { [BasePart]: SlideDetector } = {}
-- AudioPlayer case only: the clock time until which the original stays unmuted.
local unmutedUntil: { [BasePart]: number } = {}

local function getLength(timeLength: number, playbackSpeed: number): number
	if timeLength > 0 and playbackSpeed > 0 then
		return timeLength / playbackSpeed
	end
	return Config.FallbackLength -- Not loaded yet, or unknown
end

-- Call once per frame. True on the frame a new slide is seen. The first sample of a root part only
-- takes a baseline, so a character that streams in mid-slide plays nothing.
local function detectSlideStart(root: BasePart): boolean
	local isSliding = MovementState.Get(root, SLIDING_ATTRIBUTE) == true
	local detector = slideDetectors[root]
	if not detector then
		slideDetectors[root] = {
			wasSliding = isSliding,
			lastSlidingAt = if isSliding then clock else -math.huge,
		}
		return false
	end

	local isNewSlide = isSliding
		and not detector.wasSliding
		and clock - detector.lastSlidingAt > MovementConfig.Slide.Cooldown * SLIDE_RESTART_FRACTION
	detector.wasSliding = isSliding
	if isSliding then
		detector.lastSlidingAt = clock
	end
	return isNewSlide
end

local function playJumpSound(root: BasePart)
	local found = root:FindFirstChild(JUMP_SOUND_NAME)
	if found and found:IsA("Sound") then
		-- A new Sound with the same settings. Clone() would return nil: RbxCharacterSounds makes
		-- its sounds non-Archivable.
		local copy = Instance.new("Sound")
		copy.Name = JUMP_COPY_NAME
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
			local slideStarted = detectSlideStart(root)
			local shouldPlay = (dashStarted and Config.PlayOnDash) or (slideStarted and Config.PlayOnSlide)
			if shouldPlay and isAlive(character) then
				playJumpSound(root)
			end

			local untilTime = unmutedUntil[root]
			if untilTime and clock >= untilTime then
				unmutedUntil[root] = nil
				untilTime = nil
			end
			-- Normal jumps stay silent, except while a move plays the original (AudioPlayer case).
			CharacterSoundMuter.SetMuted(root, JUMP_SOUND_NAME, MUTE_REASON, Config.SilenceJumps and untilTime == nil)
		end
	end

	-- Forget roots that left the game (respawn, streaming out, player leaving). CharacterSoundMuter
	-- forgets them on its own.
	for root in detectors do
		if root.Parent == nil then
			detectors[root] = nil
			slideDetectors[root] = nil
			unmutedUntil[root] = nil
		end
	end
end

function DashJumpSoundController.Start()
	if started or not (Config.SilenceJumps or Config.PlayOnDash or Config.PlayOnSlide) then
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
	table.clear(slideDetectors)
	table.clear(unmutedUntil)
	CharacterSoundMuter.ClearReason(JUMP_SOUND_NAME, MUTE_REASON)
end

return DashJumpSoundController
