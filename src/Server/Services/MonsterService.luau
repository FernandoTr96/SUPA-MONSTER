--!strict
-- Decides who is the monster of a match and tells everyone (MatchState). Players get their role
-- through RoleService. In developer test matches the bots take part too, so the random pick can be
-- tested alone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local BotService = require(script.Parent.BotService)
local RoleService = require(script.Parent.RoleService)

-- Someone has to be left to chase.
local MIN_CANDIDATES = 2

-- A player or a bot's number. Neither: the match has no monster.
type Monster = {
	Player: Player?,
	Bot: number?,
}

local NOBODY: Monster = { Player = nil, Bot = nil }

local MonsterService = {}

local started = false
local random = Random.new()
local isRunning = false
-- Whether the monster is picked at random, and so replaced if it leaves.
local isRandom = false
local monster: Monster = NOBODY
local botCount = 0
-- What BotService was last asked for, so the bots are only replaced when that changes.
local spawnedCount = 0
local spawnedMonsterBot: number? = nil

local function publish()
	local player, bot = monster.Player, monster.Bot
	if player then
		MatchState.SetMonster(player.DisplayName, player.UserId)
	elseif bot then
		MatchState.SetMonster(BotService.GetName(bot), 0)
	else
		MatchState.SetMonster("", 0)
	end
end

local function updateBots()
	if spawnedCount ~= botCount or spawnedMonsterBot ~= monster.Bot then
		spawnedCount, spawnedMonsterBot = botCount, monster.Bot
		BotService.Spawn(botCount, monster.Bot)
	end
end

-- leaving: a player who is on their way out of the server.
local function setMonster(newMonster: Monster, leaving: Player?)
	monster = newMonster
	for _, player in Players:GetPlayers() do
		if player ~= leaving then
			RoleService.SetRole(player, if player == newMonster.Player then "Monster" else "Survivor")
		end
	end
	updateBots()
	publish()
end

-- Everyone has the same chance.
local function pick(leaving: Player?)
	local candidates: { Monster } = {}
	for _, player in Players:GetPlayers() do
		if player ~= leaving then
			table.insert(candidates, { Player = player })
		end
	end
	for number = 1, botCount do
		table.insert(candidates, { Bot = number })
	end
	local chosen = if #candidates >= MIN_CANDIDATES then candidates[random:NextInteger(1, #candidates)] else NOBODY
	setMonster(chosen, leaving)
end

-- Only during play: a new pick respawns players, and in the results they are being teleported.
local function canReplaceMonster(): boolean
	return isRunning and isRandom and MatchState.GetPhase() == "Playing"
end

-- Picks the monster among the players and this many bots. Call it again for a new pick. Needs a
-- loaded map.
function MonsterService.PickRandom(newBotCount: number)
	isRunning, isRandom, botCount = true, true, newBotCount
	pick(nil)
end

-- Makes this player the monster, for test matches. nil: the first bot, if there is one.
function MonsterService.Choose(player: Player?, newBotCount: number)
	isRunning, isRandom, botCount = true, false, newBotCount
	local bot = if not player and newBotCount > 0 then 1 else nil
	if player and monster.Player == player or bot and monster.Bot == bot then
		updateBots() -- Same monster: nothing to announce again
	else
		setMonster({ Player = player, Bot = bot })
	end
end

-- Changes the bots of a random match. The monster stays, unless it was a bot that is now gone.
function MonsterService.SetRandomBotCount(newBotCount: number)
	botCount = newBotCount
	local bot = monster.Bot
	if monster.Player or bot and bot <= newBotCount then
		updateBots()
	else
		pick(nil)
	end
end

-- Everyone is a survivor again and the bots are gone. Does nothing without a match.
function MonsterService.Stop()
	if isRunning then
		isRunning, isRandom, botCount = false, false, 0
		setMonster(NOBODY)
	end
end

function MonsterService.Start()
	if started then
		return
	end
	started = true

	Players.PlayerRemoving:Connect(function(player)
		if monster.Player ~= player then
			return
		end
		if canReplaceMonster() then
			pick(player)
		else
			monster = NOBODY
			publish()
		end
	end)
	-- The match can be left without a monster while only one player is in it.
	Players.PlayerAdded:Connect(function()
		if canReplaceMonster() and not monster.Player and not monster.Bot then
			pick(nil)
		end
	end)
end

return MonsterService
