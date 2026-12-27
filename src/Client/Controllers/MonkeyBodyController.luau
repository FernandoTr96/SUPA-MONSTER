--!strict
-- Leaves the movement of dead bodies (MonkeyBodyService) to the server. They never touch a player,
-- so predicting them here would only cost time and corrections.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MonkeyBodyConfig = require(ReplicatedStorage.Shared.Config.MonkeyBodyConfig)

local MonkeyBodyController = {}

local started = false

local function onBodyAdded(body: Instance)
	local function leaveToServer(instance: Instance)
		if instance:IsA("BasePart") then
			RunService:SetPredictionMode(instance, Enum.PredictionMode.Off)
		end
	end
	body.DescendantAdded:Connect(leaveToServer)
	for _, instance in body:GetDescendants() do
		leaveToServer(instance)
	end
end

function MonkeyBodyController.Start()
	if started then
		return
	end
	started = true
	CollectionService:GetInstanceAddedSignal(MonkeyBodyConfig.Tag):Connect(onBodyAdded)
	for _, body in CollectionService:GetTagged(MonkeyBodyConfig.Tag) do
		onBodyAdded(body)
	end
end

return MonkeyBodyController
