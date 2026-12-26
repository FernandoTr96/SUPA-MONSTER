--!strict
-- What the player does at the lobby's spots. The public spot searches for a match at once; the
-- private spot opens a panel to create a room or join one with a code. It only sends requests;
-- the server decides and answers through the LobbyStatus remote.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local LobbyConfig = require(ReplicatedStorage.Shared.Config.LobbyConfig)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local UiTheme = require(ReplicatedStorage.Shared.Config.UiTheme)
local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local CursorController = require(script.Parent.CursorController)
local LobbyMenuInputBlocker = require(script.Parent.LobbyMenuInputBlocker)
local LobbyMenuView = require(script.Parent.LobbyMenuView)

local MENU_NAME = "LobbyMenu"
local PHASE_ATTRIBUTE = "Phase"
local SPOT_ATTRIBUTE = "LobbySpot" -- Set by LobbyService on each spot's prompt
local BACK_GAMEPAD_BUTTON = Enum.KeyCode.ButtonB

-- Times in seconds.
local TICK_INTERVAL = 0.25 -- How often the lobby checks its timeouts and moves the dots
local ANSWER_TIMEOUT = 10 -- For the first LobbyStatus after a request
local PROGRESS_TIMEOUT = 45 -- For the next LobbyStatus once the server has answered
local TELEPORT_TIMEOUT = 60 -- Teleports can queue for a while
-- Added to the server's minimum interval, because two requests can arrive closer together than
-- they were sent.
local SEND_MARGIN = 0.25

local MAX_DOTS = 3
local TICKS_PER_DOT = 2

type Progress = "Searching" | "Creating" | "Joining" | "Teleporting"

local PROGRESS_TEXTS: { [string]: string } = {
	Searching = "Searching for a match",
	Creating = "Creating your room",
	Joining = "Joining the room",
	Teleporting = "Entering the match",
}

local ERROR_TEXTS: { [string]: string } = {
	InvalidCode = "That code is not valid. Check it and try again.",
	RoomNotFound = "No room has that code. It may have closed.",
	RoomFull = "That room is full.",
	ServiceUnavailable = "Matchmaking is not available right now. Try again in a moment.",
	TeleportFailed = "Could not enter the match. Try again.",
	Busy = "Your last request is still in progress. Wait a moment.",
	TooFar = "You are too far away. Go back and try again.",
}
local UNKNOWN_ERROR_TEXT = "Something went wrong. Try again."
local TIMEOUT_TEXT = "The server is not answering. Try again."
local UNUSED_CHARACTER_TEXT = "Codes never use 0, O, 1, I or L."

local LobbyMenuController = {}

local started = false

-- The code as the server expects it: uppercase, only known characters, never too long. Also
-- says whether it dropped a letter or number that codes never use.
local function cleanCode(text: string): (string, boolean)
	local clean = ""
	local hasUnusedCharacter = false
	for character in string.gmatch(string.upper(text), "%w") do
		if not string.find(MatchConfig.RoomCode.Alphabet, character, 1, true) then
			hasUnusedCharacter = true
		elseif #clean < MatchConfig.RoomCode.Length then
			clean ..= character
		end
	end
	return clean, hasUnusedCharacter
end

local function setUp()
	local folder = MatchState.GetFolder()
	local requestPublicMatch = Remotes.Get("RequestPublicMatch")
	local requestCreateRoom = Remotes.Get("RequestCreateRoom")
	local requestJoinRoom = Remotes.Get("RequestJoinRoom")
	local lobbyStatus = Remotes.Get("LobbyStatus")
	local view = LobbyMenuView.new(Players.LocalPlayer:WaitForChild("PlayerGui"))

	local inLobby = false
	local isPanelOpen = false
	local ticker: thread? = nil
	local tickCount = 0
	local progress: Progress? = nil -- The request in progress, if any
	local progressDeadline = 0
	local canSendAt = 0 -- The server drops requests sent before this time
	local message = ""
	local messageColor = UiTheme.MutedTextColor
	local messageEndsAt = 0 -- Only counts while the panel is closed

	local function canSend(): boolean
		return inLobby and progress == nil and os.clock() >= canSendAt
	end

	local function render()
		local enabled = canSend()
		view.CreateButton.SetEnabled(enabled)
		view.JoinButton.SetEnabled(enabled and #view.CodeBox.Text == MatchConfig.RoomCode.Length)
		view.CodeBox.TextEditable = progress == nil
		-- No prompts while they would do nothing. Outside the lobby the server turns them off.
		ProximityPromptService.Enabled = not inLobby or (enabled and not isPanelOpen)

		local text, color = message, messageColor
		if progress then
			local dots = math.floor(tickCount / TICKS_PER_DOT) % (MAX_DOTS + 1)
			text, color = PROGRESS_TEXTS[progress] .. string.rep(".", dots), UiTheme.TextColor
		end
		view.SetStatus(text, color)
		local showsToast = inLobby and not isPanelOpen and (progress ~= nil or os.clock() < messageEndsAt)
		view.SetToast(if showsToast then text else "", color)
	end

	local function setMessage(text: string, color: Color3)
		message = text
		messageColor = color
		messageEndsAt = os.clock() + LobbyConfig.ErrorTime
	end

	local function setProgress(newProgress: Progress, timeout: number)
		progress = newProgress
		progressDeadline = os.clock() + timeout
		setMessage("", UiTheme.MutedTextColor)
	end

	local function fail(text: string)
		progress = nil
		setMessage(text, UiTheme.ErrorTextColor)
	end

	-- expected: the progress to show until the server answers.
	local function send(expected: Progress, remote: RemoteEvent, ...: any)
		if not canSend() then
			return
		end
		canSendAt = os.clock() + MatchConfig.Requests.LobbyInterval + SEND_MARGIN
		setProgress(expected, ANSWER_TIMEOUT)
		remote:FireServer(...)
		render()
	end

	local function join()
		local code = view.CodeBox.Text
		if #code == MatchConfig.RoomCode.Length then
			send("Joining", requestJoinRoom, code)
		end
	end

	-- Gamepad players need something selected to move around the panel.
	local function updateSelection()
		local usesGamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		local ownsSelection = view.Owns(GuiService.SelectedObject)
		if isPanelOpen and usesGamepad then
			if not ownsSelection and not GuiService.MenuIsOpen then
				GuiService.SelectedObject = view.CreateButton.Instance
			end
		elseif ownsSelection then
			GuiService.SelectedObject = nil
		end
	end

	-- A request in progress goes on with the panel closed, and its status moves to the toast.
	local function setPanelOpen(shouldOpen: boolean)
		if shouldOpen == isPanelOpen then
			return
		end
		isPanelOpen = shouldOpen
		if shouldOpen then
			setMessage("", UiTheme.MutedTextColor)
			view.CodeBox.Text = ""
		else
			view.CodeBox:ReleaseFocus()
			messageEndsAt = 0 -- Already read in the panel
		end
		view.SetVisible(shouldOpen)
		CursorController.SetMenuOpen(MENU_NAME, shouldOpen)
		LobbyMenuInputBlocker.SetBlocked(shouldOpen)
		updateSelection()
		render()
	end

	local function runTicker()
		while true do
			task.wait(TICK_INTERVAL)
			tickCount += 1
			if progress and os.clock() >= progressDeadline then
				fail(TIMEOUT_TEXT)
			end
			render() -- Also brings the buttons and prompts back once canSendAt passes
		end
	end

	local function onPhaseChanged()
		local isLobby = folder:GetAttribute(PHASE_ATTRIBUTE) == "Lobby"
		if isLobby == inLobby then
			return
		end
		inLobby = isLobby
		-- Start clean: this may be the return from a match.
		progress = nil
		setMessage("", UiTheme.MutedTextColor)
		if isLobby then
			ticker = task.spawn(runTicker)
		elseif ticker then
			task.cancel(ticker)
			ticker = nil
		end
		setPanelOpen(false)
		render()
	end

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local spot = prompt:GetAttribute(SPOT_ATTRIBUTE)
		if spot == "Public" then
			send("Searching", requestPublicMatch)
		elseif spot == "Private" and inLobby and progress == nil then
			setPanelOpen(true)
		end
	end)

	view.CreateButton.Instance.Activated:Connect(function()
		send("Creating", requestCreateRoom)
	end)
	view.JoinButton.Instance.Activated:Connect(join)
	view.CloseButton.Instance.Activated:Connect(function()
		setPanelOpen(false)
	end)
	UserInputService.InputBegan:Connect(function(input)
		if isPanelOpen and not GuiService.MenuIsOpen and input.KeyCode == BACK_GAMEPAD_BUTTON then
			setPanelOpen(false)
		end
	end)
	view.CodeBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			join()
		end
	end)

	view.CodeBox:GetPropertyChangedSignal("Text"):Connect(function()
		local clean, hasUnusedCharacter = cleanCode(view.CodeBox.Text)
		if hasUnusedCharacter then
			setMessage(UNUSED_CHARACTER_TEXT, UiTheme.MutedTextColor)
		end
		if view.CodeBox.Text ~= clean then
			view.CodeBox.Text = clean -- Runs this handler again, with nothing left to clean
		end
		render()
	end)

	lobbyStatus.OnClientEvent:Connect(function(status: Remotes.LobbyStatus, lobbyError: Remotes.LobbyError?)
		if not inLobby then
			return -- For example, a failed return to the lobby
		end
		if status == "Failed" then
			fail(if lobbyError then ERROR_TEXTS[lobbyError] or UNKNOWN_ERROR_TEXT else UNKNOWN_ERROR_TEXT)
		elseif status == "Idle" then
			progress = nil
			setMessage("", UiTheme.MutedTextColor)
		elseif status == "Teleporting" then
			setProgress(status, TELEPORT_TIMEOUT)
		elseif PROGRESS_TEXTS[status] then
			setProgress(status, PROGRESS_TIMEOUT)
		else
			warn(`[LobbyMenu] Unknown LobbyStatus {status}`)
			return
		end
		render()
	end)

	folder:GetAttributeChangedSignal(PHASE_ATTRIBUTE):Connect(onPhaseChanged)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateSelection)
	GuiService.MenuClosed:Connect(updateSelection)
	onPhaseChanged()
end

function LobbyMenuController.Start()
	if started then
		return
	end
	started = true
	task.spawn(setUp) -- Waits for replication; never block the other controllers
end

return LobbyMenuController
