--!strict
-- Two-bone arm: where the elbow goes for a hand to reach a point. Pure math, client-only.

local REACH_MARGIN = 0.999 -- Keeps the arm a hair short of straight, so the elbow stays stable
local MIN_LENGTH = 1e-3

local ArmSolver = {}

-- Returns the elbow, and the hand moved to the nearest reachable point.
function ArmSolver.Solve(shoulder: Vector3, hand: Vector3, elbowHint: Vector3, upperLength: number, foreLength: number): (Vector3, Vector3)
	local toHand = hand - shoulder
	local direction = if toHand.Magnitude > MIN_LENGTH then toHand.Unit else -Vector3.zAxis

	local minReach = math.abs(upperLength - foreLength) + MIN_LENGTH
	local maxReach = (upperLength + foreLength) * REACH_MARGIN
	local distance = math.clamp(toHand.Magnitude, minReach, maxReach)
	local reachedHand = shoulder + direction * distance

	-- Law of cosines: how far along the shoulder-hand line the elbow sits, and how far off it.
	local along = (upperLength * upperLength - foreLength * foreLength + distance * distance) / (2 * distance)
	local offset = math.sqrt(math.max(upperLength * upperLength - along * along, 0))

	local pole = elbowHint - direction * elbowHint:Dot(direction)
	if pole.Magnitude < MIN_LENGTH then
		pole = direction:Cross(Vector3.xAxis)
	end
	return shoulder + direction * along + pole.Unit * offset, reachedHand
end

return ArmSolver
