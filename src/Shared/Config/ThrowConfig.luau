--!strict
-- Tunable values of the monster's throw: how hard, how the body flies and what it does to whatever
-- it hits. Distances in studs, times in seconds, speeds in studs per second. The server applies the
-- rules (ThrowService); clients can read them.

return table.freeze({
	-- Hold to charge, let go to throw. Mouse buttons and triggers are left free for attacks.
	Keys = { Enum.KeyCode.F, Enum.KeyCode.ButtonR1 },

	Launch = table.freeze({
		ChargeTime = 1, -- Holding the key longer adds nothing
		MinSpeed = 50, -- A tap
		MaxSpeed = 150, -- Also the limit with the monster's own speed added
		-- Aims higher to make up for the fall, so that the body lands where the crosshair points. At
		-- most this many degrees: a weak throw at something far still falls short.
		MaxArc = 15,
		-- The body leaves from the hand, not from the eyes: it is sent to the point the monster
		-- looks at, searched up to AimRange and never taken closer than MinAimDistance.
		AimRange = 300,
		MinAimDistance = 20,
	}),

	Flight = table.freeze({
		Gravity = 120, -- At most Workspace.Gravity
		MaxTime = 5, -- Then the survivor moves again, whatever happened
		-- For this long the ground and other forces cannot slow a body that was just launched.
		LaunchTime = 0.15,
		-- Room around the middle of the body when looking for walls. Less than GrabConfig.Hold.Radius,
		-- so a body held against a wall does not start inside it.
		Radius = 0.9,
		-- Heights from the middle of the body where that room is checked, so that the head and the
		-- hips do not go through things the middle passes over or under.
		CheckHeights = { 0, 1.5, -1.7 },
		Margin = 0.6, -- Walls and ground this close count as hit
		-- Losing this much speed in one step is also a hit, on something the rays did not see.
		MaxSpeedLoss = 25,
	}),

	Impact = table.freeze({
		-- Hitting something at an angle counts with the speed into it plus this part of the rest.
		GrazeShare = 0.6,
		-- Speed left afterward.
		Bounce = 0.55, -- Away from the surface
		Slip = 0.65, -- Along it
		-- Hitting something faster than this sends the body flying again, with extra upward speed.
		RicochetSpeed = 35,
		RicochetLift = 25,
		MaxRicochets = 3, -- In one throw. The next hit ends the flight
	}),

	-- Hitting other survivors on the way. Each one is hit at most once per throw.
	MonkeyHit = table.freeze({
		Radius = 2.5, -- Horizontal, between the middles of both bodies
		Height = 4, -- Up or down
		MinSpeed = 30, -- Slower than this they pass through each other
		TargetShare = 0.8, -- Part of the speed that counts as the impact on the one that is hit
		ThrownShare = 0.6, -- And on the one that was thrown
		SpeedKept = 0.4, -- Of the thrown one, which flies on
		PushShare = 0.85, -- Of the speed, given to the one that is hit
		PushLift = 50, -- Its lowest upward speed, to get it off the ground
	}),

	-- What an impact does to a monkey's health (MonkeyImpact).
	Damage = table.freeze({
		MinSpeed = 25, -- No damage up to here
		FatalSpeed = 120, -- Kills with full health. In between, damage grows evenly
	}),

	-- The monster's own view while charging. Studs in the frame of the first-person arms.
	View = table.freeze({
		PullBack = Vector3.new(0.35, 0.2, 0.75), -- Right, up and toward the camera, fully charged
		Tremble = 0.02, -- Fully charged
		TrembleSpeed = 14, -- Cycles per second
	}),
})
