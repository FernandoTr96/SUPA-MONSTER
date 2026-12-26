--!strict
-- Detects the start of a dash (ground or jump-dash) from a character's movement state.
-- Client-only and read-only: it never writes movement state.
--
-- A new dash raises DashCooldownLeft from about 0 to a full MovementConfig.Dash.Cooldown. Smaller
-- rises, and rises too soon after the last detected start, come from prediction corrections
-- (rollback and resimulation) and must not count as a new dash. Because detection happens here,
-- outside the shared simulation, resimulated steps never replay effects.
--
-- Used by FirstPersonArmsController (dash pose), SpeedFovController (dash field of view kick)
-- DashSpeedLinesController (speed lines) and DashJumpSoundController (jump sound on a dash).
-- Each keeps its own detector.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local MovementState = require(ReplicatedStorage.Shared.Simulation.MovementState)

-- Written by the Dash simulation module (MovementState). Read only.
local DASH_COOLDOWN_LEFT_ATTRIBUTE = "DashCooldownLeft"
-- Fraction of the cooldown the attribute must rise by, and the minimum time between two starts.
-- Half of a full cooldown is well above correction noise and below a real dash's jump.
local DETECT_FRACTION = 0.5

export type Detector = {
	lastCooldownLeft: number?,
	lastStartAt: number,
}

local DashStartDetector = {}

function DashStartDetector.new(): Detector
	return {
		lastCooldownLeft = nil,
		lastStartAt = -math.huge,
	}
end

-- Forgets the last sample, e.g. on respawn. The next Update only takes a baseline.
function DashStartDetector.Reset(detector: Detector)
	detector.lastCooldownLeft = nil
	detector.lastStartAt = -math.huge
end

-- Call once per frame. `now` is any clock that only moves forward, in seconds. Returns true on
-- the frame a new dash is seen. The first sample after new() or Reset() never counts.
function DashStartDetector.Update(detector: Detector, root: BasePart, now: number): boolean
	local cooldownLeft = MovementState.Get(root, DASH_COOLDOWN_LEFT_ATTRIBUTE)
	if typeof(cooldownLeft) ~= "number" then
		return false
	end

	local threshold = MovementConfig.Dash.Cooldown * DETECT_FRACTION
	local lastCooldownLeft = detector.lastCooldownLeft
	detector.lastCooldownLeft = cooldownLeft

	local rose = lastCooldownLeft ~= nil and cooldownLeft > lastCooldownLeft + threshold
	if rose and now - detector.lastStartAt > threshold then
		detector.lastStartAt = now
		return true
	end
	return false
end

return DashStartDetector
