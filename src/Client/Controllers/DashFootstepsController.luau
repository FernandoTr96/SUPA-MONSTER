--!strict
-- Silences footsteps while a character dashes. Client-only and cosmetic: it reads the IsDashing
-- attribute the simulation writes for every character and never changes movement.
-- It runs for every player, so other players' dashes are silent too.
--
-- The state is read once per rendered frame, after any rollback of the simulation, so a
-- prediction correction can at most shorten or lengthen the silence by a frame.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CharacterSoundsConfig = require(ReplicatedStorage.Shared.Config.CharacterSoundsConfig)
local CharacterSoundMuter = require(script.Parent.Parent.Utility.CharacterSoundMuter)
local MovementState = require(ReplicatedStorage.Shared.Simulation.MovementState)

local MUTE_REASON = "Dash"
local FOOTSTEPS_NAME = "Running" -- Footsteps, set by RbxCharacterSounds
local DASHING_ATTRIBUTE = "IsDashing" -- Written by the Dash simulation module. Read only.
local ROOT_NAME = "HumanoidRootPart"

local Config = CharacterSoundsConfig.DashFootsteps

local DashFootstepsController = {}

local started = false
local renderConnection: RBXScriptConnection? = nil
local clock = 0
-- Roots whose footsteps are muted, and the clock time until which they stay muted.
local mutedUntil: { [BasePart]: number } = {}

local function isDashing(character: Model, root: BasePart): boolean
	if MovementState.Get(root, DASHING_ATTRIBUTE) ~= true then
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
		if character and found and found:IsA("BasePart") and isDashing(character, found) then
			mutedUntil[found] = clock + Config.TailTime
		end
	end

	for root, untilTime in mutedUntil do
		-- A root that left the game is forgotten by CharacterSoundMuter on its own.
		if clock < untilTime and root.Parent ~= nil then
			CharacterSoundMuter.SetMuted(root, FOOTSTEPS_NAME, MUTE_REASON, true)
		else
			mutedUntil[root] = nil
			CharacterSoundMuter.SetMuted(root, FOOTSTEPS_NAME, MUTE_REASON, false)
		end
	end
end

function DashFootstepsController.Start()
	if started or not Config.Enabled then
		return
	end
	started = true
	renderConnection = RunService.RenderStepped:Connect(onRenderStepped)
end

function DashFootstepsController.Stop()
	if not started then
		return
	end
	started = false
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end
	table.clear(mutedUntil)
	CharacterSoundMuter.ClearReason(FOOTSTEPS_NAME, MUTE_REASON)
end

return DashFootstepsController
