--!strict
-- Sets up player characters outside the simulation: jump takeoff speed and collision groups.
-- Movement itself runs in ReplicatedStorage.Shared.Simulation.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)

local DEFAULT_COLLISION_GROUP = "Default"

local CharacterService = {}

local descendantConnections: { [Player]: RBXScriptConnection } = {}

-- Takeoff speed that reaches Jump.Height under Jump.RiseGravity: v = sqrt(2 * g * h).
local function getJumpPower(): number
	local jump = MovementConfig.Jump
	return math.sqrt(2 * jump.RiseGravity * jump.Height)
end

local function ensureCollisionGroup(name: string)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end

local function setUpCollisionGroups()
	local collision = MovementConfig.Collision
	ensureCollisionGroup(collision.PlayerGroup)
	ensureCollisionGroup(collision.PassThroughGroup)
	-- Bumping into other players' characters, which the client does not predict, causes
	-- corrections that shake the camera. Survivors pass through each other.
	PhysicsService:CollisionGroupSetCollidable(collision.PlayerGroup, collision.PlayerGroup, false)
	PhysicsService:CollisionGroupSetCollidable(collision.PlayerGroup, collision.PassThroughGroup, false)
end

-- Parts that something else already put in a group, such as the movement library, are left alone.
local function assignPart(instance: Instance)
	if instance:IsA("BasePart") and instance.CollisionGroup == DEFAULT_COLLISION_GROUP then
		instance.CollisionGroup = MovementConfig.Collision.PlayerGroup
	end
end

local function onCharacterAdded(player: Player, character: Model)
	local previous = descendantConnections[player]
	if previous then
		previous:Disconnect()
	end
	for _, descendant in character:GetDescendants() do
		assignPart(descendant)
	end
	-- Accessories and body parts can arrive after CharacterAdded.
	descendantConnections[player] = character.DescendantAdded:Connect(assignPart)
end

local function onCharacterRemoving(player: Player)
	local connection = descendantConnections[player]
	if connection then
		connection:Disconnect()
		descendantConnections[player] = nil
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	player.CharacterRemoving:Connect(function()
		onCharacterRemoving(player)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

function CharacterService.Start()
	-- New characters copy these. The movement library's Jumping ability starts from them.
	StarterPlayer.CharacterUseJumpPower = true
	StarterPlayer.CharacterJumpPower = getJumpPower()

	setUpCollisionGroups()

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onCharacterRemoving)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return CharacterService
