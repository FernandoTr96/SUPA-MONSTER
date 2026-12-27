--!strict
-- When the breathing (MonsterBreathConfig) and the heartbeat (HeartbeatConfig) go silent. They only
-- warn that a monster is near, so they stop once it is close and do not come back until the player
-- has got away. In studs, to the middle of the monster's body. A stud is about 0.28 meters.
-- The monster's own breathing and heartbeat use the same distances, to every monkey.

return table.freeze({
	FullDistance = 28, -- The sounds are loudest here, and fade out from here in
	-- Silent from here in: about 2 meters around the player, plus half of the monster's body, plus
	-- some margin.
	SilentDistance = 18,
	ReturnDistance = 40, -- Once silent, they stay silent until the monster is this far
})
