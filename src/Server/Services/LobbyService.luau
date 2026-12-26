--!strict
-- The room where players walk around, talk and choose a match. Players also wait here inside a
-- match server until the vote is over. Owns where players spawn.
--
-- How to add a real lobby, in Studio: put a Model or Folder named "Lobby" in ServerStorage with
--   - at least one SpawnLocation,
--   - a Part named "PublicSpot" and a Part named "PrivateSpot". Each gets its prompt from here.
-- It can be built anywhere: the copy is moved to LobbyConfig.Position. Without it, or if something
-- is missing, a simple closed room is used.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local LobbyConfig = require(ReplicatedStorage.Shared.Config.LobbyConfig)
local UiTheme = require(ReplicatedStorage.Shared.Config.UiTheme)
local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local ServerKindService = require(script.Parent.ServerKindService)

type SpotKind = LobbyConfig.SpotKind

local LOBBY_NAME = "Lobby"
-- Read by LobbyMenuController to know which prompt was used.
local SPOT_ATTRIBUTE = "LobbySpot"

local WALL_THICKNESS = 4
local SPAWN_SIZE = Vector3.new(24, 1, 24)
local SPAWN_OFFSET = 30 -- From the center of the room, away from the spots
local SPOT_WALL_GAP = 10
local SPOT_SIZE = Vector3.new(6, 3.5, 2)
local SPOT_TRIM_HEIGHT = 0.3
local SIGN_SIZE = Vector3.new(16, 5, 0.5)
local SIGN_HEIGHT = 9
local SIGN_PIXELS_PER_STUD = 40
local LAMP_SIZE = Vector3.new(8, 0.5, 8)
local LAMP_OFFSET_FRACTION = 0.25 -- Of the room's width, from the center
local LAMP_RANGE = 60 -- The most a light allows

local SPOTS: { [SpotKind]: { PartName: string, Title: string, ActionText: string } } = {
	Public = { PartName = "PublicSpot", Title = "PUBLIC MATCH", ActionText = "Find a match" },
	Private = { PartName = "PrivateSpot", Title = "PRIVATE ROOM", ActionText = "Create or join" },
}

local LobbyService = {}

local started = false
local spotParts: { [SpotKind]: BasePart } = {}
local prompts: { ProximityPrompt } = {}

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

local function addSign(text: string, cframe: CFrame, parent: Instance)
	local sign = makePart("Sign", SIGN_SIZE, cframe, UiTheme.PanelColor, parent)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = SIGN_PIXELS_PER_STUD
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = UiTheme.FontBold
	label.Text = text
	label.TextColor3 = UiTheme.TextColor
	label.TextScaled = true
	label.Parent = gui
	gui.Parent = sign
end

-- A closed room centered on the origin with its floor at height 0: with a ceiling, climbing and
-- wall jumps cannot leave it. The spots are at the -Z wall, and players spawn looking at them.
local function buildPlaceholder(): Model
	local config = LobbyConfig.Placeholder
	local width, height = config.Width, config.Height
	local model = Instance.new("Model")

	local slab = Vector3.new(width, WALL_THICKNESS, width)
	makePart("Floor", slab, CFrame.new(0, -WALL_THICKNESS / 2, 0), config.FloorColor, model)
	makePart("Ceiling", slab, CFrame.new(0, height + WALL_THICKNESS / 2, 0), config.WallColor, model)
	for side = 0, 3 do
		local offset = CFrame.new(0, height / 2, (width - WALL_THICKNESS) / 2)
		local cframe = CFrame.Angles(0, side * math.pi / 2, 0) * offset
		makePart("Wall", Vector3.new(width, height, WALL_THICKNESS), cframe, config.WallColor, model)
	end

	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local offset = width * LAMP_OFFSET_FRACTION
			local position = Vector3.new(x * offset, height - LAMP_SIZE.Y / 2, z * offset)
			local lamp = makePart("Lamp", LAMP_SIZE, CFrame.new(position), config.LightColor, model)
			lamp.Material = Enum.Material.Neon
			local light = Instance.new("PointLight")
			light.Color = config.LightColor
			light.Brightness = config.LightBrightness
			light.Range = LAMP_RANGE
			light.Parent = lamp
		end
	end

	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Anchored = true
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0 -- No force field
	spawnLocation.Size = SPAWN_SIZE
	-- Sunk into the floor, with its top level with it.
	spawnLocation.CFrame = CFrame.new(0, -SPAWN_SIZE.Y / 2, SPAWN_OFFSET)
	spawnLocation.Transparency = 1
	spawnLocation.CanCollide = false
	spawnLocation.Parent = model

	-- Turned around, so the front of each spot and sign looks at the room.
	local facing = CFrame.Angles(0, math.pi, 0)
	local spotZ = -(width / 2 - SPOT_WALL_GAP)
	for kind, spot in SPOTS do
		local x = (if kind == "Public" then -1 else 1) * config.SpotSpacing / 2
		local base = CFrame.new(x, SPOT_SIZE.Y / 2, spotZ) * facing
		local part = makePart(spot.PartName, SPOT_SIZE, base, UiTheme.ButtonColor, model)
		part.Material = Enum.Material.Metal
		local trim = makePart(
			"Trim",
			Vector3.new(SPOT_SIZE.X, SPOT_TRIM_HEIGHT, SPOT_SIZE.Z),
			CFrame.new(x, SPOT_SIZE.Y + SPOT_TRIM_HEIGHT / 2, spotZ),
			UiTheme.AccentColor,
			model
		)
		trim.Material = Enum.Material.Neon
		local wallZ = -(width / 2 - WALL_THICKNESS - SIGN_SIZE.Z / 2)
		addSign(spot.Title, CFrame.new(x, SIGN_HEIGHT, wallZ) * facing, model)
	end
	return model
end

local function findSpot(model: Instance, kind: SpotKind): BasePart?
	local part = model:FindFirstChild(SPOTS[kind].PartName, true)
	return if part and part:IsA("BasePart") then part else nil
end

-- A copy of ServerStorage.Lobby in a new Model, or nil if there is none or it is incomplete.
local function cloneRealLobby(): Model?
	local template = ServerStorage:FindFirstChild(LOBBY_NAME)
	if not template then
		return nil
	end
	local model = Instance.new("Model")
	local clone = template:Clone() :: Instance?
	if clone then
		clone.Parent = model
	end
	if
		not findSpot(model, "Public")
		or not findSpot(model, "Private")
		or not model:FindFirstChildWhichIsA("SpawnLocation", true)
	then
		warn("[LobbyService] ServerStorage.Lobby needs a SpawnLocation, a PublicSpot and a PrivateSpot part. Using a simple room.")
		model:Destroy()
		return nil
	end
	return model
end

local function addPrompt(kind: SpotKind, part: BasePart)
	local config = LobbyConfig.Spots
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = SPOTS[kind].Title
	prompt.ActionText = SPOTS[kind].ActionText
	prompt.KeyboardKeyCode = config.KeyboardKey
	prompt.GamepadKeyCode = config.GamepadKey
	prompt.MaxActivationDistance = config.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute(SPOT_ATTRIBUTE, kind)
	prompt.Parent = part
	table.insert(prompts, prompt)
end

-- The spots only work while there is no room on this server, and never on a match server.
local function updatePrompts()
	local enabled = ServerKindService.GetKind() ~= "Match" and MatchState.GetPhase() == "Lobby"
	for _, prompt in prompts do
		prompt.Enabled = enabled
	end
end

-- Whether the player's character is at a spot. The server's check for lobby requests.
function LobbyService.IsAtSpot(player: Player, kind: SpotKind): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local part = spotParts[kind]
	if not root or not root:IsA("BasePart") or not part then
		return false
	end
	local limit = LobbyConfig.Spots.PromptDistance + LobbyConfig.Spots.CheckTolerance
	return (root.Position - part.Position).Magnitude <= limit
end

-- Needs MatchState. Run it before players get their first character where possible.
function LobbyService.Start()
	if started then
		return
	end
	started = true

	-- Only the lobby's own spawns count. The scene saved in the place keeps its parts.
	for _, descendant in workspace:GetDescendants() do
		if descendant:IsA("SpawnLocation") then
			descendant.Enabled = false
		end
	end

	local model = cloneRealLobby() or buildPlaceholder()
	model.Name = LOBBY_NAME
	model.WorldPivot = CFrame.identity
	if ServerStorage:FindFirstChild(LOBBY_NAME) then
		-- A real lobby can be anywhere, so move it by its center.
		model.WorldPivot = CFrame.new(model:GetBoundingBox().Position)
	end
	model:PivotTo(CFrame.new(LobbyConfig.Position))
	model.Parent = workspace

	for kind in SPOTS do
		local part = findSpot(model, kind)
		assert(part, `[LobbyService] The lobby has no {SPOTS[kind].PartName}`)
		spotParts[kind] = part
		addPrompt(kind, part)
	end
	updatePrompts()
	MatchState.GetFolder():GetAttributeChangedSignal("Phase"):Connect(updatePrompts)

	-- Anyone who already spawned did so in the place's scene.
	for _, player in Players:GetPlayers() do
		if player.Character then
			task.spawn(function()
				player:LoadCharacterAsync()
			end)
		end
	end
end

return LobbyService
