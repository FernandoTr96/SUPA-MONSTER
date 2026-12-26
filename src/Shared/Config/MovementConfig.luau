--!strict
-- Tunable movement values of the survivor. RoleConfig changes some of them for the monster. Speeds are in studs per second, accelerations in studs per second
-- squared, times in seconds and distances in studs.

return table.freeze({
	Ground = table.freeze({
		WalkSpeed = 28,
		SprintSpeed = 40,
		AccelerationTime = 0.12, -- From standing still to full speed
		DecelerationTime = 0.15, -- From full speed to a stop
	}),
	Steering = table.freeze({
		-- On the ground, the velocity turns toward the pressed direction at up to this many degrees
		-- per second, so corners are taken sharply instead of drifting wide. 0 turns it off.
		TurnRate = 720,
		-- Turns sharper than this, in degrees, get no help: turning back brakes through the
		-- ground controller, so reversals keep some weight.
		MaxAssistAngle = 120,
		-- Fraction of the speed lost per 90 degrees turned. Sharper turns cost a little speed.
		TurnSpeedLoss = 0.15,
		MinSpeed = 4, -- Below this the ground controller turns the player on its own
	}),
	Momentum = table.freeze({
		-- Speed above walk or sprint speed, brought in from a jump or a dash jump, bleeds off at
		-- this rate on the ground instead of being cut on landing. Lower keeps momentum longer.
		CarryDecay = 18,
		MaxSpeed = 60, -- No target speed above this, however the speed was gained
		-- Allowance for small differences between the measured speed and the target.
		MeasureTolerance = 2,
	}),
	Air = table.freeze({
		-- How fast the direction can change in the air. Lower means a jump commits the player more.
		-- Air control steers at the current speed and never adds speed beyond walk speed.
		Acceleration = 90,
		KeepsMomentum = true, -- Letting go of the keys in the air does not brake
	}),
	Jump = table.freeze({
		-- Peak height of a full jump. The takeoff speed is worked out from this and the gravity
		-- curve below (JumpPhysics), so changing the gravity does not change how high it goes.
		Height = 14,
		-- Gravity on the player only, while in the air and not climbing. Workspace.Gravity (196.2
		-- by default) still applies to everything else. Values at or above it change nothing.
		RiseGravity = 125, -- While going up
		ApexGravity = 80, -- Near the top: a short hang that makes the jump feel light
		ApexSpeed = 6, -- The hang lasts while the vertical speed is within this
		FallGravity = 175, -- While coming down: quicker, so landings feel solid
		MaxFallSpeed = 110, -- Top falling speed
		-- Letting go of jump while rising multiplies the upward speed by this: tap for a short
		-- hop, hold for a full jump. 1 turns it off.
		ReleaseCutFactor = 0.55,
		CoyoteTime = 0.12, -- A jump still works this long after running off an edge. 0 turns it off
		BufferTime = 0.12, -- A press this long before landing jumps on landing. 0 turns it off
	}),
	Climb = table.freeze({
		Speed = 20, -- Climbing speed at the start of a climb
		EndSpeed = 12, -- Climbing speed when climbing time runs out. It slows down gradually
		MaxTime = 1.2, -- Climbing time per jump. Landing refills it
		Reach = 3, -- From the body's center to the wall
		MaxWallTilt = 0.3, -- Highest vertical part of the wall's normal: 0 is a vertical wall
		MinTowardWall = 0.5, -- How directly the player must push into the wall: 1 is head-on
		WallPressSpeed = 2, -- Keeps the body against the wall
		LedgePushSpeed = 16, -- Forward speed when passing the top edge
		LedgeLiftSpeed = 14, -- Upward speed when passing the top edge
		-- Leaving the wall only pushes the player over if there is a floor in front, below the
		-- feet by at most this much. Sliding off a wall's side or looking away does not.
		LedgeCheckDepth = 2,
		MinLedgeFloorUp = 0.7, -- Lowest vertical part of that floor's normal: 1 is flat
	}),
	Slide = table.freeze({
		Enabled = true,
		-- Press the slide key while sprinting on the ground to slide in the direction of travel.
		MinStartSpeed = 32, -- Horizontal speed needed to start: above walk speed, so only from a sprint
		StartBoost = 10, -- Speed added at the start, on top of at least sprint speed
		Friction = 25, -- Speed lost per second while sliding
		EndSpeed = 26, -- The slide ends when the speed drops to this
		MaxDuration = 0.8, -- The slide ends after this long at the latest
		TurnRate = 90, -- Degrees per second the slide can be steered. 0 locks the direction
		Cooldown = 0.6, -- Counted from the end of a slide
		-- Measured speed below this fraction of the slide speed means the slide hit something.
		WallHitSpeedFraction = 0.6,
		-- First-person camera while sliding. Visual only.
		CameraDrop = 1.6, -- How far the camera lowers
		CameraTilt = 3, -- Roll in degrees. 0 turns it off
		CameraSmoothTime = 0.08, -- How fast the camera lowers and comes back up
	}),
	-- Jumping backward off a wall while climbing: press jump again, or hold jump and move away
	-- from the wall.
	WallJump = table.freeze({
		AwaySpeed = 45, -- Straight away from the wall
		UpSpeed = 50,
		GraceTime = 0.3, -- How long after climbing stops it still works, even away from the wall
		-- How directly the player must move away from the wall while holding jump: 1 is straight
		-- away. Moving sideways only drops off the wall.
		MinAwayFromWall = 0.5,
		-- The player cannot steer for this long, so still holding forward does not pull them back.
		SteerLockTime = 0.35,
		MaxPerAirtime = 1, -- Landing refills it. Stops endless climbing between two close walls
	}),
	Dash = table.freeze({
		Enabled = true,
		-- A short burst in the direction of movement, forward when standing still.
		Speed = 75, -- Burst speed, well above sprint speed so it reads clearly
		Duration = 0.2, -- About 15 studs at Speed
		ExitSpeed = 40, -- Speed when the burst ends on the ground; Momentum takes over from it
		Cooldown = 0.8, -- Counted from the start of the dash. Shared by ground and air dashes
		-- Measured speed below this fraction of the burst speed means the dash hit something.
		WallHitSpeedFraction = 0.6,
		-- Jump-dash: one dash per jump while in the air, a single push with no burst. Landing gives
		-- it back. The air keeps momentum (Air.KeepsMomentum), so an air dash carries much farther
		-- than its speed suggests: keep AirImpulse well below Speed.
		AirImpulse = 40, -- Speed added in the dash direction, in the air
		AirLift = 14, -- Lowest upward speed right after an air dash: a short hop, not a dive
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
		-- The field of view widens with horizontal speed, so speed is felt in first person.
		-- Visual only. Set MaxFieldOfView equal to BaseFieldOfView to turn it off.
		BaseFieldOfView = 70, -- Roblox's default camera field of view
		MaxFieldOfView = 84,
		FieldOfViewStartSpeed = 30, -- Just above walk speed: walking keeps the base view
		FieldOfViewFullSpeed = 58, -- Speed at which the view is widest
		FieldOfViewSmoothTime = 0.15,
	}),
})
