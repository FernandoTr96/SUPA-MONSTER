--!strict
-- How loud a player is talking right now, measured on this client. Only for players who agreed
-- to it (VoiceConfig). Nothing is stored or sent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VoiceConfig = require(ReplicatedStorage.Shared.Config.VoiceConfig)

local METER_NAME = "VoiceMeter"

local VoiceLevel = {}

-- The meter lives under the player's microphone, so it goes away with it.
local function createMeter(input: AudioDeviceInput): AudioAnalyzer
	local meter = Instance.new("AudioAnalyzer")
	meter.Name = METER_NAME
	meter.SpectrumEnabled = false -- Only the volume is needed, which is much cheaper

	local wire = Instance.new("Wire")
	wire.SourceInstance = input
	wire.TargetInstance = meter
	wire.Parent = meter
	meter.Parent = input
	return meter
end

-- Average volume of the last moment. 0 while silent, muted, without voice or without consent.
function VoiceLevel.Get(player: Player): number
	local input = player:FindFirstChildOfClass("AudioDeviceInput")
	if not input then
		return 0
	end
	local meter = input:FindFirstChild(METER_NAME) :: AudioAnalyzer?
	if player:GetAttribute(VoiceConfig.ConsentAttribute) ~= true then
		if meter then
			meter:Destroy()
		end
		return 0
	end
	return (meter or createMeter(input)).RmsLevel
end

return VoiceLevel
