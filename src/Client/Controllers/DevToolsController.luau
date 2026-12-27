--!strict
-- Developer test tools. Does nothing until the server says this player is a developer: then it
-- builds the DEV TEST spot in the lobby, on this client only, and its panel. During a test match a
-- second panel shows next to the match menu. The server checks every request again.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local DevConfig = require(ReplicatedStorage.Shared.Config.DevConfig)
local LobbyConfig = require(ReplicatedStorage.Shared.Config.LobbyConfig)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local RoleConfig = require(ReplicatedStorage.Shared.Config.RoleConfig)
local UiTheme = require(ReplicatedStorage.Shared.Config.UiTheme)
local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local CursorController = require(script.Parent.CursorController)
local FaceController = require(script.Parent.FaceController)
local LobbyMenuInputBlocker = require(script.Parent.LobbyMenuInputBlocker)
local MatchHudController = require(script.Parent.MatchHudController)
local MatchUi = require(script.Parent.MatchUi)
local VoiceTest = require(script.Parent.Parent.Utility.VoiceTest)

local MENU_NAME = "DevMenu"
local LOBBY_GUI_NAME = "DevLobbyPanel"
local MATCH_GUI_NAME = "DevMatchPanel"
local SPOT_ATTRIBUTE = "LobbySpot"
local SPOT_KIND = "Dev"

local PANEL_WIDTH = 300
local BUTTON_HEIGHT = 36
local ROW_GAP = 6
local VOICE_STATUS_INTERVAL = 0.1 -- Seconds

local SPOT_SIZE = Vector3.new(2, 3.5, 6)
local SIGN_OFFSET = Vector3.new(5, 9, 0) -- From the spot, toward the wall
local SIGN_SIZE = Vector3.new(16, 5, 0.5)
local SIGN_PIXELS_PER_STUD = 40

-- What the lobby panel's role button goes through.
local ROLE_CHOICES: { DevConfig.RoleChoice } = { "Survivor", "Monster", "Random" }

local DevToolsController = {}

local started = false

-- Shown on this client only, so nothing here may collide: the server does not know these parts.
local function buildSpot(): ProximityPrompt
	local base = LobbyConfig.Position + DevConfig.SpotOffset
	local model = Instance.new("Model")
	model.Name = "DevSpot"

	local function makePart(name: string, size: Vector3, cframe: CFrame, color: Color3): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Size = size
		part.CFrame = cframe
		part.Color = color
		part.Parent = model
		return part
	end

	local spot = makePart("Spot", SPOT_SIZE, CFrame.new(base + Vector3.yAxis * SPOT_SIZE.Y / 2), UiTheme.AccentColor)
	spot.Material = Enum.Material.Neon

	-- The sign's front looks at the middle of the room.
	local signPosition = base + SIGN_OFFSET
	local sign = makePart("Sign", SIGN_SIZE, CFrame.lookAt(signPosition, signPosition - Vector3.xAxis), UiTheme.PanelColor)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = SIGN_PIXELS_PER_STUD
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = UiTheme.FontBold
	label.Text = "DEV TEST"
	label.TextColor3 = UiTheme.TextColor
	label.TextScaled = true
	label.Parent = gui
	gui.Parent = sign

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "DEV TEST"
	prompt.ActionText = "Set up a test match"
	prompt.KeyboardKeyCode = LobbyConfig.Spots.KeyboardKey
	prompt.GamepadKeyCode = LobbyConfig.Spots.GamepadKey
	prompt.MaxActivationDistance = LobbyConfig.Spots.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute(SPOT_ATTRIBUTE, SPOT_KIND)
	prompt.Parent = spot

	model.Parent = workspace
	return prompt
end

local function createPanel(gui: ScreenGui, title: string): Frame
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, 0)
	panel.BackgroundColor3 = UiTheme.PanelColor
	panel.BackgroundTransparency = UiTheme.PanelTransparency
	panel.BorderSizePixel = 0
	MatchUi.AddCorner(panel)

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, UiTheme.Gap)
	padding.PaddingBottom = UDim.new(0, UiTheme.Gap)
	padding.PaddingLeft = UDim.new(0, UiTheme.Gap)
	padding.PaddingRight = UDim.new(0, UiTheme.Gap)
	padding.Parent = panel

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, ROW_GAP)
	list.Parent = panel

	local label = MatchUi.CreateLabel("Title", UiTheme.HeadingTextSize, UiTheme.FontBold, UiTheme.TextColor)
	label.Text = title
	label.LayoutOrder = 0
	label.Parent = panel
	panel.Parent = gui
	return panel
end

-- A button of the panel. Returns a function that changes its text.
local function addButton(panel: Frame, order: number, color: Color3, onPressed: () -> ()): (string) -> ()
	local button = MatchUi.CreateButton(`Button{order}`, "", color)
	button.Size = UDim2.new(1, 0, 0, BUTTON_HEIGHT)
	button.LayoutOrder = order
	button.Activated:Connect(function()
		onPressed()
	end)
	button.Parent = panel
	return function(text: string)
		button.Text = text
	end
end

local function getOtherRole(role: RoleConfig.Role): RoleConfig.Role
	return if role == "Survivor" then "Monster" else "Survivor"
end

local function setUp()
	local devRequest = Remotes.Get("DevRequest")
	local folder = MatchState.GetFolder()
	local prompt = buildSpot()

	-- Lobby panel: each button goes through its options.
	local maps = table.clone(MatchConfig.Maps)
	table.insert(maps, 1, MatchConfig.TestMap)
	local isPrivate = true
	local roleIndex = 1
	local mapIndex = 1
	local botCount = DevConfig.DefaultBots

	local lobbyGui = MatchUi.CreateScreenGui(LOBBY_GUI_NAME, UiTheme.MenuDisplayOrder)
	MatchUi.AddDimmer(lobbyGui)
	local lobbyPanel = createPanel(lobbyGui, "Test match")
	lobbyPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	lobbyPanel.Position = UDim2.fromScale(0.5, 0.5)

	local renderLobby: () -> ()
	local setRules = addButton(lobbyPanel, 1, UiTheme.ButtonColor, function()
		isPrivate = not isPrivate
		renderLobby()
	end)
	local setRole = addButton(lobbyPanel, 2, UiTheme.ButtonColor, function()
		roleIndex = roleIndex % #ROLE_CHOICES + 1
		renderLobby()
	end)
	local setMap = addButton(lobbyPanel, 3, UiTheme.ButtonColor, function()
		mapIndex = mapIndex % #maps + 1
		renderLobby()
	end)
	local setBots = addButton(lobbyPanel, 4, UiTheme.ButtonColor, function()
		botCount = (botCount + 1) % (DevConfig.MaxBots + 1)
		renderLobby()
	end)
	function renderLobby()
		setRules(if isPrivate then "Rules: private (votes again)" else "Rules: public (back to lobby)")
		local role = ROLE_CHOICES[roleIndex]
		setRole(if role == "Random" then "Monster: random (players and bots)" else `Play as: {role}`)
		setMap(`Map: {maps[mapIndex].DisplayName}`)
		setBots(`Bots: {botCount}`)
	end
	renderLobby()

	local function setLobbyOpen(isOpen: boolean)
		if lobbyGui.Enabled == isOpen then
			return
		end
		if not isOpen then
			MatchUi.ClearSelection(lobbyGui)
		end
		lobbyGui.Enabled = isOpen
		prompt.Enabled = not isOpen and MatchState.GetPhase() == "Lobby"
		CursorController.SetMenuOpen(MENU_NAME, isOpen)
		LobbyMenuInputBlocker.SetBlocked(isOpen)
	end
	addButton(lobbyPanel, 5, UiTheme.AccentColor, function()
		setLobbyOpen(false)
		devRequest:FireServer("Start", isPrivate, ROLE_CHOICES[roleIndex], maps[mapIndex].Id, botCount)
	end)("START")
	addButton(lobbyPanel, 6, UiTheme.ButtonColor, function()
		setLobbyOpen(false)
	end)("Close")

	ProximityPromptService.PromptTriggered:Connect(function(triggered)
		if triggered == prompt then
			setLobbyOpen(true)
			local first = lobbyPanel:FindFirstChild("Button1") :: GuiObject
			MatchUi.SelectForGamepad(first, function()
				return lobbyGui.Enabled
			end)
		end
	end)

	-- Match panel: on the left, next to the match menu and above its dimmer.
	local matchGui = MatchUi.CreateScreenGui(MATCH_GUI_NAME, UiTheme.MenuDisplayOrder + 3)
	local matchPanel = createPanel(matchGui, "Dev tools")
	matchPanel.Size = UDim2.fromOffset(PANEL_WIDTH / 2, 0)
	matchPanel.AnchorPoint = Vector2.new(0, 0.5)
	matchPanel.Position = UDim2.new(0, UiTheme.Gap, 0.5, 0)

	local setMatchRole = addButton(matchPanel, 1, UiTheme.ButtonColor, function()
		devRequest:FireServer("SetRole", getOtherRole(RoleConfig.GetRole(Players.LocalPlayer)))
	end)
	local setMatchBots: (string) -> ()
	local function changeBots(change: number)
		botCount = math.clamp(botCount + change, 0, DevConfig.MaxBots)
		setMatchBots(`Remove bot ({botCount})`)
		devRequest:FireServer("SetBots", botCount)
	end
	addButton(matchPanel, 2, UiTheme.ButtonColor, function()
		changeBots(1)
	end)("Add bot")
	setMatchBots = addButton(matchPanel, 3, UiTheme.ButtonColor, function()
		changeBots(-1)
	end)
	addButton(matchPanel, 4, UiTheme.ButtonColor, function()
		devRequest:FireServer("SetRole", "Random")
	end)("Random monster")
	addButton(matchPanel, 5, UiTheme.ButtonColor, function()
		devRequest:FireServer("BringStillBot")
	end)("Bring still bot")

	-- Voice tests, on this client only. Both move the bots' mouths, so only one runs at a time.
	local talkTest: "Off" | "Bots" | "Voice" = "Off"
	local setBotsTalk: (string) -> ()
	local setVoiceTest: (string) -> ()
	local voiceStatus = Instance.new("TextLabel")
	voiceStatus.Name = "VoiceStatus"
	voiceStatus.LayoutOrder = 8
	voiceStatus.Size = UDim2.fromScale(1, 0)
	voiceStatus.AutomaticSize = Enum.AutomaticSize.Y
	voiceStatus.BackgroundTransparency = 1
	voiceStatus.Font = UiTheme.Font
	voiceStatus.Text = ""
	voiceStatus.TextColor3 = UiTheme.TextColor
	voiceStatus.TextSize = UiTheme.BodyTextSize
	voiceStatus.TextWrapped = true
	voiceStatus.Visible = false
	voiceStatus.Parent = matchPanel

	local function setTalkTest(test: "Off" | "Bots" | "Voice")
		if talkTest ~= test then
			talkTest = test
			VoiceTest.SetRunning(test == "Voice")
			FaceController.SetBotTalk(test == "Bots", if test == "Voice" then VoiceTest.GetLevel else nil)
			if test == "Voice" then
				task.spawn(function()
					while talkTest == "Voice" do
						voiceStatus.Text = VoiceTest.GetStatus()
						task.wait(VOICE_STATUS_INTERVAL)
					end
				end)
			end
		end
		setBotsTalk(if test == "Bots" then "Bots talk: on" else "Bots talk: off")
		setVoiceTest(if test == "Voice" then "My voice: on" else "My voice: off")
		voiceStatus.Visible = test == "Voice"
	end
	setBotsTalk = addButton(matchPanel, 6, UiTheme.ButtonColor, function()
		setTalkTest(if talkTest == "Bots" then "Off" else "Bots")
	end)
	setVoiceTest = addButton(matchPanel, 7, UiTheme.ButtonColor, function()
		setTalkTest(if talkTest == "Voice" then "Off" else "Voice")
	end)
	setTalkTest("Off")

	addButton(matchPanel, 9, UiTheme.AccentColor, function()
		devRequest:FireServer("EndMatch")
	end)("End match")

	local isMatchMenuOpen = false
	local function renderMatch()
		local other = getOtherRole(RoleConfig.GetRole(Players.LocalPlayer))
		setMatchRole(`Be {string.lower(other)}`)
		setMatchBots(`Remove bot ({botCount})`)
		-- Only in the developer's own test match, and only while the tools do something.
		matchGui.Enabled = isMatchMenuOpen
			and MatchState.GetPhase() == "Playing"
			and folder:GetAttribute("DevOwnerId") == Players.LocalPlayer.UserId
	end
	MatchHudController.OnMenuChanged(function(isOpen)
		isMatchMenuOpen = isOpen
		renderMatch()
	end)
	Players.LocalPlayer:GetAttributeChangedSignal(RoleConfig.RoleAttribute):Connect(renderMatch)

	local function onStateChanged()
		-- A real match server starts with a new client, which only knows the count from here.
		local isLobby = MatchState.GetPhase() == "Lobby"
		if not isLobby then
			setLobbyOpen(false)
		end
		prompt.Enabled = isLobby and not lobbyGui.Enabled
		if MatchState.GetPhase() ~= "Playing" then
			setTalkTest("Off")
		end
		renderMatch()
	end
	folder:GetAttributeChangedSignal("DevBots"):Connect(function()
		botCount = (folder:GetAttribute("DevBots") :: number?) or botCount
		renderMatch()
	end)
	botCount = (folder:GetAttribute("DevBots") :: number?) or botCount
	renderLobby()
	folder:GetAttributeChangedSignal("Phase"):Connect(onStateChanged)
	folder:GetAttributeChangedSignal("DevOwnerId"):Connect(renderMatch)
	onStateChanged()
end

function DevToolsController.Start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		Remotes.Get("DevAccess").OnClientEvent:Once(setUp)
	end)
end

return DevToolsController
