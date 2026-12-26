--!strict
-- Silences footsteps while a character slides. Client-only and cosmetic: it reads the IsSliding
-- attribute the simulation writes for every character and never changes movement.
-- It runs for every player, so other players' slides have no footsteps either.
--
-- The sound that marks the start of a slide is the same one a dash plays. DashJumpSoundController
-- plays it, because it owns the character's jump sound.
--
-- The state is read once per rendered frame, after any rollback of the simulation, so a
-- prediction correction can at most shorten or lengthen the silence by a frame.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SlideSoundConfig = require(ReplicatedStorage.Shared.Config.SlideSoundConfig)
local CharacterSoundMuter = require(script.Parent.Parent.Utility.CharacterSoundMuter)
local MovementState = require(ReplicatedStorage.Shared.Simulation.MovementState)

local MUTE_REASON = "Slide"
local FOOTSTEPS_NAME = "Running" -- Footsteps, set by RbxCharacterSounds
local SLIDING_ATTRIBUTE = "IsSliding" -- Written by the Slide simulation module. Read only.
local ROOT_NAME = "HumanoidRootPart"

local SlideSoundController = {}

local started = false
local clock = 0
-- Roots whose footsteps are muted, and the clock time until which they stay muted.
local mutedUntil: { [BasePart]: number } = {}

local function isSliding(character: Model, root: BasePart): boolean
	if MovementState.Get(root, SLIDING_ATTRIBUTE) ~= true then
		return false
	end
	-- Do not depend on the simulation to clear the attribute of a dead character.
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function onRenderStepped(deltaTime: number)
	clock += deltaTime

	for _, player in Players:GetPlayers() do
		local character = player.Character
		local found = character and character:FindFirstChild(ROOT_NAME)
		if character and found and found:IsA("BasePart") and isSliding(character, found) then
			mutedUntil[found] = clock + SlideSoundConfig.FootstepsTailTime
		end
	end

	for root, untilTime in mutedUntil do
		-- A root that left the game is forgotten by CharacterSoundMuter on its own.
		if clock <= untilTime and root.Parent ~= nil then
			CharacterSoundMuter.SetMuted(root, FOOTSTEPS_NAME, MUTE_REASON, true)
		else
			mutedUntil[root] = nil
			CharacterSoundMuter.SetMuted(root, FOOTSTEPS_NAME, MUTE_REASON, false)
		end
	end
end

function SlideSoundController.Start()
	if started then
		return
	end
	started = true
	RunService.RenderStepped:Connect(onRenderStepped)
end

return SlideSoundController
