--!strict
-- Teleports players between servers of this place, with limited retries. Used only by
-- MatchmakingService.
-- A teleport can fail in two ways: TeleportAsync throws, or it returns and TeleportInitFailed
-- fires later. In both cases the player stays on this server.

local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")

local MAX_ATTEMPTS = 3
-- Seconds to wait for the player to leave after TeleportAsync returns without a failure.
local LEAVE_TIMEOUT = 40
local POLL_INTERVAL = 0.25

-- Seconds before trying again. Results that are not here are final.
local RETRY_DELAYS: { [Enum.TeleportResult]: number } = {
	[Enum.TeleportResult.Failure] = 2,
	-- The reserved server was shutting down. The next teleport starts a new one with the same id.
	[Enum.TeleportResult.GameEnded] = 2,
	[Enum.TeleportResult.Flooded] = 15,
}

-- Left: the player is no longer here, by teleport or by quitting. TimedOut: no failure was
-- reported, so the player could still leave later.
export type Outcome = "Left" | "Full" | "Failed" | "TimedOut"

local MatchmakingTeleporter = {}

local started = false
-- Failure reported for the player's current attempt.
local failures: { [Player]: Enum.TeleportResult } = {}

local function isHere(player: Player): boolean
	return player.Parent == Players
end

local function tryTeleport(players: { Player }, options: TeleportOptions): boolean
	for _, player in players do
		failures[player] = nil
	end
	local ok, message = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, players, options)
	end)
	if not ok then
		warn(`[Matchmaking] TeleportAsync failed: {message}`)
	end
	return ok
end

-- Waits for the attempt to end. Returns the failure, or nil with the outcome.
local function waitForResult(player: Player): (Enum.TeleportResult?, Outcome)
	local deadline = os.clock() + LEAVE_TIMEOUT
	while os.clock() < deadline do
		if not isHere(player) then
			return nil, "Left"
		end
		local failure = failures[player]
		if failure then
			return failure, "Failed"
		end
		task.wait(POLL_INTERVAL)
	end
	return nil, "TimedOut"
end

-- Follows one player's teleport to its end, retrying alone. attemptStarted: whether the first
-- TeleportAsync call returned without an error.
local function followPlayer(
	player: Player,
	attemptStarted: boolean,
	createOptions: () -> TeleportOptions,
	canRetry: (() -> boolean)?
): Outcome
	for attempt = 1, MAX_ATTEMPTS do
		local failure: Enum.TeleportResult? = Enum.TeleportResult.Failure
		if attemptStarted then
			local outcome: Outcome
			failure, outcome = waitForResult(player)
			if not failure then
				return outcome
			end
		end
		assert(failure)
		if failure == Enum.TeleportResult.GameFull then
			return "Full"
		end

		local retryDelay = RETRY_DELAYS[failure]
		if not retryDelay or attempt == MAX_ATTEMPTS then
			return "Failed"
		end
		task.wait(retryDelay)
		if not isHere(player) then
			return "Left"
		end
		if canRetry and not canRetry() then
			return "Failed"
		end
		if not isHere(player) then
			return "Left"
		end
		attemptStarted = tryTeleport({ player }, createOptions())
	end
	return "Failed"
end

-- Sends one player to a reserved server, creating it if needed. Yields until the end.
-- canRetry runs before each retry and can stop it.
function MatchmakingTeleporter.SendToMatch(player: Player, serverId: string, canRetry: () -> boolean): Outcome
	local function createOptions(): TeleportOptions
		local options = Instance.new("TeleportOptions")
		options.ReservedServerId = serverId
		return options
	end
	return followPlayer(player, tryTeleport({ player }, createOptions()), createOptions, canRetry)
end

-- Sends players to a public server of this place, together if possible. Does not wait for the
-- end: onFinished runs once per player.
function MatchmakingTeleporter.SendToLobby(players: { Player }, onFinished: (Player, Outcome) -> ())
	local function createOptions(): TeleportOptions
		local options = Instance.new("TeleportOptions")
		-- Otherwise a player who first joined through someone's private server could go back there.
		options.ForcePublicServer = true
		return options
	end
	local attemptStarted = tryTeleport(players, createOptions())
	for _, player in players do
		task.spawn(function()
			onFinished(player, followPlayer(player, attemptStarted, createOptions, nil))
		end)
	end
end

function MatchmakingTeleporter.Start()
	if started then
		return
	end
	started = true

	TeleportService.TeleportInitFailed:Connect(function(instance, teleportResult, errorMessage)
		local player = instance :: Player
		warn(`[Matchmaking] Teleport of {player.Name} failed ({teleportResult.Name}): {errorMessage}`)
		-- IsTeleporting means an earlier teleport is still on its way: keep waiting for that one.
		if teleportResult ~= Enum.TeleportResult.IsTeleporting and isHere(player) then
			failures[player] = teleportResult
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		failures[player] = nil
	end)
end

return MatchmakingTeleporter
