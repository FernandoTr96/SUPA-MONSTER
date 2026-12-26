--!strict
-- Mutes one of a character's built-in sounds (e.g. "Running" footsteps, "Jumping") for one or
-- more reasons (e.g. "Dash", "Slide"). Client-only and cosmetic. A sound stays muted while any
-- reason is active, and gets its volume back when the last one ends, so two systems never fight
-- over the volume or restore each other's 0. Any system that silences a character sound must
-- use this module.
--
-- These sounds are objects that Roblox's RbxCharacterSounds script creates in every root part (a
-- Sound, or an AudioPlayer with SoundService.CharacterSoundsUseNewApi). That script decides when
-- they play but sets their volume only once, so they are muted through the volume and never
-- stopped. It can replace an object, so call SetMuted every frame while a reason is active: it
-- then mutes the new object too.

type CharacterSound = Sound | AudioPlayer

type SoundState = {
	reasons: { [string]: true },
	muted: CharacterSound?, -- The object muted right now
	originalVolume: number, -- Its volume before muting
}

type RootState = {
	sounds: { [string]: SoundState }, -- By sound name
	ancestryConnection: RBXScriptConnection,
}

local CharacterSoundMuter = {}

local states: { [BasePart]: RootState } = {}

local function restore(state: SoundState)
	local sound = state.muted
	if sound then
		sound.Volume = state.originalVolume
		state.muted = nil
	end
end

-- Mutes the current object. Records its volume only when it meets a new object, so a muted 0 is
-- never taken for the original volume.
local function apply(root: BasePart, soundName: string, state: SoundState)
	local found = root:FindFirstChild(soundName)
	if not found or found == state.muted then
		return
	end
	if found:IsA("Sound") or found:IsA("AudioPlayer") then
		restore(state)
		local sound = found :: CharacterSound
		state.muted = sound
		state.originalVolume = sound.Volume
		sound.Volume = 0
	end
end

local function forgetRoot(root: BasePart)
	local rootState = states[root]
	if rootState then
		states[root] = nil
		rootState.ancestryConnection:Disconnect()
		for _, soundState in rootState.sounds do
			restore(soundState)
		end
	end
end

-- Turns one reason on or off for one sound of this root part. Cheap to call every frame.
function CharacterSoundMuter.SetMuted(root: BasePart, soundName: string, reason: string, muted: boolean)
	local rootState = states[root]
	if muted then
		if not rootState then
			local newRootState: RootState = {
				sounds = {},
				-- Drop the entry when the character is removed, so nothing leaks.
				ancestryConnection = root.AncestryChanged:Connect(function(_, parent)
					if parent == nil then
						forgetRoot(root)
					end
				end),
			}
			states[root] = newRootState
			rootState = newRootState
		end
		local activeRootState = rootState :: RootState
		local soundState = activeRootState.sounds[soundName]
		if not soundState then
			local newSoundState: SoundState = { reasons = {}, muted = nil, originalVolume = 0 }
			activeRootState.sounds[soundName] = newSoundState
			soundState = newSoundState
		end
		local activeSoundState = soundState :: SoundState
		activeSoundState.reasons[reason] = true
		apply(root, soundName, activeSoundState)
		return
	end

	local soundState = rootState and rootState.sounds[soundName]
	if not rootState or not soundState or not soundState.reasons[reason] then
		return
	end
	soundState.reasons[reason] = nil
	if next(soundState.reasons) ~= nil then
		return
	end
	restore(soundState)
	rootState.sounds[soundName] = nil
	if next(rootState.sounds) == nil then
		forgetRoot(root)
	end
end

-- The volume the sound has when no reason mutes it: its recorded volume while muted, otherwise
-- its current volume. Nil when the root part has no such sound.
function CharacterSoundMuter.GetUnmutedVolume(root: BasePart, soundName: string): number?
	local rootState = states[root]
	local soundState = rootState and rootState.sounds[soundName]
	if soundState and soundState.muted and soundState.muted.Parent == root then
		return soundState.originalVolume
	end
	local found = root:FindFirstChild(soundName)
	if found and (found:IsA("Sound") or found:IsA("AudioPlayer")) then
		return (found :: CharacterSound).Volume
	end
	return nil
end

-- Turns one reason off for one sound of every root part, e.g. when a controller stops.
function CharacterSoundMuter.ClearReason(soundName: string, reason: string)
	local roots = {}
	for root, rootState in states do
		local soundState = rootState.sounds[soundName]
		if soundState and soundState.reasons[reason] then
			table.insert(roots, root)
		end
	end
	for _, root in roots do
		CharacterSoundMuter.SetMuted(root, soundName, reason, false)
	end
end

return CharacterSoundMuter
