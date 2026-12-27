--!strict
-- Who a monster can grab from where it stands. GrabService decides with it on the server;
-- GrabPromptController uses the same rules on the client, only to show the key. No state of its own.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GrabConfig = require(ReplicatedStorage.Shared.Config.GrabConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local Carry = require(ReplicatedStorage.Shared.Simulation.Carry)

local FLAT = Vector3.new(1, 0, 1)

export type Body = {
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Player: Player?, -- nil for a bot
}

local GrabTargeting = {}

function GrabTargeting.GetLivingBody(model: Model?): Body?
	if not model or not model:IsDescendantOf(workspace) then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil
	end
	return { Model = model, Humanoid = humanoid, Root = root, Player = Players:GetPlayerFromCharacter(model) }
end

-- A player has the role; a bot has the tag.
function GrabTargeting.HasRole(body: Body, role: RoleConfig.Role): boolean
	if body.Player then
		return RoleConfig.GetRole(body.Player) == role
	end
	local tag = if role == "Monster" then RoleConfig.MonsterTag else RoleConfig.SurvivorBotTag
	return CollectionService:HasTag(body.Model, tag)
end

-- How good a target is, lower is better, or nil if it cannot be reached.
local function getScore(carrier: Body, victim: Body): number?
	local reach = GrabConfig.Reach
	local offset = victim.Root.Position - carrier.Root.Position
	local flat = offset * FLAT
	local distance = flat.Magnitude
	if distance > reach.Distance or math.abs(offset.Y) > reach.Height then
		return nil
	end

	local look = carrier.Root.CFrame.LookVector * FLAT
	local facing = if distance > 0 and look.Magnitude > 0 then look.Unit:Dot(flat.Unit) else 1
	if distance > reach.TouchingDistance and facing < math.cos(math.rad(reach.MaxAngle)) then
		return nil
	end

	local eyes = carrier.Root.Position + Vector3.yAxis * carrier.Root.Size.Y * reach.EyeHeight
	local params = Carry.MakeRaycastParams({ carrier.Model, victim.Model })
	if workspace:Raycast(eyes, victim.Root.Position - eyes, params) then
		return nil -- A wall in between
	end
	return distance * (2 - facing) -- Close, and where the monster looks
end

-- The best living survivor within reach, or nil. isAvailable leaves out those who cannot be grabbed
-- now, such as the ones already held.
function GrabTargeting.FindVictim(carrier: Body, isAvailable: (Model) -> boolean): Body?
	local candidates: { Instance } = CollectionService:GetTagged(RoleConfig.SurvivorBotTag)
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(candidates, player.Character)
		end
	end

	local best: Body? = nil
	local bestScore = math.huge
	for _, candidate in candidates do
		local body = if candidate:IsA("Model") then GrabTargeting.GetLivingBody(candidate) else nil
		if not body or not GrabTargeting.HasRole(body, "Survivor") or not isAvailable(body.Model) then
			continue
		end
		local score = getScore(carrier, body)
		if score and score < bestScore then
			best, bestScore = body, score
		end
	end
	return best
end

return GrabTargeting
