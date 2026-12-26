--!strict
-- Survivor and monster: how each one moves and looks. The survivor uses MovementConfig as it is;
-- the monster changes only the values listed here. Units as in MovementConfig.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)

export type Role = "Survivor" | "Monster"
export type Movement = typeof(MovementConfig)

-- On the Player, written by RoleService. A player without it is a survivor.
local ROLE_ATTRIBUTE = "Role"

-- Faster than a sprinting survivor in a straight line, slower in corners and on walls. It has no
-- dash and no slide: those are how survivors get away.
local MONSTER_MOVEMENT: { [string]: { [string]: any } } = {
	Ground = {
		WalkSpeed = 32,
		SprintSpeed = 48,
		AccelerationTime = 0.3,
		DecelerationTime = 0.35,
	},
	Steering = { TurnRate = 200, TurnSpeedLoss = 0.35 },
	Climb = {
		Speed = 12,
		EndSpeed = 8,
		MaxTime = 1.6,
		Reach = 4.5, -- The larger body keeps its center farther from the wall
	},
	Slide = { Enabled = false },
	Dash = { Enabled = false },
}

-- A copy of the base values with some of them replaced. A misspelled name is an error.
local function override(base: any, changes: { [string]: { [string]: any } }): any
	local result = table.clone(base)
	for sectionName, values in changes do
		assert(base[sectionName], `MovementConfig has no section {sectionName}`)
		local section = table.clone(base[sectionName])
		for name, value in values do
			assert(section[name] ~= nil, `MovementConfig.{sectionName} has no value {name}`)
			section[name] = value
		end
		result[sectionName] = table.freeze(section)
	end
	return table.freeze(result)
end

local movementByRole: { [Role]: Movement } = {
	Survivor = MovementConfig,
	Monster = override(MovementConfig, MONSTER_MOVEMENT),
}

local RoleConfig = {
	RoleAttribute = ROLE_ATTRIBUTE,

	-- Temporary look of the monster, until it has its own model.
	MonsterBody = table.freeze({
		Scale = 1.5, -- 1 keeps the normal size
		Color = Color3.fromRGB(24, 18, 18),
	}),
}

function RoleConfig.IsRole(value: unknown): boolean
	return value == "Survivor" or value == "Monster"
end

function RoleConfig.GetRole(player: Player): Role
	return if player:GetAttribute(ROLE_ATTRIBUTE) == "Monster" then "Monster" else "Survivor"
end

function RoleConfig.GetMovement(role: Role): Movement
	return movementByRole[role]
end

return table.freeze(RoleConfig)
