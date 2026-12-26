--!strict
-- Test tools for the game's owner: a spot in the lobby that only they get, test matches with bots
-- and a chosen role and map, and changes during the match. Every request is checked here; the
-- client's menu is only a convenience.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DevConfig = require(ReplicatedStorage.Shared.Config.DevConfig)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.LobbyConfig)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local RequestGuard = require(script.Parent.Parent.Utility.RequestGuard)
local BotService = require(script.Parent.BotService)
local MatchmakingService = require(script.Parent.MatchmakingService)
local MatchService = require(script.Parent.MatchService)
local RoleService = require(script.Parent.RoleService)

type DevSetup = DevConfig.DevSetup

local REQUEST_INTERVAL = 0.3
local MAX_TEXT_LENGTH = 50

local DevService = {}

local started = false
-- The test match being played on this server.
local activeSetup: DevSetup? = nil

-- The account that owns the game, and anyone who can open it in Studio.
local function isDeveloper(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	return game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
end

local function isAtSpot(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	local limit = LobbyConfig.Spots.PromptDistance + LobbyConfig.Spots.CheckTolerance
	return (root.Position - (LobbyConfig.Position + DevConfig.SpotOffset)).Magnitude <= limit
end

local function isMapId(value: string): boolean
	if value == MatchConfig.TestMap.Id then
		return true
	end
	for _, map in MatchConfig.Maps do
		if map.Id == value then
			return true
		end
	end
	return false
end

-- A whole number of bots within the limit, or nil.
local function readBotCount(value: unknown): number?
	if type(value) ~= "number" or value % 1 ~= 0 or value < 0 or value > DevConfig.MaxBots then
		return nil
	end
	return value
end

local function readRole(value: unknown): RoleConfig.Role?
	return if RoleConfig.IsRole(value) then value :: RoleConfig.Role else nil
end

local function startMatch(player: Player, isPrivate: unknown, roleValue: unknown, mapValue: unknown, botValue: unknown)
	local role = readRole(roleValue)
	local mapId = RequestGuard.ReadString(mapValue, MAX_TEXT_LENGTH)
	local botCount = readBotCount(botValue)
	if type(isPrivate) ~= "boolean" or not role or not mapId or not isMapId(mapId) or not botCount then
		return
	end
	if not isAtSpot(player) then
		Remotes.Get("LobbyStatus"):FireClient(player, "Failed", "TooFar")
		return
	end
	MatchmakingService.OpenDevRoom(player, isPrivate, {
		OwnerId = player.UserId,
		Role = role,
		MapId = mapId,
		BotCount = botCount,
	})
end

local function onRequest(player: Player, action: unknown, ...: unknown)
	if action == "Start" then
		startMatch(player, ...)
		return
	end

	local setup = activeSetup
	if not setup or setup.OwnerId ~= player.UserId then
		return
	end
	if action == "SetRole" then
		local role = readRole((...))
		if role and role ~= setup.Role then
			setup.Role = role
			RoleService.SetRole(player, role)
			BotService.Spawn(setup.BotCount, role) -- The bots change sides
		end
	elseif action == "SetBots" then
		local botCount = readBotCount((...))
		if botCount then
			setup.BotCount = botCount
			BotService.Spawn(botCount, setup.Role)
		end
	elseif action == "EndMatch" then
		MatchService.EndMatch()
	end
end

local function applyOwnerRole(player: Player)
	local setup = activeSetup
	if setup and setup.OwnerId == player.UserId then
		RoleService.SetRole(player, setup.Role)
	end
end

-- Run it before MatchmakingService.Start, so the first match is not missed.
function DevService.Start()
	if started then
		return
	end
	started = true

	MatchService.OnMapOpened(function(room)
		local setup = room.Dev
		if not setup then
			return
		end
		local copy = table.clone(setup)
		activeSetup = copy
		for _, player in Players:GetPlayers() do
			applyOwnerRole(player)
		end
		BotService.Spawn(copy.BotCount, copy.Role)
	end)
	MatchService.OnMapClosing(function()
		if activeSetup then
			activeSetup = nil
			BotService.Clear()
			for _, player in Players:GetPlayers() do
				RoleService.SetRole(player, "Survivor")
			end
		end
	end)

	local guard = RequestGuard.new(REQUEST_INTERVAL)
	Remotes.Get("DevRequest").OnServerEvent:Connect(function(player: Player, action: unknown, ...: unknown)
		if isDeveloper(player) and guard:Allow(player) then
			onRequest(player, action, ...)
		end
	end)

	-- Tells only the developer's client to show the tools.
	local function onPlayerAdded(player: Player)
		if isDeveloper(player) then
			Remotes.Get("DevAccess"):FireClient(player)
			applyOwnerRole(player)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return DevService
