--!strict
-- Tunable values of the monster's grab: who it can reach, where it holds them and how it looks.
-- Distances in studs, times in seconds, angles in degrees. The server applies the rules
-- (GrabService); clients can read them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkinShape = require(ReplicatedStorage.Shared.Config.SkinShape)

-- The hand closed around a held survivor. Relative to the survivor's root part: they face -Z, where
-- the monster is, so the monster's right hand comes in from -X. The palm is on that side, three
-- fingers go around the back and the thumb crosses the belly. Tints are those of MonsterSkinConfig.
-- Attach is not used: the whole hand moves as one.
local GRIP_ATTACH = "HumanoidRootPart"
local GRIP: { SkinShape.Shape } = {
	{ Name = "Palm", Attach = GRIP_ATTACH, Size = Vector3.new(0.55, 1.5, 1.5), Offset = Vector3.new(-1.25, -0.3, -0.15), Tint = "Blood" },

	{ Name = "ThumbBase", Attach = GRIP_ATTACH, Size = Vector3.new(0.95, 0.42, 0.42), Offset = Vector3.new(-0.85, 0, -0.9), Rotation = Vector3.new(0, 10, 0), Tint = "Blood" },
	{ Name = "ThumbTip", Attach = GRIP_ATTACH, Size = Vector3.new(0.85, 0.36, 0.38), Offset = Vector3.new(-0.15, 0.05, -0.92), Rotation = Vector3.new(0, -5, 0), Tint = "Blood" },
	{ Name = "ThumbClaw", Attach = GRIP_ATTACH, Size = Vector3.new(0.5, 0.2, 0.22), Offset = Vector3.new(0.4, 0.07, -0.85), Rotation = Vector3.new(0, -20, 0), Tint = "Dark" },
}
for index, height in { 0.15, -0.3, -0.75 } do
	table.insert(GRIP, { Name = `Finger{index}Base`, Attach = GRIP_ATTACH, Size = Vector3.new(1.15, 0.4, 0.42), Offset = Vector3.new(-0.95, height, 0.68), Rotation = Vector3.new(0, -38, 0), Tint = "Blood" })
	table.insert(GRIP, { Name = `Finger{index}Tip`, Attach = GRIP_ATTACH, Size = Vector3.new(1.15, 0.36, 0.38), Offset = Vector3.new(-0.12, height, 0.88), Rotation = Vector3.new(0, 3, 0), Tint = "Blood" })
	table.insert(GRIP, { Name = `Finger{index}Claw`, Attach = GRIP_ATTACH, Size = Vector3.new(0.65, 0.22, 0.24), Offset = Vector3.new(0.6, height, 0.72), Rotation = Vector3.new(0, 31, 0), Tint = "Dark" })
end

return table.freeze({
	-- Press to grab, press again to release. The lobby spots use the same keys, but there is no
	-- monster in the lobby.
	Keys = { Enum.KeyCode.E, Enum.KeyCode.ButtonX },

	-- Who can be grabbed. Measured between the middles of both bodies.
	Reach = table.freeze({
		Distance = 12, -- Horizontal
		Height = 11, -- Up or down. The monster's middle is about 5 above a standing survivor's
		MaxAngle = 60, -- To each side of where the monster faces
		TouchingDistance = 5, -- This close, the angle does not matter
		-- Height the monster looks from to check that no wall is in between, as a part of the root
		-- part's height above its middle.
		EyeHeight = 0.7,
	}),

	Timing = table.freeze({
		GrabTime = 0.18, -- From where the survivor was to the hand
		PressWindow = 0.2, -- A press this long before a survivor comes into reach still grabs
		PressInterval = 0.35, -- Shortest time between two presses that count
		RegrabDelay = 1, -- After a release, the same survivor cannot be grabbed for this long
	}),

	-- Where the held body is, for the simulation and for everyone except the monster's own player.
	Hold = table.freeze({
		-- From the middle of the monster: right, up and -forward. The two heads are level.
		Offset = Vector3.new(1.4, 2.2, -6),
		Radius = 1.2, -- Room the held body needs. A wall in front brings it closer to the monster
		-- The drawn body never comes closer than this, even if part of it goes into the wall.
		MinDrawnDistance = 3,
	}),

	-- What the monster's own player sees. Their first-person arms are smaller than the real ones and
	-- close to the camera, so the survivor is drawn smaller and closer too: it looks as big as a
	-- real one at the distance of Hold.
	FirstPerson = table.freeze({
		-- From the camera, in the frame of the first-person arms.
		Offset = Vector3.new(0.95, -0.95, -2.4),
		Scale = 0.42,
	}),

	-- What the held survivor sees.
	HeldCamera = table.freeze({
		Eyes = Vector3.new(0, 1.55, -0.45), -- From the middle of their body
		MaxTurn = 80, -- How far they can look to each side of the monster's face
	}),

	Grip = table.freeze({
		Shapes = GRIP,
		-- Where the forearm meets the hand, in the frame of the shapes.
		Wrist = Vector3.new(-1.35, -0.35, -1.1),
	}),

	-- The monster's right arm, in the units of MonsterSkinConfig: a body of normal size, which
	-- RoleConfig.MonsterBody makes larger. Used to bend its skin toward the hand.
	MonsterArm = table.freeze({
		Shoulder = Vector3.new(1.25, 0.56, 0), -- From the middle of the upper torso
		-- Ends of each bone, from the middle of its body part.
		UpperTop = Vector3.new(-0.25, 0.39, 0),
		UpperBottom = Vector3.new(-0.25, -0.33, 0),
		LowerTop = Vector3.new(-0.25, 0.26, 0),
		LowerBottom = Vector3.new(-0.25, -1.5, 0),
		ElbowHint = Vector3.new(1, -1, 0.3), -- Where the elbow points, from the monster
		-- Shapes of the open hand, which the grip replaces.
		HandShapes = table.freeze({
			RightPalm = true,
			RightInnerFinger = true,
			RightMiddleFinger = true,
			RightOuterFinger = true,
			RightThumb = true,
			RightInnerClaw = true,
			RightMiddleClaw = true,
			RightOuterClaw = true,
			RightThumbClaw = true,
		}) :: { [string]: boolean },
	}),

	-- Pose of the held monkey: arms thrown up and flailing. Positions from the middle of the body,
	-- for the right side; the left is mirrored.
	MonkeyPose = table.freeze({
		Torso = Vector3.new(0, 0.2, 0),
		Neck = Vector3.new(0, 1, 0),
		HeadFromNeck = Vector3.new(0, 0.5, 0),
		HeadShake = 7,
		HeadShakeSpeed = 1.7, -- Cycles per second
		Shoulder = Vector3.new(1.2, 0.7, 0),
		UpperTop = Vector3.new(-0.25, 0.39, 0),
		UpperBottom = Vector3.new(-0.25, -0.33, 0),
		LowerTop = Vector3.new(-0.25, 0.26, 0),
		ArmRaise = 125, -- 0 hangs down, 90 is straight out to the side
		ElbowBend = 35,
		Flail = 16,
		FlailSpeed = 2.3, -- Cycles per second
	}),
})
