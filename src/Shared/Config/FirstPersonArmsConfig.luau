--!strict
-- Tunable values for the first-person monkey arms (client-only, cosmetic).
-- Positions are in studs, in a frame centered on the camera: X right, Y up, -Z forward.
-- The frame follows the camera's yaw and part of its pitch (see PitchFollow).
-- Times are in seconds. Rates are "per second" smoothing speeds: higher reacts faster.

return table.freeze({
	Enabled = true,

	-- How much of the camera's up/down look the arms follow. 1 glues them to the view;
	-- lower lets the player look down to see the hands hit the ground, and up to lose them.
	PitchFollow = 0.7,

	Look = table.freeze({
		-- Colors until the player's skin is known. Then they follow it (MonkeySkinConfig,
		-- MonsterSkinConfig).
		Color = Color3.fromRGB(46, 36, 30), -- Dark fur
		HandColor = Color3.fromRGB(70, 56, 48), -- Knuckles, a little lighter
		Material = Enum.Material.SmoothPlastic,
		UpperArmThickness = 0.42,
		ForearmThickness = 0.38,
		HandSize = Vector3.new(0.5, 0.42, 0.5),
	}),

	Rig = table.freeze({
		-- Right shoulder; the left one is mirrored on X. Behind and below the camera so it
		-- stays out of view.
		Shoulder = Vector3.new(0.9, -1.1, 0.2),
		UpperArmLength = 1.25,
		ForearmLength = 1.2,
		-- Where the elbow points, before mirroring: out, down and back, like an ape.
		ElbowHint = Vector3.new(1, -0.6, 0.4),
	}),

	-- Standing still: knuckles resting on the ground in front, with a slow breathing bob.
	Idle = table.freeze({
		Hand = Vector3.new(0.75, -1.35, -1.75),
		BreathAmplitude = 0.04,
		BreathSpeed = 1.6, -- Cycles per second
	}),

	-- Knuckle walking. Each arm plants, pushes the ground backward, then swings forward.
	-- Walking and sprinting are both a gallop, with both arms almost together; sprinting is
	-- longer, wider and higher.
	Walk = table.freeze({
		-- Studs the character travels per full cycle (one step with each arm). The cycle is
		-- tied to the distance traveled, so the arms keep pace with the ground.
		StrideLength = 11,
		SprintStrideLength = 18,
		-- Top cycle rate, so dashes, slides and slide jumps never make the arms frantic.
		MaxCyclesPerSecond = 2.6,
		-- Part of a cycle between the two arms: 0.5 alternates them, 0 moves them together.
		PhaseOffset = 0.15,
		SprintPhaseOffset = 0.15,
		PlantFraction = 0.55, -- Part of the cycle each hand spends on the ground
		HandX = 0.75,
		SprintHandX = 0.85, -- Sprinting spreads the arms
		GroundY = -1.3,
		ReachZ = -2.0, -- Where the hand lands, in view at the bottom of the screen
		SprintReachZ = -2.6,
		PushZ = -0.7, -- Where the hand leaves the ground, below the view
		LiftHeight = 0.55, -- Peak height of the swing above the ground
		SprintLiftHeight = 1.0,
		MinSpeed = 1.5, -- Below this ground speed the arms go back to idle
		BlendRate = 10,
	}),

	-- In the air: arms thrown up and out, with a slight flail.
	Air = table.freeze({
		Hand = Vector3.new(1.15, -0.55, -1.35),
		FlailAmplitude = 0.12,
		FlailSpeed = 3,
		BlendRate = 8,
	}),

	-- Sliding: one hand drags on the ground beside the body, the other is thrown forward for
	-- balance. Positions are per arm, not mirrored.
	Slide = table.freeze({
		RightHand = Vector3.new(0.8, -0.55, -1.75), -- Forward, for balance
		LeftHand = Vector3.new(-1.15, -1.25, -1.45), -- Low at the side, dragging, at the edge of the view
		DragShakeAmplitude = 0.035, -- The dragging hand judders against the ground
		DragShakeSpeed = 17, -- Cycles per second
		BlendRate = 16,
	}),

	-- Wall climbing: hands reach up the wall in turn and pull down.
	Climb = table.freeze({
		StrideLength = 3.5, -- Studs climbed per full cycle
		PlantFraction = 0.6,
		HandX = 0.6,
		WallZ = -1.15,
		TopY = 0.6, -- Where the hand grabs
		BottomY = -0.8, -- Where it lets go
		LiftOut = 0.4, -- How far it moves off the wall on the way up
		BlendRate = 12,
	}),

	-- Landing: the hands slam down. Scales with the fall speed.
	Landing = table.freeze({
		MinFallSpeed = 15, -- Softer landings show nothing
		DipPerFallSpeed = 0.012,
		MaxDip = 0.5,
		RecoverRate = 7,
	}),

	-- Dash: the pose depends on the dash direction relative to the view, and diagonal dashes blend
	-- the poses. It holds for the whole burst, or AirPoseTime for an air dash, with a sharp thrust
	-- in the dash direction at the start.
	Dash = table.freeze({
		-- Forward: a pounce, both hands high and wide in the middle of the view, clawed forward.
		Hand = Vector3.new(0.7, -0.35, -2.05), -- Right hand; the left is mirrored
		-- Backward: a guard, both hands pulled up close in front of the face.
		BackHand = Vector3.new(0.5, -0.2, -1.25), -- Right hand; the left is mirrored
		-- Sideways, given for a dash to the right and mirrored for the left: the arm on the dash
		-- side is flung out that way, and the other arm sweeps across the body after it.
		SideLeadHand = Vector3.new(1.45, -0.75, -1.3),
		SideTrailHand = Vector3.new(0.1, -0.45, -1.6),
		InRate = 30, -- Snaps into the pose
		OutRate = 9, -- Eases back out after the burst
		-- An air dash has no burst, so its pose is held this long. Keep it below
		-- MovementConfig.Dash.Cooldown.
		AirPoseTime = 0.2,
		-- The thrust at the start, on top of the pose, in the dash direction.
		Reach = 0.5,
		Lift = 0.15,
		RecoverRate = 6,
	}),

	-- In the monster's hand: both hands push at the thumb across the belly.
	Held = table.freeze({
		Hand = Vector3.new(0.45, -1.05, -1.15),
		PushAmplitude = 0.1,
		PushSpeed = 1.8, -- Cycles per second
		BlendRate = 14,
	}),

	-- The monster holding a survivor in its right hand (GrabConfig.FirstPerson has the place).
	Hold = table.freeze({
		BlendRate = 22, -- How fast the arm reaches out and comes back
		BobAmplitude = 0.05, -- Up and down with each stride
		ReactionScale = 0.5, -- Part of the sway and landing slam that the held body gets
	}),

	-- Letting go of a throw: the right arm snaps forward, then comes back.
	Throw = table.freeze({
		Hand = Vector3.new(0.3, -0.2, -2.35),
		AttackTime = 0.05,
		HoldTime = 0.08,
		ReleaseTime = 0.4,
	}),

	-- Turning the camera makes the arms lag behind a little.
	Sway = table.freeze({
		PerRadianPerSecond = 0.035,
		Max = 0.3,
		Rate = 12,
	}),
})
