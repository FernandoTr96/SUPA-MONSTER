--!strict
-- Central, read-only settings shared by server and client.
-- Everything here is visible to clients: never put secrets in this module.

return table.freeze({
	Name = "SUPA MONSTER",
	Version = "0.0.1",

	-- Supported server size. The lobby and the matches share one place, so this is the size of a
	-- lobby server; matches are limited to MatchConfig.MaxPlayers. The real limit is set in the experience's settings;
	-- the server warns at startup if that limit falls outside this range.
	ServerSize = table.freeze({
		Min = 12,
		Max = 30,
	}),
})
