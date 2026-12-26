--!strict
-- Checks shared by every client request: how often it comes and the type of its arguments.
-- Whether the request makes sense right now is up to the service that receives it.

local Players = game:GetService("Players")

export type RequestGuard = {
	Allow: (self: RequestGuard, player: Player) -> boolean,
}

local RequestGuard = {}

-- One guard per kind of request. minInterval: shortest time in seconds between two accepted
-- requests from one player.
function RequestGuard.new(minInterval: number): RequestGuard
	local lastAccepted: { [Player]: number } = {}

	Players.PlayerRemoving:Connect(function(player)
		lastAccepted[player] = nil
	end)

	local guard = {}

	function guard.Allow(_self: RequestGuard, player: Player): boolean
		-- A request can still arrive while its player is leaving.
		if player.Parent ~= Players then
			return false
		end
		local now = os.clock()
		local last = lastAccepted[player]
		if last and now - last < minInterval then
			return false
		end
		lastAccepted[player] = now
		return true
	end

	return guard
end

-- The value as a string of at most maxLength bytes, or nil if it is anything else.
function RequestGuard.ReadString(value: unknown, maxLength: number): string?
	if type(value) == "string" and #value <= maxLength then
		return value
	end
	return nil
end

return RequestGuard
