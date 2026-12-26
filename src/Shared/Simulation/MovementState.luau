--!strict
-- Where the movement state of a character lives: attributes on its Humanoid, which client and
-- server predict and roll back together with the body. The simulation writes them; everything else
-- only reads.
--
-- Not on the root part: Roblox's Animate script keeps its own state there, and an instance holds
-- at most 1024 bytes of attributes. With both in one place Animate failed to save its state
-- ("Attribute total payload exceeds 1024 bytes").

local MovementState = {}

-- Remembered per root part, because the simulation reads and writes many values every step.
local humanoids: { [BasePart]: Humanoid } = setmetatable({}, { __mode = "k" }) :: any

local function getHumanoid(root: BasePart): Humanoid?
	local character = root.Parent
	local known = humanoids[root]
	if known and character and known.Parent == character then
		return known
	end
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoids[root] = humanoid
	end
	return humanoid
end

-- nil before the first write, or while the character has no Humanoid.
function MovementState.Get(root: BasePart, name: string): any
	local humanoid = getHumanoid(root)
	return if humanoid then humanoid:GetAttribute(name) else nil
end

-- Only from inside the simulation.
function MovementState.Set(root: BasePart, name: string, value: any)
	local humanoid = getHumanoid(root)
	if humanoid then
		humanoid:SetAttribute(name, value)
	end
end

return MovementState
