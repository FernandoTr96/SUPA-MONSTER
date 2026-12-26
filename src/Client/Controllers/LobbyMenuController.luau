--!strict
-- Lobby menu: play a public match, create a private room or join one with a code. Open while the
-- match phase is "Lobby". It only sends requests; the server decides and answers through the
-- LobbyStatus remote.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local UiTheme = require(ReplicatedStorage.Shared.Config.UiTheme)
local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local CursorController = require(script.Parent.CursorController)
local LobbyMenuInputBlocker = require(script.Parent.LobbyMenuInputBlocker)
local LobbyMenuView = require(script.Parent.LobbyMenuView)

local MENU_NAME = "LobbyMenu"
local PHASE_ATTRIBUTE = "Phase"
-- Optional attribute on the MatchState folder with the server's ServerKind. See isMatchServer.
local SERVER_KIND_ATTRIBUTE = "ServerKind"

-- Times in seconds.
local TICK_INTERVAL = 0.25 -- How often the open menu checks its timeouts and moves the dots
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
}
local UNKNOWN_ERROR_TEXT = "Something went wrong. Try again."
local TIMEOUT_TEXT = "The server is not answering. Try again."
local LOADING_TEXT = "Preparing the match"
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

-- Match servers are in the "Lobby" phase for a moment, while they look up their room.
local function isMatchServer(folder: Instance): boolean
	local kind = folder:GetAttribute(SERVER_KIND_ATTRIBUTE)
	if kind ~= nil then
		return kind == "Match"
	end
	-- INCOMPLETE: nothing sets the attribute yet. Developers report that PrivateServerId is only
	-- filled in on the server, so this fallback may never be true on a client; then the buttons
	-- show for that moment and the server has to refuse the requests.
	return not RunService:IsStudio() and game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
end

local function setUp()
	local folder = MatchState.GetFolder()
	local requestPublicMatch = Remotes.Get("RequestPublicMatch")
	local requestCreateRoom = Remotes.Get("RequestCreateRoom")
	local requestJoinRoom = Remotes.Get("RequestJoinRoom")
	local lobbyStatus = Remotes.Get("LobbyStatus")

	local isLoading = isMatchServer(folder)
	local view = LobbyMenuView.new(Players.LocalPlayer:WaitForChild("PlayerGui"))
	view.SetLoading(isLoading)

	local isOpen = false
	local ticker: thread? = nil
	local tickCount = 0
	local progress: Progress? = nil -- The request in progress, if any
	local progressDeadline = 0
	local canSendAt = 0 -- The server drops requests sent before this time
	local message = ""
	local messageColor = UiTheme.MutedTextColor

	local function canSend(): boolean
		return isOpen and not isLoading and progress == nil and os.clock() >= canSendAt
	end

	local function render()
		local enabled = canSend()
		view.PublicButton.SetEnabled(enabled)
		view.CreateButton.SetEnabled(enabled)
		view.JoinButton.SetEnabled(enabled and #view.CodeBox.Text == MatchConfig.RoomCode.Length)
		view.CodeBox.TextEditable = progress == nil

		local progressText = if isLoading then LOADING_TEXT elseif progress then PROGRESS_TEXTS[progress] else nil
		if progressText then
			local dots = math.floor(tickCount / TICKS_PER_DOT) % (MAX_DOTS + 1)
			view.SetStatus(progressText .. string.rep(".", dots), UiTheme.TextColor)
		else
			view.SetStatus(message, messageColor)
		end
	end

	local function setMessage(text: string, color: Color3)
		message = text
		messageColor = color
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

	-- Gamepad players need something selected to move around the menu.
	local function updateSelection()
		local usesGamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		local ownsSelection = view.Owns(GuiService.SelectedObject)
		if isOpen and not isLoading and usesGamepad then
			if not ownsSelection and not GuiService.MenuIsOpen then
				GuiService.SelectedObject = view.PublicButton.Instance
			end
		elseif ownsSelection then
			GuiService.SelectedObject = nil
		end
	end

	local function runTicker()
		while true do
			task.wait(TICK_INTERVAL)
			tickCount += 1
			if progress and os.clock() >= progressDeadline then
				fail(TIMEOUT_TEXT)
			end
			render() -- Also enables the buttons once canSendAt passes
		end
	end

	local function setOpen(shouldOpen: boolean)
		if shouldOpen == isOpen then
			return
		end
		isOpen = shouldOpen

		if shouldOpen then
			-- Start clean: this may be the return from a match.
			progress = nil
			setMessage("", UiTheme.MutedTextColor)
			view.CodeBox.Text = ""
			render()
			ticker = task.spawn(runTicker)
		else
			if ticker then
				task.cancel(ticker)
				ticker = nil
			end
			view.CodeBox:ReleaseFocus()
		end

		view.SetVisible(shouldOpen)
		CursorController.SetMenuOpen(MENU_NAME, shouldOpen)
		LobbyMenuInputBlocker.SetBlocked(shouldOpen)
		updateSelection()
	end

	view.PublicButton.Instance.Activated:Connect(function()
		send("Searching", requestPublicMatch)
	end)
	view.CreateButton.Instance.Activated:Connect(function()
		send("Creating", requestCreateRoom)
	end)
	view.JoinButton.Instance.Activated:Connect(join)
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
		if not isOpen then
			return -- For example, a failed return to the lobby. Opening the menu starts clean.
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

	local function onPhaseChanged()
		setOpen(folder:GetAttribute(PHASE_ATTRIBUTE) == "Lobby")
	end
	folder:GetAttributeChangedSignal(PHASE_ATTRIBUTE):Connect(onPhaseChanged)
	folder:GetAttributeChangedSignal(SERVER_KIND_ATTRIBUTE):Connect(function()
		isLoading = isMatchServer(folder)
		view.SetLoading(isLoading)
		render()
		updateSelection()
	end)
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
