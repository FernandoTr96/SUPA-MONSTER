--!strict
-- Plays a drag sound instead of footsteps while any player's character slides. Client-only and
-- cosmetic: it reads the IsSliding attribute the simulation writes and never changes movement.
--
-- Footsteps are the "Running" object that Roblox's RbxCharacterSounds script creates in every
-- root part. They are muted through CharacterSoundMuter (reason "Slide"), which other systems
-- such as the dash share, so they never restore each other's muted volume.
--
-- The attribute signal only wakes a character up. Its state is then read once per rendered
-- frame, after any rollback of the simulation, until the slide has ended and faded out.
--
-- The sound is one complete slide, from the start of the drag to the stop. It plays once per slide,
-- from its start, and fades out if the slide ends first.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local SlideSoundConfig = require(ReplicatedStorage.Shared.Config.SlideSoundConfig)
local CharacterSoundMuter = require(script.Parent.Parent.Utility.CharacterSoundMuter)

local SLIDING_ATTRIBUTE = "IsSliding"
local ROOT_NAME = "HumanoidRootPart"
local FOOTSTEPS_NAME = "Running" -- Set by RbxCharacterSounds
local DRAG_SOUND_NAME = "SlideDrag"
local MUTE_REASON = "Slide"

type RootState = {
	root: BasePart,
	dragSound: Sound,
	fade: number, -- 0 is silent, 1 is full volume
	wasSliding: boolean,
	needsPlay: boolean, -- A slide started and its sound has not played yet
	speedVariation: number, -- Playback speed factor of the current slide
	connection: RBXScriptConnection,
}

type CharacterState = {
	character: Model,
	rootState: RootState?,
	connections: { RBXScriptConnection },
}

local SlideSoundController = {}

local started = false
local characterStates: { [Player]: CharacterState } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
-- Roots that are sliding or fading out. The render connection only exists while there are any.
local activeRoots: { [RootState]: true } = {}
local renderConnection: RBXScriptConnection? = nil

local function disconnectAll(connections: { RBXScriptConnection })
	for _, connection in connections do
		connection:Disconnect()
	end
end

local function createDragSound(): Sound
	local sound = Instance.new("Sound")
	sound.Name = DRAG_SOUND_NAME
	sound.Archivable = false
	sound.SoundId = SlideSoundConfig.SoundId
	sound.Looped = false
	sound.Volume = 0
	sound.RollOffMinDistance = SlideSoundConfig.RollOffMinDistance
	sound.RollOffMaxDistance = SlideSoundConfig.RollOffMaxDistance
	return sound
end

local function restoreFootsteps(state: RootState)
	CharacterSoundMuter.SetMuted(state.root, FOOTSTEPS_NAME, MUTE_REASON, false)
end

-- Called every frame while sliding, so a Running object that RbxCharacterSounds replaces
-- mid-slide is muted too.
local function muteFootsteps(state: RootState)
	CharacterSoundMuter.SetMuted(state.root, FOOTSTEPS_NAME, MUTE_REASON, true)
end

local function isSliding(root: BasePart): boolean
	if root:GetAttribute(SLIDING_ATTRIBUTE) ~= true then
		return false
	end
	-- Do not depend on the simulation to clear the attribute of a dead character.
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function getPlaybackSpeed(root: BasePart): number
	local minSpeed = MovementConfig.Slide.EndSpeed
	local range = MovementConfig.Momentum.MaxSpeed - minSpeed
	local velocity = root.AssemblyLinearVelocity
	local horizontalSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local blend = if range > 0 then math.clamp((horizontalSpeed - minSpeed) / range, 0, 1) else 1
	return SlideSoundConfig.MinPlaybackSpeed
		+ (SlideSoundConfig.MaxPlaybackSpeed - SlideSoundConfig.MinPlaybackSpeed) * blend
end

local function deactivate(state: RootState)
	activeRoots[state] = nil
	state.fade = 0
	state.wasSliding = false
	state.needsPlay = false
	state.dragSound:Stop()
	state.dragSound.Volume = 0
	restoreFootsteps(state)
	if renderConnection and next(activeRoots) == nil then
		renderConnection:Disconnect()
		renderConnection = nil
	end
end

local function updateRoot(state: RootState, deltaTime: number)
	local sliding = isSliding(state.root)
	if sliding and not state.wasSliding then
		state.needsPlay = true
		state.speedVariation = 1 + (math.random() * 2 - 1) * SlideSoundConfig.PlaybackSpeedVariation
	end
	state.wasSliding = sliding
	local fadeTime = if sliding then SlideSoundConfig.FadeInTime else SlideSoundConfig.FadeOutTime
	local fadeStep = if fadeTime > 0 then deltaTime / fadeTime else 1
	state.fade = math.clamp(state.fade + (if sliding then fadeStep else -fadeStep), 0, 1)
	if not sliding and state.fade <= 0 then
		deactivate(state)
		return
	end

	local dragSound = state.dragSound
	if not dragSound.IsLoaded then
		return -- Still loading, or it failed: keep the footsteps, so the slide is not silent
	end
	muteFootsteps(state)
	dragSound.Volume = SlideSoundConfig.Volume * state.fade
	dragSound.PlaybackSpeed = getPlaybackSpeed(state.root) * state.speedVariation
	if state.needsPlay then
		state.needsPlay = false
		dragSound.TimePosition = 0
		dragSound:Play()
	end
end

local function onRenderStepped(deltaTime: number)
	for state in activeRoots do
		updateRoot(state, deltaTime)
	end
end

local function activateIfSliding(state: RootState)
	if not isSliding(state.root) then
		return -- An active root notices the end of its slide by itself
	end
	activeRoots[state] = true
	if not renderConnection then
		renderConnection = RunService.RenderStepped:Connect(onRenderStepped)
	end
end

local function attachRoot(root: BasePart): RootState
	local dragSound = createDragSound()
	dragSound.Parent = root -- Created before the first slide, so it has time to load
	local state: RootState
	state = {
		root = root,
		dragSound = dragSound,
		fade = 0,
		wasSliding = false,
		needsPlay = false,
		speedVariation = 1,
		connection = root:GetAttributeChangedSignal(SLIDING_ATTRIBUTE):Connect(function()
			activateIfSliding(state)
		end),
	}
	activateIfSliding(state) -- It may already be sliding when it streams in
	return state
end

local function detachRoot(state: RootState)
	state.connection:Disconnect()
	deactivate(state)
	state.dragSound:Destroy()
end

-- Follows the character's current root part, which can load late, stream out or be replaced.
local function refreshRoot(characterState: CharacterState)
	local found = characterState.character:FindFirstChild(ROOT_NAME)
	local root = if found and found:IsA("BasePart") then found else nil
	local current = characterState.rootState
	if current then
		if current.root == root then
			return
		end
		detachRoot(current)
		characterState.rootState = nil
	end
	if root then
		characterState.rootState = attachRoot(root)
	end
end

local function untrackCharacter(player: Player)
	local characterState = characterStates[player]
	if not characterState then
		return
	end
	characterStates[player] = nil
	disconnectAll(characterState.connections)
	if characterState.rootState then
		detachRoot(characterState.rootState)
	end
end

local function trackCharacter(player: Player, character: Model)
	untrackCharacter(player)
	local characterState: CharacterState = {
		character = character,
		rootState = nil,
		connections = {},
	}
	characterStates[player] = characterState

	local function onChildChanged(child: Instance)
		if child.Name == ROOT_NAME then
			refreshRoot(characterState)
		end
	end
	table.insert(characterState.connections, character.ChildAdded:Connect(onChildChanged))
	table.insert(characterState.connections, character.ChildRemoved:Connect(onChildChanged))
	refreshRoot(characterState)
end

local function onPlayerAdded(player: Player)
	if playerConnections[player] then
		return
	end
	playerConnections[player] = {
		player.CharacterAdded:Connect(function(character)
			trackCharacter(player, character)
		end),
		player.CharacterRemoving:Connect(function(character)
			local characterState = characterStates[player]
			if characterState and characterState.character == character then
				untrackCharacter(player)
			end
		end),
	}
	if player.Character then
		trackCharacter(player, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	untrackCharacter(player)
	local connections = playerConnections[player]
	if connections then
		playerConnections[player] = nil
		disconnectAll(connections)
	end
end

-- Loads the sound before the first slide and reports a wrong id or a missing permission.
local function preloadDragSound()
	local sound = createDragSound()
	ContentProvider:PreloadAsync({ sound }, function(_contentId: string, status: Enum.AssetFetchStatus)
		if status ~= Enum.AssetFetchStatus.Success then
			warn(`[SlideSoundController] Could not load {SlideSoundConfig.SoundId} ({status.Name}); slides keep the footsteps`)
		end
	end)
	sound:Destroy()
end

function SlideSoundController.Start()
	if started then
		return
	end
	started = true

	if SlideSoundConfig.SoundId == "" then
		warn("[SlideSoundController] SlideSoundConfig.SoundId is empty; slides keep the footsteps")
		return
	end

	task.spawn(preloadDragSound)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return SlideSoundController
