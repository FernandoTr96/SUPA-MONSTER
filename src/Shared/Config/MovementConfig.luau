--!strict
-- Tunable movement values. Speeds are in studs per second, accelerations in studs per second
-- squared, times in seconds and distances in studs.

return table.freeze({
	Ground = table.freeze({
		WalkSpeed = 18,
		SprintSpeed = 28,
		AccelerationTime = 0.25, -- From standing still to full speed
		DecelerationTime = 0.2, -- From full speed to a stop
	}),
	Air = table.freeze({
		-- How fast the direction can change in the air. Lower means a jump commits the player more.
		Acceleration = 60,
		KeepsMomentum = true, -- Letting go of the keys in the air does not brake
	}),
	Jump = table.freeze({
		-- Peak height of a standing jump. The takeoff speed is worked out from this and RiseGravity,
		-- so changing the gravity below does not change how high the player jumps.
		Height = 7.5,
		-- Gravity on the player only, while in the air and not climbing. Workspace.Gravity (196.2
		-- by default) still applies to everything else. Values at or above it change nothing.
		RiseGravity = 130, -- While going up: lower floats longer at the top of the jump
		FallGravity = 155, -- While coming down: a bit higher so landings do not feel like the moon
	}),
	Climb = table.freeze({
		Speed = 11,
		MaxTime = 1.2, -- Climbing time per jump. Landing refills it
		Reach = 3, -- From the body's center to the wall
		MaxWallTilt = 0.3, -- Highest vertical part of the wall's normal: 0 is a vertical wall
		MinTowardWall = 0.5, -- How directly the player must push into the wall: 1 is head-on
		WallPressSpeed = 2, -- Keeps the body against the wall
		LedgePushSpeed = 12, -- Forward speed when passing the top edge
		LedgeLiftSpeed = 8, -- Upward speed when passing the top edge
		-- Leaving the wall only pushes the player over if there is a floor in front, below the
		-- feet by at most this much. Sliding off a wall's side or looking away does not.
		LedgeCheckDepth = 2,
		MinLedgeFloorUp = 0.7, -- Lowest vertical part of that floor's normal: 1 is flat
	}),
	Dash = table.freeze({
		Impulse = 60, -- Speed added in the dash direction
		Cooldown = 1.2, -- Counted from the start of the dash
	}),
	Collision = table.freeze({
		-- Collision group of every part of a player's character. Players pass through each other.
		PlayerGroup = "PlayerCharacters",
		-- Put small props in this group in Studio (BasePart.CollisionGroup) so players walk
		-- through them. They still collide with the map and with each other.
		PassThroughGroup = "PlayerPassThrough",
	}),
	Camera = table.freeze({
		-- Sudden jumps of the character, such as network corrections or a step up, are spread
		-- over about this long instead of shaking the first-person camera. 0 turns it off.
		CorrectionSmoothTime = 0.08,
		-- Larger jumps are respawns or teleports: the camera follows them at once.
		MaxSmoothedCorrection = 4,
	}),
})
