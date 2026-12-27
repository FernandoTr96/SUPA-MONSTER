--!strict
-- Values of the developer test tools. Clients can read this, so it holds nothing secret: who is a
-- developer is decided in DevService, on the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)

-- Random: the monster is picked among all players and bots, as in a real match.
export type RoleChoice = RoleConfig.Role | "Random"

-- What a developer chose for a test match.
export type DevSetup = {
	OwnerId: number, -- User id of the developer who started it, the only one who controls it
	Role: RoleChoice,
	MapId: string,
	BotCount: number,
}

return table.freeze({
	MaxBots = 8,
	DefaultBots = 3,

	-- Center of the spot on the lobby's floor, counted from LobbyConfig.Position: by the +X wall.
	-- It faces the middle of the room.
	SpotOffset = Vector3.new(50, 0, 10),

	StillBot = table.freeze({
		BringDistance = 8, -- Studs in front of the developer
	}),

	Bot = table.freeze({
		ThinkInterval = 0.4, -- Seconds between two decisions of a bot
		FleeDistance = 70, -- A survivor bot runs from a monster this close
		FleeStep = 45, -- How far away it tries to get each time
		WanderDistance = 60,
		ArriveDistance = 5, -- Close enough to a point of the path to go for the next one
		StuckTime = 1.5, -- Seconds without getting closer before it looks for another way
		JumpHeight = 10,
		-- The monster bot grabs survivors and throws them. Turn it off to be chased only.
		Grab = table.freeze({
			Enabled = true,
			HoldTime = 5, -- Seconds
			Throws = true, -- false: it only lets go
			ThrowCharge = NumberRange.new(0, 1), -- Picked at random. The highest ones kill
			RestTime = 5, -- Seconds after letting go before it grabs again
			TryInterval = 0.2,
		}),
		-- Room each bot needs on its path. The monster does not fit where a survivor does.
		Agent = table.freeze({
			Survivor = table.freeze({ Radius = 2.5, Height = 6 }),
			Monster = table.freeze({ Radius = 4.5, Height = 14 }),
		}),
	}),
})
