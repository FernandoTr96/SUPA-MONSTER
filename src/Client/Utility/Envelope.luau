--!strict
-- Attack-hold-release envelope for short visual effects. Pure math, no state.

local Envelope = {}

local function smoothstep(alpha: number): number
	return alpha * alpha * (3 - 2 * alpha)
end

-- Strength from 0 to 1, `elapsed` seconds after the effect started: eases up over attackTime,
-- stays at 1 for holdTime, eases down over releaseTime, then 0. Negative or infinite elapsed
-- (no effect started yet) gives 0.
function Envelope.AttackHoldRelease(elapsed: number, attackTime: number, holdTime: number, releaseTime: number): number
	if elapsed < 0 or elapsed ~= elapsed then
		return 0
	end
	if elapsed < attackTime then
		return smoothstep(elapsed / attackTime)
	end
	elapsed -= attackTime
	if elapsed < holdTime then
		return 1
	end
	elapsed -= holdTime
	if elapsed < releaseTime then
		return 1 - smoothstep(elapsed / releaseTime)
	end
	return 0
end

-- Total length of the envelope, in seconds.
function Envelope.Duration(attackTime: number, holdTime: number, releaseTime: number): number
	return attackTime + holdTime + releaseTime
end

return Envelope
