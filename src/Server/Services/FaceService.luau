--!strict
-- Changes the expression of every monkey, player or bot, at random as time passes, mostly to
-- fear while a monster is close. Chosen here so that everyone sees the same face; FaceController
-- draws it on each client.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonkeyFaceConfig = require(ReplicatedStorage.Shared.Config.MonkeyFaceConfig)
local MonkeySkinConfig = require(ReplicatedStorage.Shared.Config.MonkeySkinConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)

type Expression = MonkeyFaceConfig.Expression

local FaceService = {}

local started = false
local random = Random.new()

-- Weighted. excluded: an expression that cannot come up.
local function pick(weights: { [Expression]: number }, excluded: Expression?): Expression
	local total = 0
	for expression, weight in weights do
		if expression ~= excluded then
			total += weight
		end
	end
	local roll = random:NextNumber(0, total)
	for expression, weight in weights do
		if expression ~= excluded then
			roll -= weight
			if roll <= 0 then
				return expression
			end
		end
	end
	return MonkeyFaceConfig.DefaultExpression
end

local function isMonsterWithin(skin: Instance, distance: number): boolean
	local character = skin.Parent
	if not character or not character:IsA("Model") then
		return false
	end
	local position = character:GetPivot().Position
	for _, monster in CollectionService:GetTagged(RoleConfig.MonsterTag) do
		if monster:IsA("Model") and (monster:GetPivot().Position - position).Magnitude <= distance then
			return true
		end
	end
	return false
end

-- Runs until the character is gone.
local function runFace(skin: Instance)
	local hold = MonkeyFaceConfig.HoldTime
	local near = MonkeyFaceConfig.NearMonster
	local expression = MonkeyFaceConfig.DefaultExpression
	local isNear = false
	while skin:IsDescendantOf(workspace) do
		skin:SetAttribute(MonkeyFaceConfig.ExpressionAttribute, expression)

		local changeAt = os.clock() + random:NextNumber(hold.Min, hold.Max)
		while os.clock() < changeAt and skin:IsDescendantOf(workspace) do
			task.wait(near.CheckInterval)
			local wasNear = isNear
			isNear = isMonsterWithin(skin, if wasNear then near.EndDistance else near.StartDistance)
			if isNear and not wasNear then
				break -- A monster has just arrived: react now
			end
		end
		expression = if isNear then pick(near.Weights) else pick(MonkeyFaceConfig.Weights, expression)
	end
end

function FaceService.Start()
	if started then
		return
	end
	started = true

	CollectionService:GetInstanceAddedSignal(MonkeySkinConfig.Tag):Connect(runFace)
	for _, skin in CollectionService:GetTagged(MonkeySkinConfig.Tag) do
		task.spawn(runFace, skin)
	end
end

return FaceService
