--!strict
-- THROWAWAY SPIKE (phase 1): which way the on-screen DASH button drives DashAction on touch
-- devices. Client-only and safe to delete together with TouchInputSpikeController.
-- Sizes and offsets are in pixels.

export type Mode = "UIButtonBinding" | "ScriptableFire"

return table.freeze({
	Enabled = true,
	-- "UIButtonBinding" (A): the client adds an Automatic InputBinding with UIButton = the button
	--   under the replicated DashAction; the engine handles press and release.
	-- "ScriptableFire" (B): the client adds a Scriptable InputBinding and calls Fire(true/false)
	--   itself when the button is pressed and released.
	Mode = "UIButtonBinding" :: Mode,
	-- Name of the binding the client adds, so it can be told apart from the server's bindings.
	BindingName = "TouchSpikeBinding",
	-- Seconds to wait for the server-made InputContext and DashAction to replicate.
	ReplicationTimeout = 15,

	Button = table.freeze({
		Label = "DASH",
		-- Same size as Roblox's default touch jump button, in the same row, just left of it, so
		-- the right thumb moves sideways between them and the center of the view stays clear.
		-- These values mirror the layout of Roblox's default PlayerModule touch jump button
		-- (not a documented API): it is SmallJumpSize on screens whose shorter side is at most
		-- SmallScreenMaxSide, and LargeJumpSize otherwise. Adjust here if Roblox changes it.
		SmallScreenMaxSide = 500,
		SmallJumpSize = 70,
		LargeJumpSize = 120,
		-- Jump button's right edge from the screen's right edge: JumpRightFactor * size - JumpRightInset.
		JumpRightFactor = 0.5,
		JumpRightInset = 10,
		-- Jump button's bottom edge from the screen's bottom edge.
		SmallJumpBottom = 20, -- Pixels, small screens
		LargeJumpBottomFactor = 0.75, -- Times the size, large screens
		-- Space between the DASH button and the jump button, as a fraction of the size.
		GapFraction = 0.6,
		Font = Enum.Font.GothamBold,
		TextColor = Color3.fromRGB(226, 214, 190),
		BackgroundColor = Color3.fromRGB(12, 10, 10),
		BackgroundTransparency = 0.35,
		PressedBackgroundColor = Color3.fromRGB(130, 32, 26),
	}),
})
