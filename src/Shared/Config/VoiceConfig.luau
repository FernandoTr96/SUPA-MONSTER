--!strict
-- The squirrel voice: how voice chat is distorted, and the question that asks each player first.
-- It needs VoiceChatService.UseAudioApi, set in default.project.json.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)

return table.freeze({
	-- Off: nobody is asked and every voice sounds as it is.
	Enabled = true,

	-- On the Player, written by VoiceService. true only once the player has agreed. Without it
	-- their voice is neither distorted nor measured, so their mouth does not move.
	ConsentAttribute = "VoiceEffect",

	-- The distortion, under the AudioDeviceInput of each player who agreed.
	ShifterName = "SquirrelVoice",

	-- Multiplies the pitch: 0.5 to 2, 1 is the real voice. Near 2, words get hard to understand.
	PitchByRole = {
		Survivor = 1.7,
		Monster = 1.7,
	} :: { [RoleConfig.Role]: number },
	-- Larger windows sound cleaner but delay the voice more.
	WindowSize = Enum.AudioWindowSize.Medium,

	Prompt = table.freeze({
		Title = "SQUIRREL VOICE",
		Text = "In this game, voices sound like squirrels and mouths move when you talk. "
			.. "May the game change the pitch of your voice and measure how loud it is? "
			.. "Nothing is recorded. If you say no, others hear your normal voice.",
		AcceptText = "YES, CHANGE MY VOICE",
		DeclineText = "NO, KEEP MY VOICE",
		Width = 440, -- Pixels
	}),
})
