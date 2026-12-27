--!strict
-- A thrown survivor tumbles through the air with a trail. Client-only and cosmetic: the
-- real body flies upright (Thrown), so this hides its shapes and draws a turning copy at the same
-- place. Not for the thrown player: their camera is in the body.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MonkeySkinConfig = require(ReplicatedStorage.Shared.Config.MonkeySkinConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local ThrowEffectsConfig = require(ReplicatedStorage.Shared.Config.ThrowEffectsConfig)
local Thrown = require(ReplicatedStorage.Shared.Simulation.Thrown)

local RENDER_STEP_NAME = "ThrowFlight"
-- After GrabViewController (Camera + 1), which shows the real shapes again when the hold ends.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 2
local MODEL_NAME = "ThrownBody"
local ROOT_NAME = "HumanoidRootPart"
local TRAIL_SHAPE = "Chest"
local MIN_FLAT_SPEED = 1
local FULL_TURN = 2 * math.pi

type Piece = {
	Part: BasePart,
	Source: BasePart,
	Limb: BasePart,
	Offset: CFrame,
}

type Flight = {
	Root: BasePart,
	Skin: Instance,
	Copy: Model,
	Pieces: { Piece },
	Trail: Trail?,
	Axis: Vector3,
	Angle: number,
	-- After the hit:
	EndTime: number?,
	EndAngle: number,
}

local ThrowFlightController = {}

local localPlayer = Players.LocalPlayer
local started = false
local flights: { [Model]: Flight } = {}

local function createTrail(part: BasePart): Trail
	local config = ThrowEffectsConfig.Flight
	local top = Instance.new("Attachment")
	top.Position = Vector3.yAxis * config.TrailHalfWidth
	top.Parent = part
	local bottom = Instance.new("Attachment")
	bottom.Position = -Vector3.yAxis * config.TrailHalfWidth
	bottom.Parent = part

	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = config.TrailLifetime
	trail.Color = ColorSequence.new(config.TrailColor)
	trail.Transparency = NumberSequence.new(config.TrailTransparency, 1)
	trail.FaceCamera = true
	trail.Enabled = false
	trail.Parent = part
	return trail
end

local function copySkin(skin: Instance): (Model, { Piece }, Trail?)
	local model = Instance.new("Model")
	model.Name = MODEL_NAME
	local pieces: { Piece } = {}
	local trail: Trail? = nil
	for _, source in skin:GetChildren() do
		local weld = source:FindFirstChildOfClass("Weld")
		local limb = weld and weld.Part0
		if not source:IsA("BasePart") or not weld or not limb then
			continue
		end
		local part = source:Clone()
		local copiedWeld = part:FindFirstChildOfClass("Weld")
		if copiedWeld then
			copiedWeld:Destroy()
		end
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.LocalTransparencyModifier = 0
		part.Parent = model
		if part.Name == TRAIL_SHAPE then
			trail = createTrail(part)
		end
		table.insert(pieces, { Part = part, Source = source, Limb = limb, Offset = weld.C0 })
	end
	return model, pieces, trail
end

local function beginFlight(root: BasePart, skin: Instance): Flight
	local copy, pieces, trail = copySkin(skin)
	return {
		Root = root,
		Skin = skin,
		Copy = copy,
		Pieces = pieces,
		Trail = trail,
		Axis = Vector3.xAxis,
		Angle = 0,
		EndAngle = 0,
	}
end

local function removeFlight(character: Model)
	local flight = flights[character]
	flights[character] = nil
	flight.Copy:Destroy()
	-- Caught in the air: GrabViewController hides them now.
	if not CollectionService:HasTag(character, RoleConfig.HeldTag) then
		for _, piece in flight.Pieces do
			piece.Source.LocalTransparencyModifier = 0
		end
	end
end

local function updateFlying(flight: Flight, deltaTime: number)
	local config = ThrowEffectsConfig.Flight
	local velocity = flight.Root.AssemblyLinearVelocity
	local speed = velocity.Magnitude
	flight.EndTime = nil -- Launched again by another hit
	-- Forward, over its own head.
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	if flat.Magnitude > MIN_FLAT_SPEED then
		flight.Axis = Vector3.yAxis:Cross(flat.Unit)
	end
	flight.Angle = (flight.Angle + speed * config.TurnsPerStud * FULL_TURN * deltaTime) % FULL_TURN
	if flight.Trail then
		flight.Trail.Enabled = speed >= config.TrailMinSpeed
	end
end

-- Comes upright the short way. False when done.
local function updateEnding(flight: Flight, deltaTime: number): boolean
	local endTime = flight.EndTime
	if not endTime then
		endTime = 0
		flight.EndAngle = flight.Angle
		if flight.Trail then
			flight.Trail.Enabled = false
		end
	end
	local time = (endTime :: number) + deltaTime
	flight.EndTime = time

	local progress = math.min(time / ThrowEffectsConfig.Flight.SettleTime, 1)
	local target = if flight.EndAngle > math.pi then FULL_TURN else 0
	flight.Angle = flight.EndAngle + (target - flight.EndAngle) * progress
	return progress < 1
end

local function draw(flight: Flight)
	local copy = flight.Copy
	local center = flight.Root.Position
	local turn = CFrame.new(center) * CFrame.fromAxisAngle(flight.Axis, flight.Angle) * CFrame.new(-center)
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for _, piece in flight.Pieces do
		piece.Source.LocalTransparencyModifier = 1
		table.insert(parts, piece.Part)
		table.insert(cframes, turn * piece.Limb.CFrame * piece.Offset)
	end
	Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	if not copy.Parent then
		copy.Parent = Workspace -- Only once it is in its place
	end
end

local function findNewFlights()
	local characters: { Instance } = CollectionService:GetTagged(RoleConfig.SurvivorBotTag)
	for _, player in Players:GetPlayers() do
		if player ~= localPlayer and player.Character then
			table.insert(characters, player.Character)
		end
	end
	for _, character in characters do
		local root = character:FindFirstChild(ROOT_NAME)
		local skin = character:FindFirstChild(MonkeySkinConfig.ModelName)
		if
			character:IsA("Model")
			and not flights[character]
			and skin
			and root
			and root:IsA("BasePart")
			and character:IsDescendantOf(Workspace)
			and Thrown.IsThrown(root)
		then
			flights[character] = beginFlight(root, skin)
		end
	end
end

local function onRenderStep(deltaTime: number)
	findNewFlights()
	for character, flight in table.clone(flights) do
		if
			not flight.Root:IsDescendantOf(Workspace)
			or not flight.Skin:IsDescendantOf(Workspace)
			or CollectionService:HasTag(character, RoleConfig.HeldTag)
		then
			removeFlight(character)
			continue
		end
		if Thrown.IsThrown(flight.Root) then
			updateFlying(flight, deltaTime)
		elseif not updateEnding(flight, deltaTime) then
			removeFlight(character)
			continue
		end
		draw(flight)
	end
end

function ThrowFlightController.Start()
	if started then
		return
	end
	started = true
	RunService:BindToRenderStep(RENDER_STEP_NAME, RENDER_PRIORITY, onRenderStep)
end

return ThrowFlightController
