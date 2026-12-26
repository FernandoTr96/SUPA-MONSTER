--!strict
-- When a survivor and a monster count as face to face. The breathing and the heartbeat go silent
-- then: they warn about a monster you are not looking at.

return table.freeze({
	PlayerAngle = 35, -- Degrees from the center of your view to the monster. 35 is about the screen's edge
	MonsterAngle = 60, -- Degrees from the front of the monster's body to you
	-- Seconds the contact lasts after it breaks, so the sounds do not flicker at the edge of the view.
	HoldTime = 0.5,
})
