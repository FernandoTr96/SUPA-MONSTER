--!strict
-- The one place where a hard hit from outside becomes damage to a monkey. ThrowService calls it once
-- per impact, on the server and outside the simulation. It uses plain Humanoid health.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ThrowConfig = require(ReplicatedStorage.Shared.Config.ThrowConfig)

local MonkeyImpact = {}

-- victim: the monkey's character, player or bot. position: where it was hit, in the world.
-- velocity: the way the monkey was moving toward what it hit. The length is how hard it hit, in studs
-- per second: a glancing hit counts less than the full speed.
-- attacker: the player who caused it, or nil for a bot.
function MonkeyImpact.Apply(victim: Model, _position: Vector3, velocity: Vector3, _attacker: Player?)
	local humanoid = victim:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local config = ThrowConfig.Damage
	local strength = (velocity.Magnitude - config.MinSpeed) / (config.FatalSpeed - config.MinSpeed)
	if strength > 0 then
		humanoid:TakeDamage(humanoid.MaxHealth * math.min(strength, 1))
	end
end

return MonkeyImpact
