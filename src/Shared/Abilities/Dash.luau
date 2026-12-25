--!strict
-- Short forward burst on the ground, followed by a cooldown.
-- Callbacks run in the client prediction and on the server: keep them deterministic and never yield.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AvatarAbilities = require("@rbx/AvatarAbilities")
local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)

local Rule = AvatarAbilities.Rule
local Sensor = AvatarAbilities.Identifiers.Sensor

local ACTION_SLOT = 6 -- Q, gamepad Y, touch button 6

local Dash: AvatarAbilities.AbilityDefinition = {
	Name = "Dash",
	Labels = { "Dashing" },
	StartsWhen = Rule.All(Sensor.Ground, Rule.Not("DashCooldown")),
	RunsWhile = "DashWindow",
	Input = {
		InputName = "Dash",
		Mode = "Press",
		ActionSlot = ACTION_SLOT,
	},
	TimedLabels = {
		OnStart = { DashWindow = MovementConfig.Dash.Duration },
		OnStop = { DashCooldown = MovementConfig.Dash.Cooldown },
	},
}

function Dash.OnStart(managerCtx: AvatarAbilities.ManagerContext, _abilityCtx: AvatarAbilities.AbilityContext)
	local rootPart = managerCtx.AbilityOwner.PrimaryPart
	if rootPart then
		rootPart:ApplyImpulse(managerCtx.RootLookVector * MovementConfig.Dash.Impulse * rootPart.AssemblyMass)
	end
end

return Dash
