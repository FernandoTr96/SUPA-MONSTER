--!strict
-- Gives every player character its custom movement abilities.
-- The abilities themselves run in the Character Controller Library, on both client and server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AvatarAbilities = require("@rbx/AvatarAbilities")

local ABILITY_MANAGER_TIMEOUT = 10

local Abilities = ReplicatedStorage.Shared.Abilities
local SURVIVOR_ABILITIES = {
	Abilities.Dash,
}

local MovementService = {}

local function onCharacterAdded(character: Model)
	local abilityManager = AvatarAbilities.waitForAbilityManager(character, ABILITY_MANAGER_TIMEOUT)
	if not abilityManager then
		-- A character removed while we waited is normal; a live one without a manager is not.
		if character.Parent then
			warn(string.format("[MovementService] No ability manager for %s: custom moves are off", character.Name))
		end
		return
	end

	for _, ability in SURVIVOR_ABILITIES do
		abilityManager:AddAbility(ability)
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
end

function MovementService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return MovementService
