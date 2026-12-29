-- Интерфейс: уведомления, статус режима и панель администратора.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local runRemote = remotes:WaitForChild("Run") :: RemoteEvent
local notifyRemote = remotes:WaitForChild("Notify") :: RemoteEvent
local getPanel = remotes:WaitForChild("GetPanel") :: RemoteFunction

local DARK = Color3.fromHex("#1B1C24")
local MID = Color3.fromHex("#2A2C38")
local ACCENT = Color3.fromHex("#7C5CFF")
local WHITE = Color3.fromHex("#F4F4F8")
local GREY = Color3.fromHex("#A9ABBA")
local RED = Color3.fromHex("#C93C4B")

local function make(class: string, properties: { [string]: any }, parent: Instance?): any
	local item = Instance.new(class) :: any
	for key, value in properties do
		item[key] = value
	end
	item.Parent = parent
	return item
end

local function round(item: Instance, radius: number)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, item)
end

local function pad(item: Instance, size: number)
	local value = UDim.new(0, size)
	make("UIPadding", { PaddingLeft = value, PaddingRight = value, PaddingTop = value, PaddingBottom = value }, item)
end

local gui = make("ScreenGui", { Name = "GameInterface", ResetOnSpawn = false, DisplayOrder = 5 }, player:WaitForChild("PlayerGui"))

-- Статус режима -------------------------------------------------------------
local hud = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(280, 50),
	BackgroundColor3 = DARK, BackgroundTransparency = 0.2, TextColor3 = WHITE, Font = Enum.Font.GothamBold,
	TextSize = 16, Visible = false,
}, gui)
round(hud, 10)

task.spawn(function()
	while true do
		local title = ReplicatedStorage:GetAttribute("ModeTitle")
		hud.Visible = title ~= nil
		if title then
			local left = math.max(0, math.ceil((ReplicatedStorage:GetAttribute("ModeEnds") or 0) - workspace:GetServerTimeNow()))
			hud.Text = string.format("%s  %d:%02d\n%s", title, left // 60, left % 60, ReplicatedStorage:GetAttribute("ModeScore") or "")
		end
		task.wait(0.25)
	end
end)

-- Уведомления ---------------------------------------------------------------
local toasts = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -90), Size = UDim2.new(0.9, 0, 0, 200),
	BackgroundTransparency = 1, ZIndex = 20,
}, gui)
make("UISizeConstraint", { MaxSize = Vector2.new(440, 200) }, toasts)
make("UIListLayout", {
	VerticalAlignment = Enum.VerticalAlignment.Bottom, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6),
}, toasts)

local banner = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64), Size = UDim2.new(0.8, 0, 0, 64),
	BackgroundColor3 = ACCENT, BackgroundTransparency = 0.1, TextColor3 = WHITE, Font = Enum.Font.GothamBold,
	TextScaled = true, Visible = false, ZIndex = 20,
}, gui)
make("UISizeConstraint", { MaxSize = Vector2.new(700, 64) }, banner)
make("UITextSizeConstraint", { MaxTextSize = 24 }, banner)
round(banner, 12)
pad(banner, 8)

local bannerVersion = 0
notifyRemote.OnClientEvent:Connect(function(kind: string, text: string, isError: boolean?)
	if kind == "announce" then
		bannerVersion += 1
		local mine = bannerVersion
		banner.Text = text
		banner.Visible = true
		task.delay(5, function()
			if bannerVersion == mine then
				banner.Visible = false
			end
		end)
		return
	end
	local label = make("TextLabel", {
		Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = if isError then RED else DARK,
		BackgroundTransparency = 0.1, TextColor3 = WHITE, Font = Enum.Font.GothamMedium, TextSize = 14, TextWrapped = true,
		Text = text, ZIndex = 21,
	}, toasts)
	round(label, 8)
	pad(label, 9)
	task.delay(math.clamp(#text / 25, 3, 12), function()
		local fade = TweenService:Create(label, TweenInfo.new(0.3), { BackgroundTransparency = 1, TextTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		label:Destroy()
	end)
end)

-- Панель администратора -----------------------------------------------------
local openButton = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6), Size = UDim2.fromOffset(110, 40),
	BackgroundColor3 = ACCENT, TextColor3 = WHITE, Font = Enum.Font.GothamBold, TextSize = 16, Text = "Панель", Visible = false,
}, gui)
round(openButton, 10)

local panel = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.94, 0, 0.88, 0),
	BackgroundColor3 = DARK, Visible = false, ZIndex = 10,
}, gui)
make("UISizeConstraint", { MaxSize = Vector2.new(760, 520) }, panel)
round(panel, 14)
pad(panel, 12)

make("TextLabel", {
	Size = UDim2.new(1, -44, 0, 32), BackgroundTransparency = 1, TextColor3 = WHITE, Font = Enum.Font.GothamBold,
	TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Text = "Панель управления", ZIndex = 11,
}, panel)
local closeButton = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(36, 32),
	BackgroundColor3 = MID, TextColor3 = WHITE, Font = Enum.Font.GothamBold, TextSize = 18, Text = "X", ZIndex = 11,
}, panel)
round(closeButton, 8)

local function scroller(position: UDim2, size: UDim2): any
	local list = make("ScrollingFrame", {
		Position = position, Size = size, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 5,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 11,
	}, panel)
	make("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	return list
end

local playerList = scroller(UDim2.fromOffset(0, 42), UDim2.new(0.3, -8, 1, -142))
local commandList = scroller(UDim2.new(0.3, 0, 0, 42), UDim2.new(0.7, 0, 1, -142))

local hint = make("TextLabel", {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -48), Size = UDim2.new(1, 0, 0, 44),
	BackgroundTransparency = 1, TextColor3 = GREY, Font = Enum.Font.Gotham, TextSize = 13, TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left, Text = "Выберите игрока слева, затем команду справа.", ZIndex = 11,
}, panel)
local input = make("TextBox", {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, -118, 0, 42),
	BackgroundColor3 = MID, TextColor3 = WHITE, PlaceholderColor3 = GREY, Font = Enum.Font.Code, TextSize = 16,
	TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, Text = "", TextTruncate = Enum.TextTruncate.AtEnd,
	PlaceholderText = 'команда или require(ID).load("имя")', ZIndex = 11,
}, panel)
round(input, 8)
pad(input, 10)
local runButton = make("TextButton", {
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(110, 42),
	BackgroundColor3 = ACCENT, TextColor3 = WHITE, Font = Enum.Font.GothamBold, TextSize = 15, Text = "Выполнить", ZIndex = 11,
}, panel)
round(runButton, 8)

local selected = "me"

local function clear(list: Instance)
	for _, item in list:GetChildren() do
		if item:IsA("GuiObject") then
			item:Destroy()
		end
	end
end

local function drawPlayers()
	clear(playerList)
	local entries = { { "me", "Я" }, { "all", "Все" }, { "others", "Все, кроме меня" } }
	for _, other in Players:GetPlayers() do
		if other ~= player then
			table.insert(entries, { other.Name, other.DisplayName })
		end
	end
	for index, entry in entries do
		local button = make("TextButton", {
			Size = UDim2.new(1, -8, 0, 36), BackgroundColor3 = if selected == entry[1] then ACCENT else MID, TextColor3 = WHITE,
			Font = Enum.Font.GothamMedium, TextSize = 14, Text = entry[2], TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = index, ZIndex = 12,
		}, playerList)
		round(button, 8)
		button.Activated:Connect(function()
			selected = entry[1]
			drawPlayers()
		end)
	end
end

local function drawCommands()
	local ok, commands = pcall(function()
		return getPanel:InvokeServer()
	end)
	if not ok or type(commands) ~= "table" then
		return
	end
	clear(commandList)
	local staff, category, order = false, "", 0
	for _, command in commands do
		staff = staff or command.Staff
		order += 1
		if command.Category ~= category then
			category = command.Category
			make("TextLabel", {
				Size = UDim2.new(1, -8, 0, 26), BackgroundTransparency = 1, TextColor3 = GREY, Font = Enum.Font.GothamBold,
				TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Text = category, LayoutOrder = order, ZIndex = 12,
			}, commandList)
			order += 1
		end
		local button = make("TextButton", {
			Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = MID, TextColor3 = WHITE,
			Font = Enum.Font.GothamMedium, TextSize = 14, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
			Text = `/{command.Name} — {command.Help}`, LayoutOrder = order, ZIndex = 12,
		}, commandList)
		round(button, 8)
		pad(button, 9)
		button.Activated:Connect(function()
			hint.Text = `/{command.Name} {command.Args}`
			if command.Name == "require" then
				input.Text = "require("
				input:CaptureFocus()
				return
			end
			-- Имя подставляется только туда, где команда ждёт игрока.
			local wantsPlayer = command.Args:find("^%[?игрок") ~= nil
			local rest = command.Args:gsub("^%[?игрок%]?%s*", "")
			input.Text = command.Name .. (if wantsPlayer then " " .. selected else "")
			if rest ~= "" and rest ~= "[on|off]" then
				input.Text ..= " "
				input:CaptureFocus()
				input.CursorPosition = #input.Text + 1
			end
		end)
	end
	openButton.Visible = staff
	if not staff then
		panel.Visible = false
	end
end

local function run()
	local line = input.Text:match("^%s*(.-)%s*$")
	if line == "" then
		return
	end
	runRemote:FireServer(line)
end

local function togglePanel()
	if openButton.Visible then
		panel.Visible = not panel.Visible
		if panel.Visible then
			drawPlayers()
		end
	end
end

openButton.Activated:Connect(togglePanel)
closeButton.Activated:Connect(togglePanel)
runButton.Activated:Connect(run)
input.FocusLost:Connect(function(enter: boolean)
	if enter then
		run()
	end
end)
UserInputService.InputBegan:Connect(function(key, handled)
	if not handled and key.KeyCode == Enum.KeyCode.F4 then
		togglePanel()
	end
end)
Players.PlayerAdded:Connect(drawPlayers)
Players.PlayerRemoving:Connect(function(other)
	if selected == other.Name then
		selected = "me"
	end
	task.defer(drawPlayers)
end)
player:GetAttributeChangedSignal("PermsVersion"):Connect(drawCommands)
drawCommands()
