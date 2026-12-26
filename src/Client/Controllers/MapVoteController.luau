--!strict
-- Map vote screen, shown during the Voting phase: one card per map with its live vote count.
-- The server counts the votes; this only sends the player's choice and shows it.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local UiTheme = require(ReplicatedStorage.Shared.Config.UiTheme)
local MatchState = require(ReplicatedStorage.Shared.Match.MatchState)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local CursorController = require(script.Parent.CursorController)
local MatchUi = require(script.Parent.MatchUi)

local GUI_NAME = "MapVote"

-- The server silently drops votes that arrive too close together. The margin covers votes that
-- leave spaced out but arrive closer because of the network.
local SEND_INTERVAL = MatchConfig.Requests.VoteInterval + 0.15
-- Each choice is sent again once after this long, in case the first was still dropped. Repeating
-- a vote changes nothing on the server.
local REPEAT_DELAY = 1
local SENDS_PER_CHOICE = 2

local MAX_CONTENT_SIZE = Vector2.new(900, 480)
local FOOTER_PADDING = 6
local SELECTED_STROKE_THICKNESS = 4
local SELECTED_TEXT = "YOUR VOTE"

type Card = {
	MapId: string,
	Button: TextButton,
	Footer: Frame,
	Votes: TextLabel,
	Stroke: UIStroke,
}

type View = {
	Gui: ScreenGui,
	Time: TextLabel,
	ListLayout: UIListLayout,
	Cards: { Card },
}

local MapVoteController = {}

local started = false
local isOpen = false
-- The player's own choice in this vote, or nil.
local choice: string? = nil
local sendsLeft = 0
local lastSentAt = -math.huge
local pendingStep: thread? = nil

local function createCard(map: MatchConfig.MapInfo, order: number): Card
	local button = Instance.new("TextButton")
	button.Name = map.Id
	button.LayoutOrder = order
	button.SelectionOrder = order
	button.AutoButtonColor = false
	button.BackgroundColor3 = map.PlaceholderColor
	button.BorderSizePixel = 0
	button.Text = ""
	MatchUi.AddCorner(button)

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = UiTheme.ErrorTextColor
	stroke.Thickness = SELECTED_STROKE_THICKNESS
	stroke.Enabled = false
	stroke.Parent = button

	local nameHeight = MatchUi.LineHeight(UiTheme.HeadingTextSize)
	local votesHeight = MatchUi.LineHeight(UiTheme.BodyTextSize)

	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.fromScale(0, 1)
	footer.Size = UDim2.new(1, 0, 0, nameHeight + votesHeight + 2 * FOOTER_PADDING)
	footer.BackgroundColor3 = UiTheme.PanelColor
	footer.BackgroundTransparency = UiTheme.PanelTransparency
	footer.BorderSizePixel = 0
	footer.Parent = button
	MatchUi.AddCorner(footer)

	local nameLabel = MatchUi.CreateLabel("MapName", UiTheme.HeadingTextSize, UiTheme.FontBold, UiTheme.TextColor)
	nameLabel.Position = UDim2.fromOffset(FOOTER_PADDING, FOOTER_PADDING)
	nameLabel.Size = UDim2.new(1, -2 * FOOTER_PADDING, 0, nameHeight)
	nameLabel.Text = map.DisplayName
	nameLabel.Parent = footer

	local votes = MatchUi.CreateLabel("Votes", UiTheme.BodyTextSize, UiTheme.Font, UiTheme.TextColor)
	votes.Position = UDim2.fromOffset(FOOTER_PADDING, FOOTER_PADDING + nameHeight)
	votes.Size = UDim2.new(1, -2 * FOOTER_PADDING, 0, votesHeight)
	votes.Parent = footer

	return { MapId = map.Id, Button = button, Footer = footer, Votes = votes, Stroke = stroke }
end

-- Cards side by side on wide screens, stacked on a phone held upright.
local function layoutCards(view: View)
	local screen = view.Gui.AbsoluteSize
	local isWide = screen.X >= screen.Y
	local count = math.max(1, #view.Cards)
	local gapShare = -math.ceil(UiTheme.Gap * (count - 1) / count)

	view.ListLayout.FillDirection = if isWide then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	for _, card in view.Cards do
		card.Button.Size = if isWide then UDim2.new(1 / count, gapShare, 1, 0) else UDim2.new(1, 0, 1 / count, gapShare)
	end
end

local function buildView(): View
	local gui = MatchUi.CreateScreenGui(GUI_NAME, UiTheme.MenuDisplayOrder)
	MatchUi.AddDimmer(gui)

	-- Centered in the space left below the HUD.
	local topSpace = MatchUi.VOTE_HUD_HEIGHT + UiTheme.Gap
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.new(0.5, 0, 0.5, (topSpace - UiTheme.Gap) / 2)
	content.Size = UDim2.new(1, -2 * UiTheme.Padding, 1, -(topSpace + UiTheme.Gap))
	content.BackgroundTransparency = 1
	content.Parent = gui

	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = MAX_CONTENT_SIZE
	sizeLimit.Parent = content

	local headerHeight = MatchUi.LineHeight(UiTheme.HeadingTextSize)
	local title = MatchUi.CreateLabel("Title", UiTheme.HeadingTextSize, UiTheme.FontBold, UiTheme.TextColor)
	title.Size = UDim2.new(0.75, 0, 0, headerHeight)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "Vote for a map"
	title.Parent = content

	local timeLabel = MatchUi.CreateLabel("TimeLeft", UiTheme.HeadingTextSize, UiTheme.FontBold, UiTheme.TextColor)
	timeLabel.AnchorPoint = Vector2.new(1, 0)
	timeLabel.Position = UDim2.fromScale(1, 0)
	timeLabel.Size = UDim2.new(0.25, 0, 0, headerHeight)
	timeLabel.TextXAlignment = Enum.TextXAlignment.Right
	timeLabel.Parent = content

	local cardList = Instance.new("Frame")
	cardList.Name = "Cards"
	cardList.Position = UDim2.fromOffset(0, headerHeight + UiTheme.Gap)
	cardList.Size = UDim2.new(1, 0, 1, -(headerHeight + UiTheme.Gap))
	cardList.BackgroundTransparency = 1
	cardList.Parent = content

	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, UiTheme.Gap)
	listLayout.Parent = cardList

	local cards: { Card } = {}
	for order, map in MatchConfig.Maps do
		local card = createCard(map, order)
		card.Button.Parent = cardList
		table.insert(cards, card)
	end

	return { Gui = gui, Time = timeLabel, ListLayout = listLayout, Cards = cards }
end

local function render(view: View)
	local timeLeft = MatchState.GetTimeLeft()
	view.Time.Text = if timeLeft == MatchState.NO_TIME_LIMIT then "" else `{timeLeft} s`

	for _, card in view.Cards do
		local isChosen = card.MapId == choice
		local votes = MatchState.GetVotes(card.MapId)
		local votesText = if votes == 1 then "1 vote" else `{votes} votes`
		card.Votes.Text = if isChosen then `{votesText} - {SELECTED_TEXT}` else votesText
		card.Stroke.Enabled = isChosen
		card.Footer.BackgroundColor3 = if isChosen then UiTheme.AccentColor else UiTheme.PanelColor
	end
end

local function cancelPendingStep()
	if pendingStep then
		task.cancel(pendingStep)
		pendingStep = nil
	end
end

-- Sends the latest choice as soon as the rate limit allows, repeats it once, and finally checks
-- it against the server's count. Only the newest choice is ever waiting.
local function stepVote(view: View, castVote: RemoteEvent)
	pendingStep = nil
	local mapId = choice
	if not isOpen or not mapId then
		return
	end

	local function continueIn(delaySeconds: number)
		pendingStep = task.delay(delaySeconds, stepVote, view, castVote)
	end

	if sendsLeft > 0 then
		local waitLeft = lastSentAt + SEND_INTERVAL - os.clock()
		if waitLeft > 0 then
			continueIn(waitLeft)
			return
		end
		lastSentAt = os.clock()
		sendsLeft -= 1
		castVote:FireServer(mapId)
		continueIn(REPEAT_DELAY)
	elseif MatchState.GetVotes(mapId) == 0 then
		-- Nobody has a vote on this map, so the server did not take ours. Let the player try again.
		choice = nil
		render(view)
	end
end

local function choose(view: View, castVote: RemoteEvent, mapId: string)
	if not isOpen or choice == mapId then
		return
	end
	choice = mapId
	sendsLeft = SENDS_PER_CHOICE
	render(view)
	cancelPendingStep()
	stepVote(view, castVote)
end

local function selectFirstCard(view: View)
	local firstCard = view.Cards[1]
	if firstCard and not GuiService.SelectedObject then
		MatchUi.SelectForGamepad(firstCard.Button, function()
			return isOpen and not GuiService.SelectedObject
		end)
	end
end

local function setOpen(view: View, shouldOpen: boolean)
	if isOpen == shouldOpen then
		return
	end
	isOpen = shouldOpen
	-- Every vote starts and ends without a choice.
	choice = nil
	sendsLeft = 0
	cancelPendingStep()

	if not shouldOpen then
		MatchUi.ClearSelection(view.Gui)
	end
	view.Gui.Enabled = shouldOpen
	CursorController.SetMenuOpen(GUI_NAME, shouldOpen)
	if shouldOpen then
		layoutCards(view)
		selectFirstCard(view)
	end
end

local function setUp()
	local state = MatchState.GetFolder()
	local castVote = Remotes.Get("CastVote")
	local view = buildView()

	for _, card in view.Cards do
		card.Button.Activated:Connect(function()
			choose(view, castVote, card.MapId)
		end)
	end
	view.Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layoutCards(view)
	end)

	local function selectIfOpen()
		if isOpen then
			selectFirstCard(view)
		end
	end
	-- The player picks up a gamepad, or closes another menu, while the vote is open.
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(selectIfOpen)
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(selectIfOpen)

	local function refresh()
		setOpen(view, MatchState.GetPhase() == "Voting")
		if isOpen then
			render(view)
		end
	end
	state.AttributeChanged:Connect(refresh)
	refresh() -- The player may join in the middle of a vote
end

function MapVoteController.Start()
	if started then
		return
	end
	started = true
	task.spawn(setUp) -- Waits for the server's state; never blocks the other controllers
end

return MapVoteController
