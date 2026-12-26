--!strict
-- Heavy footsteps for every monster, player or bot, heard by everyone nearby. Client-only and
-- cosmetic. It replaces Roblox's own footsteps on monsters. The server tags monster characters
-- (RoleService), and each client works out the steps from how far the monster has moved.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MonsterStepConfig = require(ReplicatedStorage.Shared.Config.MonsterStepConfig)
local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local CharacterSoundMuter = require(script.Parent.Parent.Utility.CharacterSoundMuter)

local MUTE_REASON = "MonsterSteps"
local FOOTSTEPS_NAME = "Running" -- Footsteps, set by RbxCharacterSounds
local ROOT_NAME = "HumanoidRootPart"
local GROUND_TOLERANCE = 1.5 -- Studs under the feet that still count as standing

type Steps = {
	Root: BasePart,
	Sounds: { Sound }, -- One per layer
	Volume: number, -- Of the last step
	SinceStep: number, -- Seconds since the last step
	Distance: number, -- Since the last step
	AirTime: number,
}

local MonsterStepsController = {}

local started = false
local random = Random.new()
local stepsByCharacter: { [Instance]: Steps } = {}

local function createSound(layer: typeof(MonsterStepConfig.Layers[1]), root: BasePart): Sound
	local sound = Instance.new("Sound")
	sound.Name = "MonsterStep"
	sound.SoundId = layer.SoundId
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = MonsterStepConfig.FullVolumeDistance
	sound.RollOffMaxDistance = MonsterStepConfig.MaxDistance

	local equalizer = Instance.new("EqualizerSoundEffect")
	equalizer.LowGain = layer.LowGain
	equalizer.MidGain = layer.MidGain
	equalizer.HighGain = layer.HighGain
	equalizer.Parent = sound
	sound.Parent = root
	return sound
end

local function createSteps(root: BasePart): Steps
	local sounds = {}
	for _, layer in MonsterStepConfig.Layers do
		table.insert(sounds, createSound(layer, root))
	end
	return { Root = root, Sounds = sounds, Volume = 0, SinceStep = math.huge, Distance = 0, AirTime = 0 }
end

-- The source sounds are long, so each step is faded out and stopped here.
local function fadeStep(steps: Steps, deltaTime: number)
	steps.SinceStep += deltaTime
	local timeLeft = MonsterStepConfig.StepLength - steps.SinceStep
	local fade = math.clamp(timeLeft / MonsterStepConfig.FadeTime, 0, 1)
	for index, sound in steps.Sounds do
		if sound.Playing then
			sound.Volume = MonsterStepConfig.Layers[index].Volume * steps.Volume * fade
			if timeLeft <= 0 then
				sound:Stop()
			end
		end
	end
end

local function playStep(steps: Steps, volume: number)
	if steps.SinceStep < MonsterStepConfig.MinInterval then
		return
	end
	local pitch = 1 + random:NextNumber(-MonsterStepConfig.PitchVariation, MonsterStepConfig.PitchVariation)
	for index, sound in steps.Sounds do
		local layer = MonsterStepConfig.Layers[index]
		sound.PlaybackSpeed = layer.PlaybackSpeed * pitch
		sound.Volume = layer.Volume * volume
		sound.TimePosition = 0
		sound:Play()
	end
	steps.Volume = volume
	steps.SinceStep = 0
	steps.Distance = 0
end

-- A ray instead of the character's own state: it works the same for you, other players and bots.
local function isOnGround(character: Instance, humanoid: Humanoid, root: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	params.CollisionGroup = MovementConfig.Collision.PlayerGroup
	local reach = root.Size.Y / 2 + humanoid.HipHeight + GROUND_TOLERANCE
	return workspace:Raycast(root.Position, -Vector3.yAxis * reach, params) ~= nil
end

local function updateMonster(character: Instance, deltaTime: number)
	-- First, so a step also ends if the monster dies or jumps.
	local current = stepsByCharacter[character]
	if current then
		fadeStep(current, deltaTime)
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild(ROOT_NAME)
	if not humanoid or not root or not root:IsA("BasePart") or humanoid.Health <= 0 then
		return
	end
	local steps = stepsByCharacter[character]
	if not steps or steps.Root ~= root then
		steps = createSteps(root)
		stepsByCharacter[character] = steps
	end
	CharacterSoundMuter.SetMuted(root, FOOTSTEPS_NAME, MUTE_REASON, true)

	local ownVolume = if character == Players.LocalPlayer.Character then MonsterStepConfig.OwnVolume else 1
	if not isOnGround(character, humanoid, root) then
		steps.AirTime += deltaTime
		return
	end
	if steps.AirTime >= MonsterStepConfig.MinAirTime then
		playStep(steps, MonsterStepConfig.LandingVolume * ownVolume)
	end
	steps.AirTime = 0

	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	if speed < MonsterStepConfig.MinSpeed then
		-- The first step after standing still comes soon.
		steps.Distance = MonsterStepConfig.StrideLength / 2
		return
	end
	steps.Distance += speed * deltaTime
	if steps.Distance >= MonsterStepConfig.StrideLength then
		local effort = math.clamp(speed / MonsterStepConfig.FullVolumeSpeed, 0, 1)
		local volume = MonsterStepConfig.WalkVolume + (1 - MonsterStepConfig.WalkVolume) * effort
		playStep(steps, volume * ownVolume)
	end
end

function MonsterStepsController.Start()
	if started then
		return
	end
	started = true
	-- The sounds live in the root part and go away with it.
	CollectionService:GetInstanceRemovedSignal(RoleConfig.MonsterTag):Connect(function(character)
		stepsByCharacter[character] = nil
	end)
	RunService.RenderStepped:Connect(function(deltaTime)
		for _, character in CollectionService:GetTagged(RoleConfig.MonsterTag) do
			if character:IsDescendantOf(workspace) then
				updateMonster(character, deltaTime)
			end
		end
	end)
end

return MonsterStepsController
