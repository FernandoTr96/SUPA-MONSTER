--!strict
-- What to print for a key in an on-screen hint, on the device in use. Client-only.

local UserInputService = game:GetService("UserInputService")

-- Gamepad buttons are named ButtonX, ButtonR1 and so on; keyboard keys never start like this.
local GAMEPAD_KEY_PREFIX = "Button"

local KeyText = {}

-- Text for the first of these keys that is on the device in use. nil on touch, or if none is.
function KeyText.Get(keys: { Enum.KeyCode }): string?
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Touch then
		return nil
	end
	local wantsGamepad = preferred == Enum.PreferredInput.Gamepad
	for _, key in keys do
		local isGamepadKey = string.find(key.Name, GAMEPAD_KEY_PREFIX, 1, true) == 1
		if isGamepadKey == wantsGamepad then
			-- What is printed on this player's keyboard or gamepad.
			local text = UserInputService:GetStringForKeyCode(key)
			if text == "" then
				text = key.Name
			end
			return (string.gsub(text, `^{GAMEPAD_KEY_PREFIX}`, ""))
		end
	end
	return nil
end

return KeyText
