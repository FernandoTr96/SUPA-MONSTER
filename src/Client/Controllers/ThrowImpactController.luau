--!strict
-- What a thrown survivor, or a dead body, does to the place it hits: a thud, dust and a shake, and blood when the
-- impact is hard. Client-only and cosmetic. The server reports each impact (ThrowService, MonkeyBodyService); nothing
-- here decides damage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ThrowEffectsConfig = require(ReplicatedStorage.Shared.Config.ThrowEffectsConfig)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Carry = require(ReplicatedStorage.Shared.Simulation.Carry)
local CameraShakeController = require(script.Parent.CameraShakeController)

local EFFECT_LIFETIME = 4 -- Longer than any of the sounds and particles
-- Above this, a direction is too close to vertical to use Y as "up".
local VERTICAL_LIMIT = 0.95
local MIN_LENGTH = 1e-3

local ThrowImpactController = {}

local localPlayer = Players.LocalPlayer
local started = false
local random = Random.new()
local stains: { BasePart } = {} -- Oldest first

local function lookAlong(position: Vector3, direction: Vector3): CFrame
	local up = if math.abs(direction.Y) > VERTICAL_LIMIT then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAlong(position, direction, up)
end

local function makePart(name: string, size: Vector3, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function getStrength(speed: number): number
	local range = ThrowEffectsConfig.Strength
	return math.clamp((speed - range.MinSpeed) / (range.FullSpeed - range.MinSpeed), 0, 1)
end

local function playSounds(origin: BasePart, strength: number)
	local range = ThrowEffectsConfig.ImpactSoundRange
	for _, entry in ThrowEffectsConfig.ImpactSounds do
		if strength < entry.MinStrength then
			continue
		end
		local sound = Instance.new("Sound")
		sound.SoundId = entry.SoundId
		sound.Volume = entry.Volume * (range.SoftVolume + (1 - range.SoftVolume) * strength)
		sound.PlaybackSpeed = entry.Pitch * (1 + random:NextNumber(-range.PitchVariation, range.PitchVariation))
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = range.NearDistance
		sound.RollOffMaxDistance = range.FarDistance

		local equalizer = Instance.new("EqualizerSoundEffect")
		equalizer.LowGain = entry.LowGain
		equalizer.MidGain = 0
		equalizer.HighGain = entry.HighGain
		equalizer.Parent = sound
		sound.Parent = origin
		sound:Play()
	end
end

local function emitDust(origin: BasePart, strength: number)
	local config = ThrowEffectsConfig.Dust
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = config.Texture
	emitter.Color = ColorSequence.new(config.Color)
	emitter.Transparency = NumberSequence.new(config.Transparency, 1)
	emitter.Size = NumberSequence.new(config.Size * 0.4, config.Size)
	emitter.Lifetime = config.Lifetime
	emitter.Speed = config.Speed
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.SpreadAngle = Vector2.new(80, 80) -- Nearly flat along the surface
	emitter.Parent = origin
	emitter:Emit(math.ceil(config.Count * strength))
end

local function emitBlood(origin: BasePart, strength: number)
	local config = ThrowEffectsConfig.Blood
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = config.Texture
	emitter.Color = ColorSequence.new(config.Color)
	emitter.Transparency = NumberSequence.new(0, 0.6)
	emitter.Size = NumberSequence.new(config.Size, 0)
	emitter.Lifetime = config.Lifetime
	emitter.Speed = config.Speed
	emitter.Acceleration = -Vector3.yAxis * config.Fall
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.SpreadAngle = Vector2.new(config.Spread, config.Spread)
	emitter.Parent = origin
	emitter:Emit(math.ceil(config.Count * strength))
end

local function removeStain(stain: BasePart)
	local index = table.find(stains, stain)
	if index then
		table.remove(stains, index)
	end
	stain:Destroy()
end

local function addStain(hit: RaycastResult, strength: number)
	local config = ThrowEffectsConfig.Blood
	local range = config.StainSize
	local largest = range.Min + (range.Max - range.Min) * strength
	local width, height = random:NextNumber(range.Min, largest), random:NextNumber(range.Min, largest)
	local turn = CFrame.Angles(0, 0, random:NextNumber(0, 2 * math.pi))
	local size = Vector3.new(width, height, config.StainThickness)
	local stain = makePart("BloodStain", size, lookAlong(hit.Position, hit.Normal) * turn)
	stain.Color = config.Color
	stain.Material = Enum.Material.SmoothPlastic
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = stain
	stain.Parent = Workspace

	table.insert(stains, stain)
	if #stains > config.MaxStainCount then
		removeStain(stains[1])
	end
	task.delay(config.StainLifetime, function()
		if stain.Parent then
			TweenService:Create(stain, TweenInfo.new(config.StainFadeTime), { Transparency = 1 }):Play()
			task.delay(config.StainFadeTime, removeStain, stain)
		end
	end)
end

-- On whatever is around the impact, mostly on what was hit.
local function splatter(position: Vector3, normal: Vector3, strength: number)
	local config = ThrowEffectsConfig.Blood
	local params = Carry.MakeRaycastParams({}) -- Passes through characters
	local count = math.round(config.MinStains + (config.MaxStains - config.MinStains) * strength)
	for index = 1, count do
		local spread = if index == 1 then Vector3.zero else random:NextUnitVector() * config.StainSpread
		local direction = spread - normal
		if direction.Magnitude < MIN_LENGTH then
			continue
		end
		local hit = Workspace:Raycast(position + normal, direction.Unit * config.StainReach, params)
		-- A stain stays where it is, so not on things that move.
		if hit and hit.Instance:IsA("BasePart") and hit.Instance.Anchored then
			addStain(hit, strength)
		end
	end
end

local function shake(position: Vector3, strength: number, isOwn: boolean)
	local config = ThrowEffectsConfig.Shake
	local camera = Workspace.CurrentCamera
	if isOwn then
		CameraShakeController.Add(config.OwnImpact)
	elseif camera then
		local closeness = 1 - (camera.CFrame.Position - position).Magnitude / config.Distance
		CameraShakeController.Add(config.Impact * strength * math.max(closeness, 0))
	end
end

-- victim: nil for a dead body, or if it has not streamed in here.
local function onImpact(victim: Model?, position: Vector3, normal: Vector3, speed: number)
	local strength = getStrength(speed)
	local origin = makePart("ThrowImpact", Vector3.one * 0.2, lookAlong(position, normal))
	origin.Transparency = 1
	origin.Parent = Workspace
	task.delay(EFFECT_LIFETIME, origin.Destroy, origin)

	playSounds(origin, strength)
	emitDust(origin, strength)
	if strength >= ThrowEffectsConfig.Blood.MinStrength then
		emitBlood(origin, strength)
		splatter(position, normal, strength)
	end
	shake(position, strength, victim ~= nil and victim == localPlayer.Character)
end

function ThrowImpactController.Start()
	if started then
		return
	end
	started = true
	task.spawn(function() -- Waits for the server's remotes; never blocks the other controllers
		Remotes.Get("ThrowImpact").OnClientEvent:Connect(onImpact)
	end)
end

return ThrowImpactController
