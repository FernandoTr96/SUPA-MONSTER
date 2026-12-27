--!strict
-- A copy of a held survivor, with the hand that holds them and, if asked for, the monster's arm.
-- Client-only and cosmetic: anchored parts, placed on every frame by GrabViewController. Copies are
-- used so that each player can be shown the body where their own view needs it, without touching the
-- real characters, which belong to the simulation.
--
-- Body frame: the frame of the survivor's root part, facing the monster.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GrabConfig = require(ReplicatedStorage.Shared.Config.GrabConfig)
local MonsterSkinConfig = require(ReplicatedStorage.Shared.Config.MonsterSkinConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local ArmSolver = require(script.Parent.ArmSolver)

local MODEL_NAME = "HeldBody"
local HEAD_NAME = "Head"
local TORSO_NAME = "UpperTorso"
local MIN_LENGTH = 1e-3

type Piece = {
	Part: BasePart,
	Limb: string, -- Body part it moves with
	Offset: CFrame,
	Size: Vector3,
	Mesh: SpecialMesh?,
	SourceMesh: SpecialMesh?, -- Of the real face, animated by FaceController
}

export type HeldBody = {
	Model: Model,
	Monkey: { Piece },
	Grip: { Piece },
	Arm: { Piece },
	Scale: number, -- Size the parts have now
}

local HeldBody = {}

local MONSTER_SCALE =
	Vector3.new(RoleConfig.MonsterBody.WidthScale, RoleConfig.MonsterBody.HeightScale, RoleConfig.MonsterBody.DepthScale)

local function setUpPart(part: BasePart, castsShadow: boolean)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = part.CastShadow and castsShadow
	part.LocalTransparencyModifier = 0
end

-- Copies of the skin's shapes that the filter accepts.
local function copyShapes(skin: Instance, parent: Model, castsShadow: boolean, accepts: (name: string, limb: string) -> boolean): { Piece }
	local pieces: { Piece } = {}
	for _, source in skin:GetChildren() do
		local weld = source:FindFirstChildOfClass("Weld")
		local bodyPart = weld and weld.Part0
		if not source:IsA("BasePart") or not weld or not bodyPart or not accepts(source.Name, bodyPart.Name) then
			continue
		end
		local part = source:Clone()
		local copiedWeld = part:FindFirstChildOfClass("Weld")
		if copiedWeld then
			copiedWeld:Destroy()
		end
		setUpPart(part, castsShadow)
		part.Parent = parent
		table.insert(pieces, {
			Part = part,
			Limb = bodyPart.Name,
			Offset = weld.C0,
			Size = source.Size,
			Mesh = part:FindFirstChildOfClass("SpecialMesh"),
			SourceMesh = if bodyPart.Name == HEAD_NAME then source:FindFirstChildOfClass("SpecialMesh") else nil,
		})
	end
	return pieces
end

local function buildGrip(parent: Model, castsShadow: boolean): { Piece }
	local pieces: { Piece } = {}
	for _, shape in GrabConfig.Grip.Shapes do
		local part = Instance.new("Part")
		part.Name = shape.Name
		part.Size = shape.Size
		part.Color = MonsterSkinConfig.Colors[shape.Tint]
		part.Material = MonsterSkinConfig.Materials[shape.Tint]
		setUpPart(part, castsShadow)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		part.Parent = parent

		local rotation = shape.Rotation or Vector3.zero
		table.insert(pieces, {
			Part = part,
			Limb = shape.Attach,
			Offset = CFrame.new(shape.Offset)
				* CFrame.Angles(math.rad(rotation.X), math.rad(rotation.Y), math.rad(rotation.Z)),
			Size = shape.Size,
		})
	end
	return pieces
end

-- monkeySkin: the survivor's skin model. isOwnBody: seen from inside, by the held player, so
-- without head or arms (the first-person arms are theirs). monsterSkin: to draw its right arm too.
function HeldBody.new(monkeySkin: Instance, isOwnBody: boolean, monsterSkin: Instance?): HeldBody
	local model = Instance.new("Model")
	model.Name = MODEL_NAME
	local castsShadow = monsterSkin ~= nil -- Not in the monster's own view, where all of it is smaller

	local monkey = copyShapes(monkeySkin, model, castsShadow, function(_, limb)
		return not isOwnBody or limb == TORSO_NAME
	end)
	local arm: { Piece } = {}
	if monsterSkin then
		arm = copyShapes(monsterSkin, model, castsShadow, function(name, limb)
			return HeldBody.IsMonsterArm(limb) and not GrabConfig.MonsterArm.HandShapes[name]
		end)
	end
	local grip = buildGrip(model, castsShadow)
	model.Parent = Workspace
	return { Model = model, Monkey = monkey, Grip = grip, Arm = arm, Scale = 1 }
end

function HeldBody.IsMonsterArm(limb: string): boolean
	return limb == "RightUpperArm" or limb == "RightLowerArm"
end

function HeldBody.Destroy(body: HeldBody)
	body.Model:Destroy()
end

-- Both arms thrown up and flailing, the head shaking. Frames of the body parts in the body frame.
local function getMonkeyLimbs(clock: number): { [string]: CFrame }
	local pose = GrabConfig.MonkeyPose
	local shake = math.sin(clock * pose.HeadShakeSpeed * 2 * math.pi) * pose.HeadShake
	local limbs = {
		[TORSO_NAME] = CFrame.new(pose.Torso),
		[HEAD_NAME] = CFrame.new(pose.Neck) * CFrame.Angles(0, math.rad(shake), 0) * CFrame.new(pose.HeadFromNeck),
	}
	for side, prefix in { [1] = "Right", [-1] = "Left" } do
		local mirror = Vector3.new(side, 1, 1)
		local flail = math.sin(clock * pose.FlailSpeed * 2 * math.pi + side) * pose.Flail
		local upper = CFrame.new(pose.Shoulder * mirror)
			* CFrame.Angles(0, 0, math.rad(pose.ArmRaise + flail) * side)
			* CFrame.new(-pose.UpperTop * mirror)
		local lower = upper
			* CFrame.new(pose.UpperBottom * mirror)
			* CFrame.Angles(0, 0, math.rad(pose.ElbowBend - flail) * side)
			* CFrame.new(-pose.LowerTop * mirror)
		limbs[prefix .. "UpperArm"] = upper
		limbs[prefix .. "LowerArm"] = lower
	end
	return limbs
end

local function scaleFrame(frame: CFrame, scale: number): CFrame
	return frame.Rotation + frame.Position * scale
end

-- A bone's frame: its top at one point, its length (-Y) toward another.
local function getBoneFrame(top: Vector3, bottom: Vector3, right: Vector3): CFrame
	local along = top - bottom
	local up = if along.Magnitude > MIN_LENGTH then along.Unit else Vector3.yAxis
	local side = right - up * right:Dot(up)
	return CFrame.fromMatrix(top, if side.Magnitude > MIN_LENGTH then side.Unit else up:Cross(Vector3.zAxis).Unit, up)
end

local function setScale(body: HeldBody, scale: number)
	if body.Scale == scale then
		return
	end
	body.Scale = scale
	for _, pieces in { body.Monkey, body.Grip } do
		for _, piece in pieces do
			piece.Part.Size = piece.Size * scale
		end
	end
end

local function copyFace(body: HeldBody)
	for _, piece in body.Monkey do
		local mesh, source = piece.Mesh, piece.SourceMesh
		if mesh and source then
			mesh.Scale = source.Scale
			mesh.Offset = source.Offset * body.Scale
		end
	end
end

-- Where the wrist belongs for a body at this frame and size, in world space.
function HeldBody.GetWrist(frame: CFrame, scale: number): Vector3
	return frame * (GrabConfig.Grip.Wrist * scale)
end

-- frame: the body frame in world space. wrist: where the wrist really is. The hand stays on it, so
-- while the body is still on its way the arm reaches out and the hand is not left behind.
function HeldBody.Place(body: HeldBody, frame: CFrame, scale: number, wrist: Vector3, clock: number)
	setScale(body, scale)
	copyFace(body)

	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	local limbs = getMonkeyLimbs(clock)
	for _, piece in body.Monkey do
		table.insert(parts, piece.Part)
		table.insert(cframes, frame * scaleFrame((limbs[piece.Limb] or limbs[TORSO_NAME]) * piece.Offset, scale))
	end
	local gripFrame = frame + (wrist - HeldBody.GetWrist(frame, scale))
	for _, piece in body.Grip do
		table.insert(parts, piece.Part)
		table.insert(cframes, gripFrame * scaleFrame(piece.Offset, scale))
	end
	Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Bends the copy of the monster's right arm toward the wrist. torso: the monster's upper torso.
-- Returns where the wrist really gets, in world space.
function HeldBody.PlaceArm(body: HeldBody, torso: BasePart, wrist: Vector3): Vector3
	local config = GrabConfig.MonsterArm
	local upperTop = config.UpperTop * MONSTER_SCALE
	local lowerTop = config.LowerTop * MONSTER_SCALE
	local upperLength = (upperTop - config.UpperBottom * MONSTER_SCALE).Magnitude
	local lowerLength = (lowerTop - config.LowerBottom * MONSTER_SCALE).Magnitude

	local shoulder = torso.CFrame * (config.Shoulder * MONSTER_SCALE)
	local hint = torso.CFrame:VectorToWorldSpace(config.ElbowHint)
	local elbow, reached = ArmSolver.Solve(shoulder, wrist, hint, upperLength, lowerLength)

	local right = torso.CFrame.RightVector
	local upper = getBoneFrame(shoulder, elbow, right) * CFrame.new(-upperTop)
	local lower = getBoneFrame(elbow, reached, right) * CFrame.new(-lowerTop)
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for _, piece in body.Arm do
		table.insert(parts, piece.Part)
		table.insert(cframes, (if piece.Limb == "RightUpperArm" then upper else lower) * piece.Offset)
	end
	Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	return reached
end

return HeldBody
