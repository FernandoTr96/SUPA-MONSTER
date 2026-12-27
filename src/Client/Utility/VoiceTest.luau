--!strict
-- Developer test of the squirrel voice with one's own microphone, for DevToolsController. While it
-- runs, the local player hears their own distorted voice and its volume can be read. It listens to
-- nobody else, runs only on this client, and stores or sends nothing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local VoiceConfig = require(ReplicatedStorage.Shared.Config.VoiceConfig)

type Chain = {
	Folder: Folder,
	Input: AudioDeviceInput,
	Shifter: AudioPitchShifter,
	Meter: AudioAnalyzer,
}

local OUTPUT_PIN = "Output"

local VoiceTest = {}

local isRunning = false
local chain: Chain? = nil

local function connect(source: Instance, target: Instance, parent: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance = source
	wire.TargetInstance = target
	wire.Parent = parent
end

local function destroyChain()
	if chain then
		chain.Folder:Destroy()
		chain = nil
	end
end

local function createChain(input: AudioDeviceInput): Chain
	local folder = Instance.new("Folder")
	folder.Name = "VoiceTest"
	local shifter = Instance.new("AudioPitchShifter")
	shifter.WindowSize = VoiceConfig.WindowSize
	shifter.Parent = folder
	local meter = Instance.new("AudioAnalyzer")
	meter.SpectrumEnabled = false
	meter.Parent = folder
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = folder

	connect(input, meter, folder)
	connect(input, shifter, folder)
	connect(shifter, output, folder)
	folder.Parent = SoundService
	return { Folder = folder, Input = input, Shifter = shifter, Meter = meter }
end

-- The current chain, made again if Roblox replaced the microphone. nil without one.
local function getChain(): Chain?
	local input = Players.LocalPlayer:FindFirstChildOfClass("AudioDeviceInput")
	if chain and chain.Input ~= input then
		destroyChain()
	end
	if isRunning and input and not chain then
		chain = createChain(input)
	end
	if chain then
		chain.Shifter.Pitch = VoiceConfig.PitchByRole[RoleConfig.GetRole(Players.LocalPlayer)]
	end
	return chain
end

function VoiceTest.SetRunning(shouldRun: boolean)
	isRunning = shouldRun
	if shouldRun then
		getChain()
	else
		destroyChain()
	end
end

-- Volume of the player's own voice, on the scale of MonkeyFaceConfig.Talk.Level.
function VoiceTest.GetLevel(): number
	local current = getChain()
	return if current then current.Meter.RmsLevel else 0
end

-- Whether the server really put the distortion between the microphone and the character.
local function isDistortedForOthers(input: AudioDeviceInput): boolean
	local shifter = input:FindFirstChild(VoiceConfig.ShifterName)
	if not shifter or not shifter:IsA("AudioPitchShifter") or shifter.Bypass then
		return false
	end
	for _, wire in shifter:GetConnectedWires(OUTPUT_PIN) :: { any } do
		if wire.TargetInstance and wire.TargetInstance:IsA("AudioEmitter") then
			return true
		end
	end
	return false
end

-- What the test sees now, for the dev panel.
function VoiceTest.GetStatus(): string
	local current = getChain()
	if not current then
		return "No microphone. Is voice chat on?"
	end
	if current.Input.Muted then
		return "Microphone muted"
	end
	local others = if isDistortedForOthers(current.Input) then "squirrel" else "normal"
	return string.format("Volume %.3f\nOthers hear: %s", current.Meter.RmsLevel, others)
end

return VoiceTest
