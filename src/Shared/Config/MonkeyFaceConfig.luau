--!strict
-- The monkeys' facial expressions: how each one changes the face shapes of MonkeySkinConfig, and
-- how often a face changes. FaceService picks them; FaceController draws them, and moves the mouth
-- while the player talks.
-- Offsets are in studs on the head: X toward the monkey's right, Y up, -Z forward.

export type Expression = "Neutral" | "Fear" | "Confused"

export type Change = {
	Offset: Vector3?, -- Added to the shape's place
	Scale: Vector3?, -- Multiplies the shape's size
}

-- By shape name, with its side. A shape that is not listed stays as MonkeySkinConfig has it.
export type Pose = { [string]: Change }

-- A tilted brow is thicker, so that its two pieces still look like one.
local BROW_SCALE = Vector3.new(1.2, 1.5, 1)

local POSES: { [Expression]: Pose } = {
	Neutral = {},

	-- Wide eyes, tiny pupils, open mouth and the inner ends of the brows pulled up.
	Fear = {
		RightEye = { Scale = Vector3.new(1.2, 1.25, 1.1) },
		LeftEye = { Scale = Vector3.new(1.2, 1.25, 1.1) },
		RightPupil = { Offset = Vector3.new(0, 0, -0.02), Scale = Vector3.new(0.55, 0.55, 1) },
		LeftPupil = { Offset = Vector3.new(0, 0, -0.02), Scale = Vector3.new(0.55, 0.55, 1) },
		RightInnerBrow = { Offset = Vector3.new(0, 0.09, 0.03), Scale = BROW_SCALE },
		LeftInnerBrow = { Offset = Vector3.new(0, 0.09, 0.03), Scale = BROW_SCALE },
		RightOuterBrow = { Offset = Vector3.new(0, 0.045, 0.02), Scale = BROW_SCALE },
		LeftOuterBrow = { Offset = Vector3.new(0, 0.045, 0.02), Scale = BROW_SCALE },
		Mouth = { Offset = Vector3.new(0, -0.04, 0.04), Scale = Vector3.new(0.75, 3.6, 2) },
	},

	-- One brow up and the other down, one eye half closed, a look to the side and a crooked mouth.
	Confused = {
		RightEye = { Scale = Vector3.new(1.08, 1.12, 1) },
		LeftEye = { Offset = Vector3.new(0, -0.02, 0), Scale = Vector3.new(1, 0.6, 1) },
		RightPupil = { Offset = Vector3.new(0.05, 0.03, 0) },
		LeftPupil = { Offset = Vector3.new(0.05, -0.01, 0), Scale = Vector3.new(0.9, 0.7, 1) },
		RightInnerBrow = { Offset = Vector3.new(0, 0.08, 0.02), Scale = BROW_SCALE },
		RightOuterBrow = { Offset = Vector3.new(0, 0.12, 0.04), Scale = BROW_SCALE },
		LeftInnerBrow = { Offset = Vector3.new(0, -0.09, -0.04), Scale = BROW_SCALE },
		LeftOuterBrow = { Offset = Vector3.new(0, -0.05, -0.02), Scale = BROW_SCALE },
		Mouth = { Offset = Vector3.new(0.1, 0, 0.01), Scale = Vector3.new(0.5, 1.5, 1) },
	},
}

return table.freeze({
	-- On the skin model, written by FaceService.
	ExpressionAttribute = "Expression",
	DefaultExpression = "Neutral" :: Expression,

	Poses = POSES,

	-- Seconds a face keeps an expression: a random time in this range.
	HoldTime = NumberRange.new(3, 8),
	-- Chance of each expression against the others. Away from monsters, a change always picks a
	-- different one.
	Weights = { Neutral = 2, Fear = 2, Confused = 1 } :: { [Expression]: number },

	-- With a monster close, even behind a wall. The face reacts as soon as one arrives, and the
	-- same expression can come up again, so fear can last.
	NearMonster = table.freeze({
		StartDistance = 60, -- Studs. Close from here in
		EndDistance = 75, -- Farther than StartDistance, so a face at the edge does not flicker
		CheckInterval = 0.25, -- Seconds
		Weights = { Neutral = 1, Fear = 8, Confused = 1 } :: { [Expression]: number },
	}),

	BlendRate = 12, -- Per second: higher changes the face faster
	MaxDistance = 150, -- Studs from the camera. Farther faces do not move

	-- A frightened face shivers.
	Tremble = table.freeze({
		Expression = "Fear" :: Expression,
		Shapes = { "Mouth", "RightPupil", "LeftPupil" },
		Amplitude = 0.012, -- Studs
		Speed = 11, -- Cycles per second
	}),

	-- The mouth opens with the volume of the player's voice, on top of any expression.
	Talk = table.freeze({
		Shape = "Mouth",
		-- Added to the expression with the mouth fully open. Small, to stay subtle.
		Offset = Vector3.new(0, -0.03, 0.03),
		Scale = Vector3.new(-0.1, 2, 0.75),
		-- Voice volume (AudioAnalyzer.RmsLevel) at which it starts to open and is fully open.
		Level = NumberRange.new(0.01, 0.12),
		CloseSpeed = 8, -- Per second: 8 closes it in 1/8 s
		BlendRate = 25, -- As BlendRate above, but quick enough to follow syllables
		SimulatedSyllables = 4, -- Per second, for the bots' pretend talk in the dev tools
	}),
})
