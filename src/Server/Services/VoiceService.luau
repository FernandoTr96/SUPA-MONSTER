--!strict
-- Makes the voice chat of the players who agreed to it sound like a squirrel. Roblox creates the
-- AudioDeviceInput of each player and wires it to an AudioEmitter in their character; this puts
-- an AudioPitchShifter in between. Roblox still decides who has voice and who hears whom.
-- It needs VoiceChatService.UseAudioApi, set in default.project.json. Scripts cannot read it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local VoiceConfig = require(ReplicatedStorage.Shared.Config.VoiceConfig)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local RequestGuard = require(script.Parent.Parent.Utility.RequestGuard)

local REQUEST_INTERVAL = 0.5
local OUTPUT_PIN = "Output"

local VoiceService = {}

local started = false

-- Moves every wire that goes straight from the microphone to a character so that it starts at the
-- shifter instead.
local function reroute(input: AudioDeviceInput, shifter: AudioPitchShifter)
	for _, wire in input:GetConnectedWires(OUTPUT_PIN) :: { any } do
		local target = wire.TargetInstance
		if target and target:IsA("AudioEmitter") then
			wire.SourceInstance = shifter
		end
	end
end

local function createShifter(input: AudioDeviceInput): AudioPitchShifter
	local shifter = Instance.new("AudioPitchShifter")
	shifter.Name = VoiceConfig.ShifterName
	shifter.WindowSize = VoiceConfig.WindowSize

	local wire = Instance.new("Wire")
	wire.SourceInstance = input
	wire.TargetInstance = shifter
	wire.Parent = shifter
	shifter.Parent = input

	-- Each new character comes with a new emitter. Deferred, to not rewire inside the event.
	input.WiringChanged:Connect(function()
		task.defer(reroute, input, shifter)
	end)
	reroute(input, shifter)
	return shifter
end

local function refresh(player: Player)
	local hasConsent = player:GetAttribute(VoiceConfig.ConsentAttribute) == true
	for _, input in player:GetChildren() do
		if not input:IsA("AudioDeviceInput") then
			continue
		end
		local shifter = input:FindFirstChild(VoiceConfig.ShifterName) :: AudioPitchShifter?
		if not shifter and hasConsent then
			shifter = createShifter(input)
		end
		if shifter then
			shifter.Bypass = not hasConsent
			shifter.Pitch = VoiceConfig.PitchByRole[RoleConfig.GetRole(player)]
		end
	end
end

function VoiceService.Start()
	if started then
		return
	end
	started = true

	if not VoiceConfig.Enabled then
		return
	end

	local guard = RequestGuard.new(REQUEST_INTERVAL)
	Remotes.Get("SetVoiceEffect").OnServerEvent:Connect(function(player: Player, isAccepted: unknown)
		if type(isAccepted) == "boolean" and guard:Allow(player) then
			player:SetAttribute(VoiceConfig.ConsentAttribute, isAccepted)
		end
	end)

	local function onPlayerAdded(player: Player)
		local function onChanged()
			refresh(player)
		end
		player:GetAttributeChangedSignal(VoiceConfig.ConsentAttribute):Connect(onChanged)
		player:GetAttributeChangedSignal(RoleConfig.RoleAttribute):Connect(onChanged)
		player.ChildAdded:Connect(function(child)
			if child:IsA("AudioDeviceInput") then
				refresh(player)
			end
		end)
		refresh(player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return VoiceService
