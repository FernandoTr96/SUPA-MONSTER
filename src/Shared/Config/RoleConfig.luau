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
		Reach = 5.5, -- The larger body keeps its center farther from the wall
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

	-- CollectionService tag of every monster character, player or bot.
	MonsterTag = "Monster",
	-- CollectionService tag of the bots that count as survivors. Players are known by their role.
	SurvivorBotTag = "SurvivorBot",
	-- CollectionService tag of every character in a monster's hand. Written by GrabService.
	HeldTag = "Held",

	-- Size of the monster: about 13 studs tall, against 5 for a player. Its look is in
	-- MonsterSkinConfig.
	MonsterBody = table.freeze({
		HeightScale = 2.6, -- 1 is a normal body
		WidthScale = 2.2,
		DepthScale = 2.2,
		HeadScale = 2.1,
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
