--!strict
-- Changes the expression of every monkey, player or bot, at random as time passes. Chosen here so
-- that everyone sees the same face; FaceController draws it on each client.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonkeyFaceConfig = require(ReplicatedStorage.Shared.Config.MonkeyFaceConfig)
local MonkeySkinConfig = require(ReplicatedStorage.Shared.Config.MonkeySkinConfig)

type Expression = MonkeyFaceConfig.Expression

local FaceService = {}

local started = false
local random = Random.new()

-- Weighted, and never the current one.
local function pickNext(current: Expression): Expression
	local total = 0
	for expression, weight in MonkeyFaceConfig.Weights do
		if expression ~= current then
			total += weight
		end
	end
	local roll = random:NextNumber(0, total)
	for expression, weight in MonkeyFaceConfig.Weights do
		if expression ~= current then
			roll -= weight
			if roll <= 0 then
				return expression
			end
		end
	end
	return MonkeyFaceConfig.DefaultExpression
end

-- Runs until the character is gone.
local function runFace(skin: Instance)
	local hold = MonkeyFaceConfig.HoldTime
	local expression = MonkeyFaceConfig.DefaultExpression
	while skin:IsDescendantOf(workspace) do
		skin:SetAttribute(MonkeyFaceConfig.ExpressionAttribute, expression)
		task.wait(random:NextNumber(hold.Min, hold.Max))
		expression = pickNext(expression)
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
