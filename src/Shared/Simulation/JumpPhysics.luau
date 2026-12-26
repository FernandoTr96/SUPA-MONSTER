--!strict
-- Pure jump math shared by the simulation and CharacterService. No state, no side effects.
-- The jump arc has three parts: a rise under RiseGravity, a short hang near the top under
-- ApexGravity while the vertical speed is within ApexSpeed, and a fall under FallGravity.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)

local JumpPhysics = {}

-- Gravity the player should feel at a given vertical speed while in the air.
function JumpPhysics.GetGravity(verticalSpeed: number): number
	local jump = MovementConfig.Jump
	if math.abs(verticalSpeed) <= jump.ApexSpeed then
		return jump.ApexGravity
	end
	return if verticalSpeed > 0 then jump.RiseGravity else jump.FallGravity
end

-- Takeoff speed that peaks at exactly Jump.Height with the arc above.
-- Rise from v0 to ApexSpeed under RiseGravity: (v0^2 - a^2) / (2 * gRise).
-- Rise from ApexSpeed to 0 under ApexGravity: a^2 / (2 * gApex).
-- Their sum is Height, so v0 = sqrt(2 * gRise * (Height - a^2 / (2 * gApex)) + a^2).
function JumpPhysics.GetTakeoffSpeed(): number
	local jump = MovementConfig.Jump
	local apexSpeed = jump.ApexSpeed
	local apexRise = apexSpeed * apexSpeed / (2 * jump.ApexGravity)
	assert(jump.Height > apexRise, "MovementConfig.Jump.Height must be above the apex hang height")
	return math.sqrt(2 * jump.RiseGravity * (jump.Height - apexRise) + apexSpeed * apexSpeed)
end

return JumpPhysics
