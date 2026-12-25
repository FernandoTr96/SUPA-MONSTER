--!strict
-- Built-in abilities every character starts with. The Character Controller Library looks for
-- this module by name in ReplicatedStorage, so do not rename or move it.
-- The library's grab, hold and throw abilities are left out: SUPA MONSTER does not use them, and
-- they take over the Q, E, F, G and left mouse inputs.

local AvatarAbilities = require("@rbx/AvatarAbilities")

local Ability = AvatarAbilities.Identifiers.Ability

local abilities = table.clone(AvatarAbilities.Presets.Abilities.HumanoidParity)
table.insert(abilities, Ability.Sprinting)
table.insert(abilities, Ability.Crouching)

return {
	Abilities = abilities,
}
