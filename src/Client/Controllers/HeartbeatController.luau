--!strict
-- The local player's own heartbeat: a survivor's while a monster is close, or the monster's while a
-- monkey is close. Client-only and cosmetic. There is one heart however many of them there are: the
-- closest one sets the volume. It fades out once they are next to each other (MonsterProximity).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local HeartbeatConfig = require(ReplicatedStorage.Shared.Config.HeartbeatConfig)
local MonsterProximityConfig = require(ReplicatedStorage.Shared.Config.MonsterProximityConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local MonkeyProximity = require(script.Parent.Parent.Utility.MonkeyProximity)
local MonsterProximity = require(script.Parent.Parent.Utility.MonsterProximity)

local ROOT_NAME = "HumanoidRootPart"

type Hit = {
	Sound: Sound,
	Volume: number, -- Before fading
	Age: number, -- Seconds since it started
}

local HeartbeatController = {}

local started = false
local sinceBeat = math.huge
local isSecondHitPending = false

-- Not inside a part, so it has no direction: it is the player's own heart.
local function createHit(name: string, pitch: number): Hit
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = HeartbeatConfig.SoundId
	sound.PlaybackSpeed = pitch

	local equalizer = Instance.new("EqualizerSoundEffect")
	equalizer.LowGain = HeartbeatConfig.LowGain
	equalizer.MidGain = HeartbeatConfig.MidGain
	equalizer.HighGain = HeartbeatConfig.HighGain
	equalizer.Parent = sound
	sound.Parent = SoundService
	return { Sound = sound, Volume = 0, Age = math.huge }
end

local function playHit(hit: Hit, volume: number)
	hit.Volume = volume
	hit.Age = 0
	hit.Sound.Volume = volume
	hit.Sound.TimePosition = 0
	hit.Sound:Play()
end

local function fadeHit(hit: Hit, deltaTime: number)
	hit.Age += deltaTime
	if not hit.Sound.Playing then
		return
	end
	local timeLeft = HeartbeatConfig.HitLength - hit.Age
	hit.Sound.Volume = hit.Volume * math.clamp(timeLeft / HeartbeatConfig.FadeTime, 0, 1)
	if timeLeft <= 0 then
		hit.Sound:Stop()
	end
end

-- The closest living monster and its distance.
local function getNearestMonster(): (Instance?, number)
	local camera = workspace.CurrentCamera
	local nearest: Instance? = nil
	local nearestDistance = math.huge
	if not camera then
		return nearest, nearestDistance
	end
	for _, character in CollectionService:GetTagged(RoleConfig.MonsterTag) do
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild(ROOT_NAME)
		if
			character:IsDescendantOf(workspace)
			and humanoid
			and humanoid.Health > 0
			and root
			and root:IsA("BasePart")
		then
			local distance = (root.Position - camera.CFrame.Position).Magnitude
			if distance < nearestDistance then
				nearest, nearestDistance = character, distance
			end
		end
	end
	return nearest, nearestDistance
end

-- Distance that drives the heartbeat (math.huge without any danger or prey) and how much of the
-- sound is left there.
local function getDistanceAndPresence(): (number, number)
	local player = Players.LocalPlayer
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return math.huge, 0
	end
	if RoleConfig.GetRole(player) == "Monster" then
		local root = character:FindFirstChild(ROOT_NAME)
		if not root or not root:IsA("BasePart") then
			return math.huge, 0
		end
		return MonkeyProximity.Get(root.Position)
	end
	local monster, distance = getNearestMonster()
	if not monster then
		return math.huge, 0
	end
	return distance, MonsterProximity.GetPresence(monster, distance)
end

-- 0 when nobody of the other side is close enough, or when they are next to the player.
local function getVolume(): number
	local distance, presence = getDistanceAndPresence()
	if distance >= HeartbeatConfig.StartDistance then
		return 0
	end
	local config = HeartbeatConfig
	local range = config.StartDistance - MonsterProximityConfig.FullDistance
	local closeness = math.clamp((config.StartDistance - distance) / range, 0, 1)
	return config.Volume * (config.EdgeVolume + (1 - config.EdgeVolume) * closeness) * presence
end

function HeartbeatController.Start()
	if started then
		return
	end
	started = true
	local firstHit = createHit("HeartbeatFirst", HeartbeatConfig.FirstHitPitch)
	local secondHit = createHit("HeartbeatSecond", HeartbeatConfig.SecondHitPitch)

	RunService.RenderStepped:Connect(function(deltaTime)
		fadeHit(firstHit, deltaTime)
		fadeHit(secondHit, deltaTime)

		-- Keeps counting while silent, so going in and out of range never doubles a beat.
		sinceBeat += deltaTime
		if isSecondHitPending and sinceBeat >= HeartbeatConfig.SecondHitDelay then
			isSecondHitPending = false
			if getVolume() > 0 then
				playHit(secondHit, firstHit.Volume * HeartbeatConfig.SecondHitVolume)
			end
		end
		if sinceBeat >= HeartbeatConfig.BeatInterval then
			local volume = getVolume()
			if volume > 0 then
				sinceBeat = 0
				isSecondHitPending = true
				playHit(firstHit, volume)
			end
		end
	end)
end

return HeartbeatController
