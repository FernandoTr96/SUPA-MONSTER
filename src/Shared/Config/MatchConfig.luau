--!strict
-- Tunable values for the lobby, rooms and match loop. Times are in seconds. Clients can read
-- everything here: the server never trusts a client's copy.

export type MapInfo = {
	Id: string, -- Name of the map's folder or model in ServerStorage.Maps, and its vote id
	DisplayName: string,
	PlaceholderColor: Color3, -- Floor color while the map has no real content
}

local Maps: { MapInfo } = {
	{ Id = "Map1", DisplayName = "Map 1", PlaceholderColor = Color3.fromRGB(74, 82, 78) },
	{ Id = "Map2", DisplayName = "Map 2", PlaceholderColor = Color3.fromRGB(92, 66, 58) },
	{ Id = "Map3", DisplayName = "Map 3", PlaceholderColor = Color3.fromRGB(62, 68, 92) },
}
for _, map in Maps do
	table.freeze(map)
end

-- Only for developer test matches, never in the vote. Loads Workspace.MovementTestArea.
local TestMap = table.freeze({
	Id = "TestArea",
	DisplayName = "Test area",
	PlaceholderColor = Color3.fromRGB(80, 80, 80),
}) :: any

return table.freeze({
	MinPlayers = 2, -- Players needed to start the waiting countdown
	MaxPlayers = 12, -- Most players in one match, public or private

	WaitingTime = 10, -- Countdown once there are enough players, so others can still arrive
	VotingTime = 20,
	PlayingTime = 480, -- Match time limit
	ResultsTime = 8,

	-- Studs between the monster and the survivors when they appear. A sprinting monster covers 48
	-- per second. Small maps get as close to it as they can.
	MonsterSpawnDistance = 80,

	Maps = table.freeze(Maps),
	TestMap = TestMap :: MapInfo,

	RoomCode = table.freeze({
		Length = 6,
		-- No 0/O or 1/I/L: they are easy to mix up when read aloud.
		Alphabet = "ABCDEFGHJKMNPQRSTUVWXYZ23456789",
	}),

	Requests = table.freeze({
		-- Shortest time between two requests of the same kind from one player.
		LobbyInterval = 1,
		VoteInterval = 0.25,
	}),

	-- Used only in Studio.
	Studio = table.freeze({
		-- One Studio server acts as the lobby and then as the match, without teleports. Leave it
		-- on: Studio does not give servers the id that tells a match from a lobby, so real
		-- teleports can only be tested in the published game.
		LocalMatch = true,
		MinPlayers = 1,
		PlayingTime = 60, -- Short, so the end of a match is quick to test
	}),
})
