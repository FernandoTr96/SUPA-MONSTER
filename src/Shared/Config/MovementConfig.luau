--!strict
-- Tunable movement values. Speeds are in studs per second, times in seconds.

return table.freeze({
	Ground = table.freeze({
		WalkSpeed = 16,
		SprintSpeed = 24,
		AccelerationTime = 0.25, -- From standing still to full speed
		DecelerationTime = 0.2, -- From full speed to a stop
	}),
	Air = table.freeze({
		-- How fast the direction can change in the air, in studs per second squared.
		-- Lower means a jump commits the player more.
		Acceleration = 60,
		KeepsMomentum = true, -- Letting go of the keys in the air does not brake
	}),
	Climb = table.freeze({
		Speed = 11,
		MaxTime = 1.2, -- Climbing time per jump. Landing refills it
		Reach = 3, -- Studs from the body's center to the wall
		MaxWallTilt = 0.3, -- Highest vertical part of the wall's normal: 0 is a vertical wall
		MinTowardWall = 0.5, -- How directly the player must push into the wall: 1 is head-on
		WallPressSpeed = 2, -- Keeps the body against the wall
		LedgePushSpeed = 12, -- Forward speed when passing the top edge
		LedgeLiftSpeed = 8, -- Upward speed when passing the top edge
	}),
	Dash = table.freeze({
		Impulse = 60, -- Speed added in the dash direction
		Cooldown = 1.2, -- Counted from the start of the dash
	}),
})
