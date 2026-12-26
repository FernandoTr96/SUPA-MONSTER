--!strict
-- Tells whether the local player and a monster are face to face: the monster is in the player's
-- view, its body faces the player, and nothing solid is between them. Client-only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EyeContactConfig = require(ReplicatedStorage.Shared.Config.EyeContactConfig)
local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)

local EyeContact = {}

-- When each monster was last face to face with the player. Forgets monsters that are gone.
local lastContact: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any

local function isWithinAngle(direction: Vector3, target: Vector3, degrees: number): boolean
	if direction.Magnitude <= 0 or target.Magnitude <= 0 then
		return false
	end
	return direction.Unit:Dot(target.Unit) >= math.cos(math.rad(degrees))
end

-- Other characters do not block the view, the same as they do not block movement.
local function isViewClear(from: Vector3, to: Vector3, monster: Instance): boolean
	local ignored = { monster }
	local ownCharacter = Players.LocalPlayer.Character
	if ownCharacter then
		table.insert(ignored, ownCharacter)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignored
	params.RespectCanCollide = true
	params.CollisionGroup = MovementConfig.Collision.PlayerGroup
	return workspace:Raycast(from, to - from, params) == nil
end

local function isFaceToFace(monster: Instance, root: BasePart): boolean
	local camera = workspace.CurrentCamera
	if not camera then
		return false
	end
	local eye = camera.CFrame.Position
	local toPlayer = eye - root.Position
	-- Flat: a tall monster still faces a player who is far below its eyes.
	local flatFront = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if not isWithinAngle(flatFront, toPlayer * Vector3.new(1, 0, 1), EyeContactConfig.MonsterAngle) then
		return false
	end

	-- The head or the middle of the body is enough: up close, one of them may be out of view.
	local head = monster:FindFirstChild("Head")
	local points = { root.Position }
	if head and head:IsA("BasePart") then
		table.insert(points, head.Position)
	end
	for _, point in points do
		if
			isWithinAngle(camera.CFrame.LookVector, point - eye, EyeContactConfig.PlayerAngle)
			and isViewClear(eye, point, monster)
		then
			return true
		end
	end
	return false
end

function EyeContact.HasWith(monster: Instance, root: BasePart): boolean
	local now = os.clock()
	if isFaceToFace(monster, root) then
		lastContact[monster] = now
		return true
	end
	local last = lastContact[monster]
	return last ~= nil and now - last < EyeContactConfig.HoldTime
end

return EyeContact
