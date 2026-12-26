--!strict
-- Runs the match: waiting, map vote, timed play and results. The only writer of MatchState.
-- STUB: built in feature/match-flow.

local MatchService = {}

-- Must run before MatchmakingService.Start, to register its room callbacks in time.
function MatchService.Start() end

return MatchService
