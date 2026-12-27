--!strict
-- Keeps a held survivor in the monster's hand. Runs inside the simulation, on client and server.
--
-- Only the server decides who is held: GrabService writes HeldBy, HeldFrom and HeldTime. From there
-- both sides put the body in front of the monster on every step, so the held player's client
-- predicts the same place. The bodies are never welded: two joined characters would be one assembly
-- with two movement controllers.
-- This is where the body really is. What each player sees is drawn by GrabViewController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GrabConfig = require(ReplicatedStorage.Shared.Config.GrabConfig)
local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local MovementState = require(script.Parent.MovementState)

-- Name of the monster's character, or "" when nobody holds this one.
local HELD_BY_ATTRIBUTE = "HeldBy"
-- Where the body was when it was grabbed, from the monster's root part.
local HELD_FROM_ATTRIBUTE = "HeldFrom"
-- Seconds since then. Stops counting at GrabTime.
local HELD_TIME_ATTRIBUTE = "HeldTime"

local ROOT_NAME = "HumanoidRootPart"

local Carry = {}

Carry.Actions = {
	{
		Name = "GrabAction", -- Read by GrabService, on the server only
		Type = Enum.InputActionType.Bool,
		Keys = GrabConfig.Keys,
	},
}

local function smoothstep(alpha: number): number
	return alpha * alpha * (3 - 2 * alpha)
end

-- Rays see what a character would collide with: the map, but no other characters.
function Carry.MakeRaycastParams(excluded: { Instance }): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excluded
	params.RespectCanCollide = true
	params.CollisionGroup = MovementConfig.Collision.PlayerGroup
	return params
end

function Carry.IsHeld(root: BasePart): boolean
	local name = MovementState.Get(root, HELD_BY_ATTRIBUTE)
	return name ~= nil and name ~= ""
end

-- The character that holds this one. nil if nobody does, or if it is not here.
function Carry.GetCarrier(root: BasePart): Model?
	local name: unknown = MovementState.Get(root, HELD_BY_ATTRIBUTE)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	-- Bots are not under Players.
	local player = Players:FindFirstChild(name) :: Player?
	local character = if player then player.Character else workspace:FindFirstChild(name)
	return character :: Model?
end

function Carry.GetHeldFrom(root: BasePart): CFrame
	return (MovementState.Get(root, HELD_FROM_ATTRIBUTE) :: CFrame?) or CFrame.identity
end

-- How far a grab has got, from 0 to 1.
function Carry.GetProgress(heldTime: number): number
	return smoothstep(math.clamp(heldTime / GrabConfig.Timing.GrabTime, 0, 1))
end

-- Where a body in the hand belongs: in front of the monster and facing it, closer if a wall is in
-- the way. minDistance: never closer than this, only for drawing.
function Carry.GetHoldCFrame(carrierRoot: BasePart, minDistance: number?): CFrame
	local config = GrabConfig.Hold
	local flatLook = carrierRoot.CFrame.LookVector * Vector3.new(1, 0, 1)
	local look = if flatLook.Magnitude > 0 then flatLook.Unit else -Vector3.zAxis
	local frame = CFrame.lookAlong(carrierRoot.Position, look)
	local origin = frame:PointToWorldSpace(Vector3.new(config.Offset.X, config.Offset.Y, 0))

	local distance = -config.Offset.Z
	local params = Carry.MakeRaycastParams({ carrierRoot.Parent :: Instance })
	local hit = workspace:Spherecast(origin, config.Radius, look * distance, params)
	if hit then
		distance = math.max(hit.Distance, minDistance or 0)
	end

	-- Turned toward the middle of the monster, not toward its shoulder.
	local toCarrier = frame:VectorToWorldSpace(
		Vector3.new(-config.Offset.X, 0, math.max(distance, config.MinDrawnDistance))
	)
	return CFrame.lookAlong(origin + look * distance, toCarrier)
end

-- The next two are for GrabService, from inside the simulation.

function Carry.Begin(root: BasePart, carrierName: string, heldFrom: CFrame)
	MovementState.Set(root, HELD_FROM_ATTRIBUTE, heldFrom)
	MovementState.Set(root, HELD_TIME_ATTRIBUTE, 0)
	MovementState.Set(root, HELD_BY_ATTRIBUTE, carrierName)
end

-- The body drops from where it is, without the monster's speed.
function Carry.End(root: BasePart)
	MovementState.Set(root, HELD_BY_ATTRIBUTE, "")
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

-- One step of a held body, player or bot. Does nothing if nobody holds it.
function Carry.Simulate(root: BasePart, deltaTime: number)
	local carrier = Carry.GetCarrier(root)
	local carrierRoot = carrier and carrier:FindFirstChild(ROOT_NAME) :: BasePart?
	if not carrierRoot then
		return
	end
	local grabTime = GrabConfig.Timing.GrabTime
	local heldTime = (MovementState.Get(root, HELD_TIME_ATTRIBUTE) :: number?) or 0
	if heldTime < grabTime then
		heldTime = math.min(heldTime + deltaTime, grabTime)
		MovementState.Set(root, HELD_TIME_ATTRIBUTE, heldTime)
	end

	local from = carrierRoot.CFrame * Carry.GetHeldFrom(root)
	root.CFrame = from:Lerp(Carry.GetHoldCFrame(carrierRoot), Carry.GetProgress(heldTime))
	-- Physics moves it once more after this: along with the monster, and with gravity cancelled.
	root.AssemblyLinearVelocity = carrierRoot.AssemblyLinearVelocity + Vector3.yAxis * workspace.Gravity * deltaTime
	root.AssemblyAngularVelocity = Vector3.zero
end

function Carry.SimulatePlayer(_player: Player, _humanoid: Humanoid, root: BasePart, _context: Instance, deltaTime: number)
	Carry.Simulate(root, deltaTime)
end

return Carry
