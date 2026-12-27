--!strict
-- A monkey that dies during a match, player or bot, leaves a loose body that flies on, collides and
-- stays until the match ends. It is separate from the character, which Roblox replaces on respawn.
--
-- The shapes move from the dead character's skin to a few invisible boxes, joined like a rag doll.
-- The boxes use the players' collision group: they collide with the map and nobody bumps into them.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MonkeyBodyConfig = require(ReplicatedStorage.Shared.Config.MonkeyBodyConfig)
local MonkeySkinConfig = require(ReplicatedStorage.Shared.Config.MonkeySkinConfig)
local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)

local TORSO_NAME = "UpperTorso"
local MIRROR = Vector3.new(-1, 1, 1)

type LooseBody = {
	Model: Model,
	Torso: BasePart,
	Boxes: { [string]: BasePart },
	Age: number,
	RestTime: number,
	LastVelocity: Vector3,
	LastHitAge: number,
}

local MonkeyBodyService = {}

local started = false
local impactRemote: RemoteEvent? = nil
local folder: Folder? = nil
local bodies: { Model } = {} -- Oldest first
local looseBodies: { [Model]: LooseBody } = {}

local function getPart(character: Instance, name: string): BasePart?
	local part = character:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else nil
end

-- Runs once, or once more for the left side.
local function forEachSide(name: string, run: (side: string?) -> ())
	run(nil)
	if string.find(name, "^Right") then
		run("Left")
	end
end

local function toSide(name: string, side: string?): string
	return if side then (string.gsub(name, "^Right", side)) else name
end

local function makeBox(limb: BasePart, size: Vector3, offset: Vector3): Part
	local box = Instance.new("Part")
	box.Name = limb.Name
	box.Size = size
	box.CFrame = limb.CFrame * CFrame.new(offset)
	box.Transparency = 1
	box.CastShadow = false
	box.CanTouch = false
	box.CollisionGroup = MovementConfig.Collision.PlayerGroup
	box.CustomPhysicalProperties =
		PhysicalProperties.new(MonkeyBodyConfig.Density, MonkeyBodyConfig.Friction, MonkeyBodyConfig.Elasticity)
	return box
end

local function makeBoxes(character: Model, model: Model): { [string]: BasePart }
	local boxes: { [string]: BasePart } = {}
	for _, piece in MonkeyBodyConfig.Pieces do
		forEachSide(piece.Limb, function(side)
			local limb = getPart(character, toSide(piece.Limb, side))
			if limb then
				local box = makeBox(limb, piece.Size, if side then piece.Offset * MIRROR else piece.Offset)
				box.Parent = model
				boxes[limb.Name] = box
			end
		end)
	end
	return boxes
end

local function addShapes(skin: Instance, boxes: { [string]: BasePart }, model: Model)
	for _, source in skin:GetChildren() do
		local sourceWeld = source:FindFirstChildOfClass("Weld")
		local limb = sourceWeld and sourceWeld.Part0
		local box = limb and boxes[limb.Name]
		if not source:IsA("BasePart") or not sourceWeld or not limb or not box then
			continue
		end
		local shape = source:Clone()
		local copiedWeld = shape:FindFirstChildOfClass("Weld")
		if copiedWeld then
			copiedWeld:Destroy()
		end
		local offset = box.CFrame:ToObjectSpace(limb.CFrame) * sourceWeld.C0
		shape.CFrame = box.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0 = box
		weld.Part1 = shape
		weld.C0 = offset
		weld.Parent = shape
		shape.Parent = model
	end
end

local function addJoints(character: Model, boxes: { [string]: BasePart }, model: Model)
	for _, joint in MonkeyBodyConfig.Joints do
		forEachSide(joint.Child, function(side)
			local limb = getPart(character, toSide(joint.Child, side))
			local child = limb and boxes[limb.Name]
			local parent = boxes[toSide(joint.Parent, side)]
			if not limb or not child or not parent then
				return
			end
			-- The first axis points along the child: the socket bends away from it.
			local point = limb.CFrame * (if side then joint.Point * MIRROR else joint.Point)
			local frame = CFrame.fromMatrix(point, limb.CFrame.UpVector * joint.Along, limb.CFrame.RightVector)
			local onParent = Instance.new("Attachment")
			onParent.CFrame = parent.CFrame:ToObjectSpace(frame)
			onParent.Parent = parent
			local onChild = Instance.new("Attachment")
			onChild.CFrame = child.CFrame:ToObjectSpace(frame)
			onChild.Parent = child

			local socket = Instance.new("BallSocketConstraint")
			socket.Attachment0 = onParent
			socket.Attachment1 = onChild
			socket.LimitsEnabled = true
			socket.UpperAngle = joint.Angle
			socket.MaxFrictionTorque = MonkeyBodyConfig.JointFriction
			socket.Parent = model
		end)
	end
end

-- The body of a character that has just died. It keeps its speed.
local function leaveBody(character: Model, humanoid: Humanoid, skin: Instance)
	local root = humanoid.RootPart
	local parent = folder
	if not root or not parent or not character:IsDescendantOf(workspace) then
		return
	end
	local model = Instance.new("Model")
	model.Name = MonkeyBodyConfig.Tag
	local boxes = makeBoxes(character, model)
	local torso = boxes[TORSO_NAME]
	if not torso then
		model:Destroy()
		return
	end
	addShapes(skin, boxes, model)
	addJoints(character, boxes, model)
	model.PrimaryPart = torso
	skin:Destroy()

	local velocity = root.AssemblyLinearVelocity
	CollectionService:AddTag(model, MonkeyBodyConfig.Tag)
	model.Parent = parent
	for _, box in boxes do
		box.AssemblyLinearVelocity = velocity
	end
	local axis = Vector3.yAxis:Cross(velocity)
	if axis.Magnitude > MonkeyBodyConfig.SpinMinSpeed then
		torso.AssemblyAngularVelocity = axis.Unit * MonkeyBodyConfig.DeathSpin
	end

	table.insert(bodies, model)
	looseBodies[model] = {
		Model = model,
		Torso = torso,
		Boxes = boxes,
		Age = 0,
		RestTime = 0,
		LastVelocity = velocity,
		LastHitAge = 0,
	}
	if #bodies > MonkeyBodyConfig.MaxCount then
		local oldest = table.remove(bodies, 1) :: Model
		looseBodies[oldest] = nil
		oldest:Destroy()
	end
end

local function freeze(body: LooseBody)
	looseBodies[body.Model] = nil
	for _, box in body.Boxes do
		box.Anchored = true
		box.CanCollide = false
	end
end

local function update(body: LooseBody, deltaTime: number)
	local config = MonkeyBodyConfig
	local torso = body.Torso
	if not torso:IsDescendantOf(workspace) then -- Fell out of the map
		looseBodies[body.Model] = nil
		return
	end
	local velocity = torso.AssemblyLinearVelocity
	local expected = body.LastVelocity - Vector3.yAxis * workspace.Gravity * deltaTime
	local change = velocity - expected
	body.LastVelocity = velocity
	body.Age += deltaTime
	if change.Magnitude >= config.HitSpeed and body.Age - body.LastHitAge >= config.HitInterval then
		body.LastHitAge = body.Age
		local normal = change.Unit
		if impactRemote then
			local position = torso.Position - normal * torso.Size.Z / 2
			impactRemote:FireAllClients(nil, position, normal, change.Magnitude * config.HitShare)
		end
	end

	body.RestTime = if velocity.Magnitude < config.RestSpeed then body.RestTime + deltaTime else 0
	if body.RestTime >= config.RestTime or body.Age >= config.MaxLooseTime then
		freeze(body)
	end
end

local function onSkinAdded(skin: Instance)
	local character = skin.Parent
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not character:IsA("Model") or not humanoid then
		return
	end
	-- By default a death breaks every joint, also those of the skin, whose shapes have no collision:
	-- the pieces would go through walls and floor.
	humanoid.BreakJointsOnDeath = false
	-- Not Died, which can come after a bot's character has already been removed.
	local connection: RBXScriptConnection? = nil
	connection = humanoid.HealthChanged:Connect(function(health)
		if health > 0 then
			return
		end
		if connection then
			connection:Disconnect()
			connection = nil
		end
		if MatchState.GetPhase() == "Playing" and skin.Parent == character then
			leaveBody(character, humanoid, skin)
		end
	end)
end

-- Removes every body. For MatchService, together with the map.
function MonkeyBodyService.Clear()
	for _, model in bodies do
		model:Destroy()
	end
	table.clear(bodies)
	table.clear(looseBodies)
end

function MonkeyBodyService.Start()
	if started then
		return
	end
	started = true
	impactRemote = Remotes.Get("ThrowImpact")
	local newFolder = Instance.new("Folder")
	newFolder.Name = MonkeyBodyConfig.FolderName
	newFolder.Parent = workspace
	folder = newFolder

	CollectionService:GetInstanceAddedSignal(MonkeySkinConfig.Tag):Connect(onSkinAdded)
	for _, skin in CollectionService:GetTagged(MonkeySkinConfig.Tag) do
		onSkinAdded(skin)
	end
	RunService.Heartbeat:Connect(function(deltaTime)
		for _, body in table.clone(looseBodies) do
			update(body, deltaTime)
		end
	end)
end

return MonkeyBodyService
