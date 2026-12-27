--!strict
-- Shared by the breathing and the heartbeat, so both go silent and come back together. Survivors
-- measure to each monster; the monster measures to each monkey (MonkeyProximity). Client-only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonsterProximityConfig = require(ReplicatedStorage.Shared.Config.MonsterProximityConfig)

local MonsterProximity = {}

-- Characters that got next to the player and are not far enough again. Forgets those that are gone.
local silenced: { [Instance]: true } = setmetatable({}, { __mode = "k" }) :: any

-- How much of the sound is left at this distance: 1 is all of it, 0 is silence.
function MonsterProximity.GetPresence(character: Instance, distance: number): number
	local config = MonsterProximityConfig
	if distance <= config.SilentDistance then
		silenced[character] = true
	elseif distance >= config.ReturnDistance then
		silenced[character] = nil
	end
	if silenced[character] then
		return 0
	end
	return math.clamp((distance - config.SilentDistance) / (config.FullDistance - config.SilentDistance), 0, 1)
end

return MonsterProximity
