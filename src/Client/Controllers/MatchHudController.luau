--!strict
-- Match HUD at the top center (phase, time left, private room code) and the small match menu
-- with the Leave button. Shown in every phase except Lobby. Reads MatchState and never writes it.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local UiTheme = require(ReplicatedStorage.Shared.Config.UiTheme)
local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local CursorController = require(script.Parent.CursorController)
local MatchUi = require(script.Parent.MatchUi)

local HUD_NAME = "MatchHud"
local MENU_NAME = "MatchMenu"

-- Free keys: not used by PlayerMovement, Roblox's default controls or the movement library's
-- action slots. The gamepad's Select button is taken: it turns on Roblox's UI selection.
local MENU_KEY = Enum.KeyCode.M
local MENU_GAMEPAD_BUTTON = Enum.KeyCode.DPadUp
-- Only closes the menu. The usual gamepad button to go back.
local BACK_GAMEPAD_BUTTON = Enum.KeyCode.ButtonB

local URGENT_TIME = 30 -- Last seconds of play, when the clock stands out
-- The Leave button comes back after this long if the player is still here.
local LEAVE_TIMEOUT = math.max(10, MatchConfig.Requests.LobbyInterval)

-- Sizes in pixels. The panel and the button beside it fit a phone held upright.
local TOP_MARGIN = 4
local PANEL_WIDTH = 160
local PANEL_PADDING_X = 8
local PANEL_PADDING_Y = 6
local SMALL_TEXT_SIZE = 14
local MENU_BUTTON_WIDTH = 68
local MENU_BUTTON_TEXT_SIZE = 12
local MENU_WIDTH = 320

type HudView = {
	Gui: ScreenGui,
	Panel: Frame,
	Title: TextLabel,
	Time: TextLabel,
	Detail: TextLabel,
	Code: TextLabel,
	MenuButton: TextButton,
}

type MenuView = {
	Gui: ScreenGui,
	Title: TextLabel,
	Code: TextLabel,
	Message: TextLabel,
	LeaveButton: TextButton,
	CloseButton: TextButton,
}

-- Confirming: asked to leave, waiting for a second press. Sending: the request is on its way.
type LeaveState = "Idle" | "Confirming" | "Sending" | "Failed"

local MatchHudController = {}

local started = false
local menuOpen = false
local leaveState: LeaveState = "Idle"
local leaveTimer: thread? = nil
local menuChangedCallback: ((boolean) -> ())? = nil

local function addVerticalList(parent: GuiObject, gap: number)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, gap)
	layout.Parent = parent
end

local function addPadding(parent: GuiObject, horizontal: number, vertical: number)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, horizontal)
	padding.PaddingRight = UDim.new(0, horizontal)
	padding.PaddingTop = UDim.new(0, vertical)
	padding.PaddingBottom = UDim.new(0, vertical)
	padding.Parent = parent
end

local function buildHud(): HudView
	local gui = MatchUi.CreateScreenGui(HUD_NAME, UiTheme.HudDisplayOrder)

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, TOP_MARGIN)
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = UiTheme.BackgroundColor
	panel.BackgroundTransparency = UiTheme.BackgroundTransparency
	panel.BorderSizePixel = 0
	panel.Parent = gui
	MatchUi.AddCorner(panel)
	addPadding(panel, PANEL_PADDING_X, PANEL_PADDING_Y)
	addVerticalList(panel, 0)

	local title = MatchUi.CreateLabel("Title", UiTheme.BodyTextSize, UiTheme.FontBold, UiTheme.TextColor)
	title.LayoutOrder = 1
	title.Parent = panel

	local timeLabel = MatchUi.CreateLabel("TimeLeft", UiTheme.HeadingTextSize, UiTheme.FontBold, UiTheme.TextColor)
	timeLabel.LayoutOrder = 2
	timeLabel.Parent = panel

	local detail = MatchUi.CreateLabel("Detail", SMALL_TEXT_SIZE, UiTheme.Font, UiTheme.TextColor)
	detail.LayoutOrder = 3
	detail.Parent = panel

	local code = MatchUi.CreateLabel("RoomCode", SMALL_TEXT_SIZE, UiTheme.FontBold, UiTheme.TextColor)
	code.LayoutOrder = 4
	code.Parent = panel

	-- On touch this is the way into the menu. Elsewhere it mostly shows which key opens it,
	-- because the mouse is locked during play.
	local menuButton = MatchUi.CreateButton("MenuButton", "Menu", UiTheme.ButtonColor)
	menuButton.Position = UDim2.new(0.5, PANEL_WIDTH / 2 + UiTheme.Gap / 2, 0, TOP_MARGIN)
	menuButton.Size = UDim2.fromOffset(MENU_BUTTON_WIDTH, UiTheme.ButtonHeight)
	menuButton.BackgroundTransparency = UiTheme.BackgroundTransparency
	menuButton.TextSize = MENU_BUTTON_TEXT_SIZE
	menuButton.Parent = gui

	return {
		Gui = gui,
		Panel = panel,
		Title = title,
		Time = timeLabel,
		Detail = detail,
		Code = code,
		MenuButton = menuButton,
	}
end

local function buildMenu(): MenuView
	-- Above the vote screen, which can be open at the same time, and the raised HUD.
	local gui = MatchUi.CreateScreenGui(MENU_NAME, UiTheme.MenuDisplayOrder + 2)
	MatchUi.AddDimmer(gui)

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(1, -2 * UiTheme.Gap, 0, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = UiTheme.PanelColor
	panel.BackgroundTransparency = UiTheme.PanelTransparency
	panel.BorderSizePixel = 0
	-- Keeps the gamepad selection inside the menu.
	panel.SelectionGroup = true
	panel.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	panel.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	panel.Parent = gui
	MatchUi.AddCorner(panel)
	addPadding(panel, UiTheme.Padding, UiTheme.Padding)
	addVerticalList(panel, UiTheme.Gap)

	local widthLimit = Instance.new("UISizeConstraint")
	widthLimit.MaxSize = Vector2.new(MENU_WIDTH, math.huge)
	widthLimit.Parent = panel

	local title = MatchUi.CreateLabel("Title", UiTheme.HeadingTextSize, UiTheme.FontBold, UiTheme.TextColor)
	title.LayoutOrder = 1
	title.Parent = panel

	local code = MatchUi.CreateLabel("RoomCode", UiTheme.HeadingTextSize, UiTheme.FontBold, UiTheme.TextColor)
	code.LayoutOrder = 2
	code.Parent = panel

	local message = MatchUi.CreateLabel("Message", SMALL_TEXT_SIZE, UiTheme.Font, UiTheme.TextColor)
	message.LayoutOrder = 3
	message.Parent = panel

	-- Side by side, so the menu fits the height of a phone held sideways.
	local buttons = Instance.new("Frame")
	buttons.Name = "Buttons"
	buttons.LayoutOrder = 4
	buttons.Size = UDim2.new(1, 0, 0, UiTheme.ButtonHeight)
	buttons.BackgroundTransparency = 1
	buttons.Parent = panel

	local halfWidth = UDim2.new(0.5, -UiTheme.Gap / 2, 1, 0)
	local closeButton = MatchUi.CreateButton("CloseButton", "Close", UiTheme.ButtonColor)
	closeButton.Size = halfWidth
	closeButton.Parent = buttons

	local leaveButton = MatchUi.CreateButton("LeaveButton", "Leave", UiTheme.AccentColor)
	leaveButton.AnchorPoint = Vector2.new(1, 0)
	leaveButton.Position = UDim2.fromScale(1, 0)
	leaveButton.Size = halfWidth
	leaveButton.Parent = buttons

	return {
		Gui = gui,
		Title = title,
		Code = code,
		Message = message,
		LeaveButton = leaveButton,
		CloseButton = closeButton,
	}
end

local function getMapName(mapId: string): string
	if mapId == MatchConfig.TestMap.Id then
		return MatchConfig.TestMap.DisplayName
	end
	for _, map in MatchConfig.Maps do
		if map.Id == mapId then
			return map.DisplayName
		end
	end
	return mapId
end

-- An empty text hides the line, and the panel shrinks.
local function setLine(label: TextLabel, text: string)
	label.Text = text
	label.Visible = text ~= ""
end

local function getRoomCodeText(): string
	local code = MatchState.GetRoomCode()
	return if MatchState.IsPrivate() and code ~= "" then `Room {code}` else ""
end

local function getResultsDetail(timeLeft: number): string
	local hasTime = timeLeft > 0
	if MatchState.IsPrivate() then
		return if hasTime then `New vote in {timeLeft} s` else "New vote soon"
	end
	return if hasTime then `Back to the lobby in {timeLeft} s` else "Returning to the lobby..."
end

local function getMonsterText(): string
	if MatchState.IsLocalPlayerMonster() then
		return "You are the monster"
	end
	local name = MatchState.GetMonsterName()
	return if name ~= "" then `Monster: {name}` else ""
end

local function renderHud(view: HudView)
	local phase = MatchState.GetPhase()
	view.Gui.Enabled = phase ~= "Lobby"
	-- Over the vote screen, so the room code and the menu button stay in reach.
	view.Gui.DisplayOrder = if phase == "Voting" then UiTheme.MenuDisplayOrder + 1 else UiTheme.HudDisplayOrder

	local timeLeft = MatchState.GetTimeLeft()
	local hasTime = timeLeft ~= MatchState.NO_TIME_LIMIT
	local title, timeText, detail = "", "", ""
	if phase == "Waiting" then
		title = if hasTime then "Match starts in" else "Waiting for players"
		timeText = if hasTime then `{timeLeft} s` else ""
		detail = `{#Players:GetPlayers()} / {MatchConfig.MaxPlayers} players`
	elseif phase == "Playing" then
		title = getMapName(MatchState.GetSelectedMap())
		timeText = if hasTime then MatchUi.FormatTime(timeLeft) else ""
		detail = getMonsterText()
	elseif phase == "Results" then
		title = "Match over"
		detail = getResultsDetail(timeLeft)
	end
	-- Voting: MapVoteController shows the title and the time.

	local codeText = getRoomCodeText()
	setLine(view.Title, title)
	setLine(view.Time, timeText)
	setLine(view.Detail, detail)
	setLine(view.Code, codeText)
	view.Panel.Visible = title ~= "" or codeText ~= ""

	local isUrgent = phase == "Playing" and hasTime and timeLeft <= URGENT_TIME
	view.Panel.BackgroundColor3 = if isUrgent then UiTheme.AccentColor else UiTheme.BackgroundColor
end

local function renderMenuButton(view: HudView)
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Touch then
		view.MenuButton.Text = "Menu"
	elseif preferred == Enum.PreferredInput.Gamepad then
		view.MenuButton.Text = "Menu\n[D-pad up]"
	else
		view.MenuButton.Text = `Menu\n[{MENU_KEY.Name}]`
	end
end

local function renderMenu(view: MenuView)
	local isAsking = leaveState == "Confirming"
	local isSending = leaveState == "Sending"

	view.Title.Text = if isAsking then "Leave the match?" else "Match menu"
	setLine(view.Code, getRoomCodeText())

	local message = ""
	if isAsking then
		message = "You will go back to the lobby."
	elseif isSending then
		message = "Leaving..."
	elseif leaveState == "Failed" then
		message = "Could not leave. Try again."
	end
	setLine(view.Message, message)
	view.Message.TextColor3 = if leaveState == "Failed" then UiTheme.ErrorTextColor else UiTheme.TextColor

	view.LeaveButton.Interactable = not isSending
	view.LeaveButton.Selectable = not isSending
	view.LeaveButton.Text = if isAsking then "Yes, leave" else "Leave"
	view.CloseButton.Text = if isAsking then "Stay" else "Close"
end

local function cancelLeaveTimer()
	if leaveTimer then
		task.cancel(leaveTimer)
		leaveTimer = nil
	end
end

local function setUp()
	local state = MatchState.GetFolder()
	local returnToLobby = Remotes.Get("RequestReturnToLobby")
	local hud = buildHud()
	local menu = buildMenu()

	-- Close is the safe default, so a repeated press never leaves by accident.
	local function selectClose()
		MatchUi.SelectForGamepad(menu.CloseButton, function()
			return menuOpen
		end)
	end

	local function setLeaveState(newState: LeaveState)
		leaveState = newState
		renderMenu(menu)
		if menuOpen then
			selectClose()
		end
	end

	local function setMenuOpen(shouldOpen: boolean)
		if menuOpen == shouldOpen then
			return
		end
		menuOpen = shouldOpen
		-- A request on its way goes on with the menu closed. Anything else starts over.
		if leaveState ~= "Sending" then
			leaveState = "Idle"
		end
		if not shouldOpen then
			MatchUi.ClearSelection(menu.Gui)
		end
		renderMenu(menu)
		menu.Gui.Enabled = shouldOpen
		CursorController.SetMenuOpen(MENU_NAME, shouldOpen)
		if menuChangedCallback then
			menuChangedCallback(shouldOpen)
		end
		if shouldOpen then
			selectClose()
		end
	end

	local function sendLeave()
		cancelLeaveTimer()
		setLeaveState("Sending")
		returnToLobby:FireServer()
		leaveTimer = task.delay(LEAVE_TIMEOUT, function()
			leaveTimer = nil
			setLeaveState("Failed")
		end)
	end

	menu.LeaveButton.Activated:Connect(function()
		if not menuOpen or leaveState == "Sending" then
			return
		end
		if leaveState == "Confirming" then
			sendLeave()
		else
			setLeaveState("Confirming")
		end
	end)
	menu.CloseButton.Activated:Connect(function()
		if leaveState == "Confirming" then
			setLeaveState("Idle")
		else
			setMenuOpen(false)
		end
	end)
	hud.MenuButton.Activated:Connect(function()
		setMenuOpen(true)
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if GuiService.MenuIsOpen or MatchState.GetPhase() == "Lobby" then
			return
		end
		if menuOpen and input.KeyCode == BACK_GAMEPAD_BUTTON then
			setMenuOpen(false)
		elseif gameProcessed then
			return -- Typing in the chat, or moving the selection with the D-pad
		elseif input.KeyCode == MENU_KEY then
			setMenuOpen(not menuOpen)
		elseif input.KeyCode == MENU_GAMEPAD_BUTTON and not GuiService.SelectedObject then
			setMenuOpen(true)
		end
	end)

	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		renderMenuButton(hud)
		if menuOpen then
			selectClose()
		end
	end)

	local function refresh()
		-- Back in the lobby without a teleport (Studio): the leave request is done.
		if MatchState.GetPhase() == "Lobby" then
			cancelLeaveTimer()
			leaveState = "Idle"
			setMenuOpen(false)
			MatchUi.ClearSelection(hud.Gui)
		end
		renderHud(hud)
		renderMenu(menu)
	end
	state.AttributeChanged:Connect(refresh)
	-- ChildAdded and ChildRemoved: the player list is already up to date when they fire.
	Players.ChildAdded:Connect(refresh)
	Players.ChildRemoved:Connect(refresh)

	renderMenuButton(hud)
	refresh() -- The player may join in the middle of any phase
end

-- Called when the match menu opens or closes. For DevToolsController.
function MatchHudController.OnMenuChanged(callback: (boolean) -> ())
	menuChangedCallback = callback
end

function MatchHudController.Start()
	if started then
		return
	end
	started = true
	task.spawn(setUp) -- Waits for the server's state; never blocks the other controllers
end

return MatchHudController
