--!strict
-- Loads and removes the match map and places players in it. Used by MatchService; BotService
-- only asks it for spawns.
--
-- How to add a real map, in Studio:
--   1. Put a Model or Folder in ServerStorage.Maps, named after its Id in MatchConfig.Maps.
--   2. Inside it, add a Folder named "Spawns" with one Part per player (MatchConfig.MaxPlayers),
--      each named "Spawn". Players stand on top of the part, facing its front. Anchor them.
-- The map can be built anywhere: the clone is moved to MAP_POSITION. SpawnLocations inside a map
-- are turned off, because Roblox would also use them on its own. A map that is missing or has no
-- parts is replaced by an empty placeholder.
--
-- While a map is open, one loop looks for living characters outside it and brings them in. That
-- covers the start of the match, late arrivals, respawns and anyone who gets out of the map.
--
-- The monster and the survivors get spawns at least MatchConfig.MonsterSpawnDistance apart, or as
-- far apart as a small map allows.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)

type Role = RoleConfig.Role

local MAPS_FOLDER_NAME = "Maps"
local SPAWNS_FOLDER_NAME = "Spawns"
local SPAWN_NAME = "Spawn"
local LOADED_MAP_NAME = "LoadedMap"
-- The movement test area saved in the place, and the ground it stands on.
local TEST_AREA_NAME = "MovementTestArea"
local TEST_GROUND_NAME = "Baseplate"
local TEST_GROUND_MARGIN = 60 -- Of free ground around the area

-- Center of the bottom of the map. Far from the scene saved in the place, but close enough to
-- the origin for physics to stay precise.
local MAP_POSITION = Vector3.new(5000, 0, 0)
-- A character farther than this outside the map's bounding box is brought back.
local MAP_MARGIN = 100

local PLACEMENT_INTERVAL = 0.25
-- Longest wait for the destination to stream in on the player's device before moving them.
local STREAM_TIMEOUT = 2

local PLACEHOLDER_SIZE = 400
local PLACEHOLDER_THICKNESS = 4
local PLACEHOLDER_SPAWN_RADIUS = 60
local PLACEHOLDER_WALL_SHADE = 0.4 -- How far the wall color goes from the floor color to black
local WALL_HEIGHT_SAFETY = 1.5
local SPAWN_MARKER_SIZE = Vector3.new(4, 0.2, 4)

-- Used when a map has no spawns.
local FALLBACK_RADIUS_FRACTION = 0.25 -- Of the map's shorter side
local FALLBACK_RAY_MARGIN = 10
local FALLBACK_PLATFORM_SIZE = Vector3.new(40, 2, 40)
local FALLBACK_PLATFORM_RADIUS = 12

-- Starting area.
local START_SPREAD = 4 -- Players who share a SpawnLocation stand up to this far from its center
local START_FALLBACK = CFrame.new(0, 10, 0) -- When the place has no SpawnLocation

-- Studs. Smaller differences between two monster spawns are rounding, and count as a tie.
local SCORE_TOLERANCE = 1

local MIN_HIP_HEIGHT = 2 -- R6 rigs report a hip height of 0
local GROUND_CLEARANCE = 0.5

-- Who has a spawn: a player, or a bot's model.
type Occupant = Player | Model

type SpawnClaim = {
	Index: number, -- In LoadedMap.Spawns
	Role: Role, -- When it was claimed. A player's can change later
}

-- One loaded map. Replaced as a whole, so work left over from an old map can tell that it is old.
type LoadedMap = {
	Model: Model,
	Center: Vector3,
	Size: Vector3,
	Spawns: { CFrame }, -- Points on the ground, in random order
	MonsterSpawn: number, -- Kept free of survivors until a monster is in the map
	Claims: { [Occupant]: SpawnClaim },
	Placing: { [Player]: boolean },
	IsOpen: boolean,
}

local MapService = {}

local random = Random.new()
local loadedMap: LoadedMap? = nil

local function findMapInfo(mapId: string): MatchConfig.MapInfo?
	if mapId == MatchConfig.TestMap.Id then
		return MatchConfig.TestMap
	end
	for _, map in MatchConfig.Maps do
		if map.Id == mapId then
			return map
		end
	end
	return nil
end

-- Points on a flat circle, all facing its center.
local function getCirclePoints(center: Vector3, radius: number, count: number): { CFrame }
	local points = {}
	for index = 1, count do
		local angle = 2 * math.pi * index / count
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		table.insert(points, CFrame.lookAt(position, center))
	end
	return points
end

local function makePart(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.Concrete
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Worked out from the movement values, so that tuning them does not open a way out: a jump, a
-- full climb, the wall jumps and an air dash, all at their best.
local function getWallHeight(): number
	local jump = MovementConfig.Jump
	local climb = MovementConfig.Climb
	local wallJump = MovementConfig.WallJump
	local lowestGravity = math.min(jump.RiseGravity, jump.ApexGravity)
	local wallJumpRise = wallJump.MaxPerAirtime * wallJump.UpSpeed ^ 2 / (2 * lowestGravity)
	local airDashRise = MovementConfig.Dash.AirLift ^ 2 / (2 * lowestGravity)
	return (jump.Height + climb.Speed * climb.MaxTime + wallJumpRise + airDashRise) * WALL_HEIGHT_SAFETY
end

-- An empty walled floor.
local function buildPlaceholder(color: Color3): Model
	local model = Instance.new("Model")
	local thickness = PLACEHOLDER_THICKNESS
	makePart(
		"Floor",
		Vector3.new(PLACEHOLDER_SIZE, thickness, PLACEHOLDER_SIZE),
		CFrame.new(0, -thickness / 2, 0),
		color,
		model
	)

	local wallHeight = getWallHeight()
	local wallSize = Vector3.new(PLACEHOLDER_SIZE, wallHeight, thickness)
	local wallColor = color:Lerp(Color3.new(), PLACEHOLDER_WALL_SHADE)
	for side = 0, 3 do
		-- Inside the floor's edge, so the corners overlap and leave no gap.
		local offset = CFrame.new(0, wallHeight / 2, (PLACEHOLDER_SIZE - thickness) / 2)
		makePart("Wall", wallSize, CFrame.Angles(0, side * math.pi / 2, 0) * offset, wallColor, model)
	end

	local spawns = Instance.new("Folder")
	spawns.Name = SPAWNS_FOLDER_NAME
	spawns.Parent = model
	for _, point in getCirclePoints(Vector3.zero, PLACEHOLDER_SPAWN_RADIUS, MatchConfig.MaxPlayers) do
		local marker = makePart(SPAWN_NAME, SPAWN_MARKER_SIZE, point, color, spawns)
		marker.Transparency = 1
		marker.CanCollide = false
		marker.CanQuery = false
		marker.CanTouch = false
	end
	return model
end

-- A copy of the map from ServerStorage, or nil if there is nothing usable. Always wrapped in a
-- new Model, whose bounding box follows the world axes.
local function cloneRealMap(mapId: string): Model?
	local folder = ServerStorage:FindFirstChild(MAPS_FOLDER_NAME)
	local template = folder and folder:FindFirstChild(mapId)
	if not template and mapId == MatchConfig.TestMap.Id then
		template = workspace:FindFirstChild(TEST_AREA_NAME)
	end
	if not template then
		return nil
	end
	if not (template:IsA("Model") or template:IsA("Folder")) then
		warn(`[MapService] {template:GetFullName()} must be a Model or a Folder. Using a placeholder.`)
		return nil
	end
	if not template:FindFirstChildWhichIsA("BasePart", true) then
		warn(`[MapService] {template:GetFullName()} has no parts. Using a placeholder.`)
		return nil
	end
	local clone = template:Clone() :: Instance?
	if not clone then
		warn(`[MapService] {template:GetFullName()} is not Archivable. Using a placeholder.`)
		return nil
	end

	local model = Instance.new("Model")
	clone.Parent = model
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("SpawnLocation") then
			descendant.Enabled = false
		end
	end
	return model
end

-- The test area is not a full map: it stands on the place's baseplate, which is not copied.
local function addTestGround(model: Model, color: Color3)
	local boxCFrame, size = model:GetBoundingBox()
	local center = boxCFrame.Position
	local groundTop = center.Y - size.Y / 2
	local baseplate = workspace:FindFirstChild(TEST_GROUND_NAME)
	if baseplate and baseplate:IsA("BasePart") then
		groundTop = baseplate.Position.Y + baseplate.Size.Y / 2
	end
	makePart(
		"Ground",
		Vector3.new(size.X + 2 * TEST_GROUND_MARGIN, PLACEHOLDER_THICKNESS, size.Z + 2 * TEST_GROUND_MARGIN),
		CFrame.new(center.X, groundTop - PLACEHOLDER_THICKNESS / 2, center.Z),
		color,
		model
	)
end

-- Keeps only the direction something faces on the ground, so nobody spawns tilted.
local function flatten(position: Vector3, look: Vector3): CFrame
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 0.01 then
		return CFrame.new(position)
	end
	return CFrame.lookAt(position, position + flatLook)
end

local function getTopOf(part: BasePart): CFrame
	return flatten(part.Position + Vector3.yAxis * part.Size.Y / 2, part.CFrame.LookVector)
end

local function findSpawns(model: Model): { CFrame }
	local spawns = {}
	local folder = model:FindFirstChild(SPAWNS_FOLDER_NAME, true)
	if folder then
		for _, child in folder:GetChildren() do
			if child.Name == SPAWN_NAME and child:IsA("BasePart") then
				table.insert(spawns, getTopOf(child))
			end
		end
	end
	return spawns
end

-- For a map without spawns: points on whatever the map has around its center, or else on a
-- platform added on top of it. The map must already be in Workspace.
local function makeFallbackSpawns(model: Model, center: Vector3, size: Vector3): { CFrame }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { model }
	params.RespectCanCollide = true

	local spawns = {}
	local top = center + Vector3.yAxis * (size.Y / 2 + FALLBACK_RAY_MARGIN)
	local down = -Vector3.yAxis * (size.Y + 2 * FALLBACK_RAY_MARGIN)
	local radius = math.min(size.X, size.Z) * FALLBACK_RADIUS_FRACTION
	for _, point in getCirclePoints(top, radius, MatchConfig.MaxPlayers) do
		local hit = workspace:Raycast(point.Position, down, params)
		if hit then
			table.insert(spawns, flatten(hit.Position, point.LookVector))
		end
	end
	if #spawns > 0 then
		return spawns
	end

	local platform =
		makePart("FallbackSpawnPlatform", FALLBACK_PLATFORM_SIZE, CFrame.new(top), Color3.new(0.5, 0.5, 0.5), model)
	return getCirclePoints(getTopOf(platform).Position, FALLBACK_PLATFORM_RADIUS, MatchConfig.MaxPlayers)
end

-- The root part of a character that can be moved now, or nil if it is missing, dead or loading.
local function getLivingRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	if not character or not character:IsDescendantOf(workspace) then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not humanoid or humanoid.Health <= 0 or not root then
		return nil, nil
	end
	return root, humanoid
end

-- Puts a living character standing on a ground point. Movement attributes are left alone: under
-- Server Authority only the simulation may write them, and their timers run out by themselves.
local function moveCharacter(player: Player, ground: CFrame): boolean
	local root, humanoid = getLivingRoot(player)
	local character = player.Character
	if not root or not humanoid or not character then
		return false
	end
	local height = root.Size.Y / 2 + math.max(humanoid.HipHeight, MIN_HIP_HEIGHT) + GROUND_CLEARANCE
	-- The model's pivot is not always the root part, so keep the offset between them.
	local pivotOffset = root.CFrame:ToObjectSpace(character:GetPivot())
	character:PivotTo((ground + Vector3.yAxis * height) * pivotOffset)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	return true
end

-- Asks for the area to be sent to the player's device. Yields.
local function streamAround(player: Player, position: Vector3)
	if not workspace.StreamingEnabled then
		return
	end
	local ok, problem = pcall(function()
		player:RequestStreamAroundAsync(position, STREAM_TIMEOUT)
	end)
	-- A failure only means that the area shows up later.
	if not ok and player.Parent == Players then
		warn(`[MapService] Could not stream the destination for {player.Name}: {problem}`)
	end
end

local function isInsideMap(map: LoadedMap, position: Vector3): boolean
	local offset = position - map.Center
	local limit = map.Size / 2 + Vector3.one * MAP_MARGIN
	return math.abs(offset.X) <= limit.X and math.abs(offset.Y) <= limit.Y and math.abs(offset.Z) <= limit.Z
end

-- The spawn with the most room around it. Spawns are shuffled, so ties are decided at random.
local function findMonsterSpawn(spawns: { CFrame }): number
	local best, bestScore = 1, -1
	for index, spawn in spawns do
		local score = 0
		for _, other in spawns do
			score += math.min((other.Position - spawn.Position).Magnitude, MatchConfig.MonsterSpawnDistance)
		end
		if score > bestScore + SCORE_TOLERANCE then
			best, bestScore = index, score
		end
	end
	return best
end

local function isGone(occupant: Occupant): boolean
	if occupant:IsA("Player") then
		return occupant.Parent ~= Players
	end
	return occupant.Parent == nil
end

-- Where someone with a spawn is now, or the spawn itself while they are on their way to it.
local function getOccupantPosition(map: LoadedMap, occupant: Occupant, claim: SpawnClaim): Vector3
	local position: Vector3? = nil
	if occupant:IsA("Player") then
		local root = getLivingRoot(occupant)
		position = if root then root.Position else nil
	else
		position = occupant:GetPivot().Position
	end
	return if position and isInsideMap(map, position) then position else map.Spawns[claim.Index].Position
end

-- Positions of everyone with a role, except one.
local function getPositions(map: LoadedMap, role: Role, except: Occupant): { Vector3 }
	local positions = {}
	for occupant, claim in map.Claims do
		local currentRole = if occupant:IsA("Player") then RoleConfig.GetRole(occupant) else claim.Role
		if occupant ~= except and currentRole == role and not isGone(occupant) then
			table.insert(positions, getOccupantPosition(map, occupant, claim))
		end
	end
	return positions
end

-- For each spawn, how far the nearest of these positions is.
local function getClearances(map: LoadedMap, positions: { Vector3 }): { number }
	local clearances = {}
	for index, spawn in map.Spawns do
		local nearest = math.huge
		for _, position in positions do
			nearest = math.min(nearest, (position - spawn.Position).Magnitude)
		end
		clearances[index] = nearest
	end
	return clearances
end

-- The reserved spawn, unless a survivor is near it: then the one farthest from all survivors.
local function chooseMonsterSpawn(map: LoadedMap, occupant: Occupant): number
	local clearances = getClearances(map, getPositions(map, "Survivor", occupant))
	local best = map.MonsterSpawn
	if clearances[best] < MatchConfig.MonsterSpawnDistance then
		for index, clearance in clearances do
			if clearance > clearances[best] then
				best = index
			end
		end
	end
	return best
end

-- The least used spawn among those far enough from the monster. Two survivors only share one if
-- there are too few.
local function chooseSurvivorSpawn(map: LoadedMap, occupant: Occupant): number
	local monsters = getPositions(map, "Monster", occupant)
	if #monsters == 0 then
		table.insert(monsters, map.Spawns[map.MonsterSpawn].Position)
	end
	local clearances = getClearances(map, monsters)
	-- In a small map, the farther half of the spawns is used whatever the distance.
	local sorted = table.clone(clearances)
	table.sort(sorted)
	local minClearance = math.min(MatchConfig.MonsterSpawnDistance, sorted[math.ceil(#sorted / 2)])

	local uses = table.create(#map.Spawns, 0)
	for other, claim in map.Claims do
		if other ~= occupant and not isGone(other) then
			uses[claim.Index] += 1
		end
	end
	local best: number? = nil
	for index, clearance in clearances do
		if clearance >= minClearance and (not best or uses[index] < uses[best]) then
			best = index
		end
	end
	return best or 1
end

-- Chosen again each time someone enters the map, because everyone else has moved.
local function claimSpawn(map: LoadedMap, occupant: Occupant, role: Role): CFrame
	local index = if role == "Monster" then chooseMonsterSpawn(map, occupant) else chooseSurvivorSpawn(map, occupant)
	map.Claims[occupant] = { Index = index, Role = role }
	return map.Spawns[index]
end

-- Yields while the map streams in, but never longer than STREAM_TIMEOUT.
local function bringIntoMap(map: LoadedMap, player: Player)
	map.Placing[player] = true
	local role = RoleConfig.GetRole(player)
	local ground = claimSpawn(map, player, role)

	local isStreamed = false
	task.spawn(function()
		streamAround(player, ground.Position)
		isStreamed = true
	end)
	local deadline = os.clock() + STREAM_TIMEOUT
	while not isStreamed and os.clock() < deadline do
		task.wait()
	end

	map.Placing[player] = nil
	-- The map can be gone by now. If the character is, or it changed sides, the next pass tries again.
	if map.IsOpen and RoleConfig.GetRole(player) == role then
		moveCharacter(player, ground)
	end
end

local function runPlacement(map: LoadedMap)
	while map.IsOpen do
		for occupant in map.Claims do
			if isGone(occupant) then
				map.Claims[occupant] = nil
			end
		end
		for _, player in Players:GetPlayers() do
			local root = getLivingRoot(player)
			if root and not map.Placing[player] and not isInsideMap(map, root.Position) then
				task.spawn(bringIntoMap, map, player)
			end
		end
		task.wait(PLACEMENT_INTERVAL)
	end
end

-- Ground points of the starting area: the place's own SpawnLocations.
local function getStartSpawns(): { SpawnLocation }
	local spawns = {}
	for _, descendant in workspace:GetDescendants() do
		if descendant:IsA("SpawnLocation") and descendant.Enabled then
			table.insert(spawns, descendant)
		end
	end
	return spawns
end

local function getStartPoint(spawns: { SpawnLocation }, index: number): CFrame
	local center = START_FALLBACK
	local spread = START_SPREAD
	if #spawns > 0 then
		local location = spawns[(index - 1) % #spawns + 1]
		center = getTopOf(location)
		spread = math.min(spread, location.Size.X / 2, location.Size.Z / 2)
	end
	local angle = 2 * math.pi * index / MatchConfig.MaxPlayers
	return center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * spread
end

-- Does not yield, so the map can be removed right after. Dead or loading characters need
-- nothing: Roblox spawns them in the starting area.
local function returnToStart(map: LoadedMap)
	local spawns = getStartSpawns()
	if #spawns == 0 then
		warn("[MapService] The place has no enabled SpawnLocation. Returning players near the origin.")
	end
	local index = 0
	for occupant in map.Claims do
		if occupant:IsA("Player") then
			index += 1
			moveCharacter(occupant, getStartPoint(spawns, index))
		end
	end
end

-- Loads a map by its id in MatchConfig.Maps, replacing any loaded one. Players stay where they
-- are until Open. Does not yield.
function MapService.Load(mapId: string)
	MapService.Unload()

	local info = findMapInfo(mapId)
	assert(info, `[MapService] Unknown map id: {mapId}`)

	local model = cloneRealMap(mapId) or buildPlaceholder(info.PlaceholderColor)
	model.Name = LOADED_MAP_NAME
	model.WorldPivot = CFrame.identity -- Aligns the bounding box with the world axes
	if mapId == MatchConfig.TestMap.Id and model:FindFirstChild(TEST_AREA_NAME) then
		addTestGround(model, info.PlaceholderColor)
	end
	local boxCFrame, size = model:GetBoundingBox()
	local center = MAP_POSITION + Vector3.yAxis * size.Y / 2
	model:PivotTo(model:GetPivot() + (center - boxCFrame.Position))
	model.Parent = workspace

	local spawns = findSpawns(model)
	if #spawns == 0 then
		warn(`[MapService] {mapId} has no "{SPAWN_NAME}" parts in a "{SPAWNS_FOLDER_NAME}" folder. Using a fallback.`)
		spawns = makeFallbackSpawns(model, center, size)
	elseif #spawns < MatchConfig.MaxPlayers then
		warn(`[MapService] {mapId} has {#spawns} spawns for up to {MatchConfig.MaxPlayers} players. Some will share.`)
	end
	random:Shuffle(spawns)

	loadedMap = {
		Model = model,
		Center = center,
		Size = size,
		Spawns = spawns,
		MonsterSpawn = findMonsterSpawn(spawns),
		Claims = {},
		Placing = {},
		IsOpen = false,
	}
end

-- From now until Unload, everyone on the server belongs in the map. Choose the monster first, so
-- players go straight to the right spawn. Does not yield.
function MapService.Open()
	local map = loadedMap
	assert(map, "[MapService] Open needs a loaded map")
	if not map.IsOpen then
		map.IsOpen = true
		task.spawn(runPlacement, map)
	end
end

-- The ground point where a bot has to appear. Put its model in Workspace right after, without
-- yielding: one outside the game counts as gone. nil without a map.
function MapService.ClaimBotSpawn(model: Model, role: Role): CFrame?
	local map = loadedMap
	return if map then claimSpawn(map, model, role) else nil
end

-- Starts sending the starting area to the players' devices, shortly before Unload takes them
-- back there. Does not yield.
function MapService.PreloadStart()
	local position = getStartPoint(getStartSpawns(), 1).Position
	for _, player in Players:GetPlayers() do
		task.spawn(streamAround, player, position)
	end
end

-- Takes players back to the starting area and removes the map. Does nothing without a map.
-- Does not yield.
function MapService.Unload()
	local map = loadedMap
	if not map then
		return
	end
	loadedMap = nil
	if map.IsOpen then
		map.IsOpen = false
		returnToStart(map)
	end
	map.Model:Destroy()
end

return MapService
