--!strict
-- Shared by the breathing and the heartbeat, so both go silent and come back together.
-- Client-only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonsterProximityConfig = require(ReplicatedStorage.Shared.Config.MonsterProximityConfig)

local MonsterProximity = {}

-- Monsters that got next to the player and are not far enough again. Forgets those that are gone.
local silenced: { [Instance]: true } = setmetatable({}, { __mode = "k" }) :: any

-- How much of the sound is left at this distance: 1 is all of it, 0 is silence.
function MonsterProximity.GetPresence(monster: Instance, distance: number): number
	local config = MonsterProximityConfig
	if distance <= config.SilentDistance then
		silenced[monster] = true
	elseif distance >= config.ReturnDistance then
		silenced[monster] = nil
	end
	if silenced[monster] then
		return 0
	end
	return math.clamp((distance - config.SilentDistance) / (config.FullDistance - config.SilentDistance), 0, 1)
end

return MonsterProximity
