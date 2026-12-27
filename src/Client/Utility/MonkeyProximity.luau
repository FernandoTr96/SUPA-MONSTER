--!strict
-- For the player who is the monster: how near the monkeys are, so its own breathing and heartbeat
-- follow the same rules survivors hear (MonsterProximity). Client-only.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonkeySkinConfig = require(ReplicatedStorage.Shared.Config.MonkeySkinConfig)
local MonsterProximity = require(script.Parent.MonsterProximity)

local ROOT_NAME = "HumanoidRootPart"

local MonkeyProximity = {}

-- Distance from the monster to the nearest living monkey, player or bot (math.huge without any),
-- and how much of the sound is left: one monkey next to the monster is enough for silence.
function MonkeyProximity.Get(monsterPosition: Vector3): (number, number)
	local nearestDistance = math.huge
	local presence = 1
	-- Survivors and survivor bots all wear the monkey skin; the monster never does.
	for _, skin in CollectionService:GetTagged(MonkeySkinConfig.Tag) do
		local character = skin.Parent
		if not character or not character:IsDescendantOf(workspace) then
			continue
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild(ROOT_NAME)
		if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
			local distance = (root.Position - monsterPosition).Magnitude
			nearestDistance = math.min(nearestDistance, distance)
			presence = math.min(presence, MonsterProximity.GetPresence(character, distance))
		end
	end
	return nearestDistance, presence
end

return MonkeyProximity
