--!strict
-- The one entry point for gameplay that runs under Server Authority. The server decides the
-- result and each client predicts it, so both sides call Start() and run the same steps.
-- Mechanics live in the group modules listed in GROUPS, never here.
-- Rules for code in this folder: https://create.roblox.com/docs/projects/server-authority

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CONTEXT_NAME = "GameplayContext"

-- Group modules, in the order they run each step.
local GROUPS: { any } = {
	require(script.PlayerMovement),
	require(script.Carry), -- PlayerMovement stands aside for a held player
	require(script.Thrown), -- And for a thrown one
}

local Simulation = {}

-- One InputContext per player holds every group's actions. It must be under the Player: that
-- is how the engine sends the input to the server and replays it. Server only.
local function ensureInputContext(player: Player)
	if player:FindFirstChild(CONTEXT_NAME) then
		return
	end

	local context = Instance.new("InputContext")
	context.Name = CONTEXT_NAME
	for _, group in GROUPS do
		for _, spec in group.Actions or {} do
			local action = Instance.new("InputAction")
			action.Name = spec.Name
			action.Type = spec.Type
			for _, key in spec.Keys do
				local binding = Instance.new("InputBinding")
				binding.KeyCode = key
				binding.Parent = action
			end
			if spec.IsScripted then
				-- Fired by a client script, with a value that no key can give.
				local binding = Instance.new("InputBinding")
				binding.Type = Enum.InputBindingType.Scriptable
				binding.Parent = action
			end
			action.Parent = context
		end
	end
	context.Parent = player
end

local function checkActionNames()
	local seen = {}
	for _, group in GROUPS do
		for _, spec in group.Actions or {} do
			assert(not seen[spec.Name], `Two groups declare the action {spec.Name}`)
			seen[spec.Name] = true
		end
	end
end

local function simulate(deltaTime: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local context = player:FindFirstChild(CONTEXT_NAME)
		if not root or not humanoid or not context then
			continue -- Not ready yet. Never wait inside the simulation.
		end
		-- A client only simulates what it predicts, usually its own character.
		if RunService:GetPredictionStatus(root) == Enum.PredictionStatus.None then
			continue
		end
		for _, group in GROUPS do
			if group.SimulatePlayer then
				group.SimulatePlayer(player, humanoid, root, context, deltaTime)
			end
		end
	end
end

function Simulation.Start()
	checkActionNames()
	if RunService:IsServer() then
		Players.PlayerAdded:Connect(ensureInputContext)
		for _, player in Players:GetPlayers() do
			ensureInputContext(player)
		end
	end
	RunService:BindToSimulation(simulate, Enum.StepFrequency.Hz60)
end

return Simulation
