-- Меню владельца «Чат за игрока»: текст появляется в чате и облачком над выбранным персонажем.
-- Реплика всегда помечена «(роль)» (src/client/Forms), чтобы её не приняли за слова самого игрока.
local api = ...
local TextService = game:GetService("TextService")
local Players = game:GetService("Players")
local TEXT, DARK, LIGHT = Color3.fromHex("#F0F1F4"), Color3.fromHex("#282A2F"), Color3.fromHex("#DEE0E5")

local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function round(parent, radius)
	make("UICorner", parent, { CornerRadius = UDim.new(0, radius) })
end
local function button(parent, name, properties)
	local item = make("TextButton", nil, { Name = name, Font = Enum.Font.GothamBold, TextColor3 = TEXT, TextSize = 11, BackgroundColor3 = DARK, BackgroundTransparency = 0.5 })
	for key, value in properties do
		item[key] = value
	end
	item:SetAttribute("Live", true)
	round(item, 8)
	item.Parent = parent
	return item
end
-- Серая карточка с заголовком, крестиком и строкой состояния; перетаскивает её src/client/Drag
local function window(name, title, size)
	local gui = make("ScreenGui", nil, { Name = name, ResetOnSpawn = false, DisplayOrder = 5 })
	local card = make("Frame", gui, {
		Name = "Card", Position = UDim2.fromOffset(292, 8), Size = size, BackgroundColor3 = Color3.fromHex("#5E6169"), BackgroundTransparency = 0.25, Active = true, Visible = false,
	})
	card:SetAttribute("Drag", "-")
	round(card, 14)
	make("UIStroke", card, { Color = Color3.fromHex("#D6D8DE"), Transparency = 0.65 })
	make("TextLabel", card, {
		Text = title, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = TEXT, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(12, 4), Size = UDim2.fromOffset(120, 26),
	})
	make("TextLabel", card, {
		Name = "Status", Text = "", Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = LIGHT, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(134, 4), Size = UDim2.new(1, -176, 0, 26),
	})
	button(card, name .. "Close", { Text = "×", TextSize = 18, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), Size = UDim2.fromOffset(30, 26) })
	return gui, card
end
-- Лента кнопок, которую можно листать вбок
local function strip(card, name, y)
	local item = make("ScrollingFrame", card, {
		Name = name, Position = UDim2.fromOffset(8, y), Size = UDim2.new(1, -16, 0, 28), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(),
	})
	make("UIListLayout", item, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
	return item
end
local function chip(parent, name, text, order)
	local item = button(parent, name, { Text = text, LayoutOrder = order, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 28) })
	make("UIPadding", item, { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) })
	return item
end
local function mark(list, chosen) -- выбранная кнопка светлая
	for _, item in list:GetChildren() do
		if item:IsA("TextButton") then
			local on = item.Name == chosen
			item.BackgroundColor3, item.BackgroundTransparency, item.TextColor3 = if on then LIGHT else DARK, if on then 0.1 else 0.5, if on then DARK else TEXT
		end
	end
end
local function field(card, name, form, hint, position, size)
	local box = make("TextBox", nil, {
		Name = name, Text = "", PlaceholderText = hint, PlaceholderColor3 = Color3.fromHex("#A9ACB4"), Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = TEXT,
		BackgroundColor3 = DARK, BackgroundTransparency = 0.35, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true, Position = position, Size = size,
	})
	box:SetAttribute("Form", form)
	round(box, 8)
	make("UIPadding", box, { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) })
	box.Parent = card
	return box
end
local function remote(name)
	local remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
	local old = remotes:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	return api.add(make("RemoteEvent", nil, { Name = name }), remotes)
end
-- Окно открыто, пока открыто меню и выбрана эта панель (атрибут Panel)
local function panel(owner, card, name, toggle)
	local function show()
		card.Visible = owner:GetAttribute("Panel") == name and owner:GetAttribute("MenuOpen") == true
	end
	api.connect(owner:GetAttributeChangedSignal("Panel"), show)
	api.connect(owner:GetAttributeChangedSignal("MenuOpen"), show)
	api.onInput(function(player, kind, value)
		if player == owner and kind == "button" and (value == toggle or value == card.Parent.Name .. "Close") then
			local open = value == toggle and owner:GetAttribute("Panel") ~= name
			owner:SetAttribute("Panel", if open then name else nil)
			if open then
				owner:SetAttribute("PossessMenu", false)
			end
		end
	end)
	show()
end

local talk, form = remote("Talk"), remote("VoiceForm")
api.eachPlayer(function(owner)
	if owner.UserId ~= game.CreatorId then
		return
	end
	local gui, card = window("Voice", "ЧАТ ЗА ИГРОКА", UDim2.fromOffset(340, 106))
	local names = strip(card, "Names", 34)
	local box = field(card, "Words", "VoiceForm", "Что сказать", UDim2.fromOffset(8, 68), UDim2.new(1, -106, 0, 30))
	box:SetAttribute("Clear", true)
	local send = button(card, "VoiceSend", { Text = "СКАЗАТЬ", Position = UDim2.new(1, -92, 0, 68), Size = UDim2.fromOffset(84, 30) })
	send:SetAttribute("Live", nil)
	send:SetAttribute("Submit", "Words")
	local chosen = owner.UserId
	local function list()
		if not card:FindFirstChild("Status") then
			return -- владелец вышел, окна уже нет
		end
		for _, item in names:GetChildren() do
			if item:IsA("TextButton") then
				item:Destroy()
			end
		end
		if not Players:GetPlayerByUserId(chosen) then
			chosen = owner.UserId
		end
		for index, player in Players:GetPlayers() do
			chip(names, `Voice_{player.UserId}`, player.DisplayName, index)
		end
		mark(names, `Voice_{chosen}`)
	end
	list()
	api.connect(Players.PlayerAdded, list)
	api.connect(Players.PlayerRemoving, function()
		task.defer(list)
	end)
	api.onInput(function(player, kind, value)
		local id = player == owner and kind == "button" and tonumber(value:match("^Voice_(%-?%d+)$"))
		if id then
			chosen = id
			mark(names, `Voice_{chosen}`)
		end
	end)
	local free = 0
	api.connect(form.OnServerEvent, function(player, text)
		if player ~= owner or type(text) ~= "string" or os.clock() < free then
			return
		end
		text = text:gsub("%c", " "):match("^%s*(.-)%s*$")
		local size = utf8.len(text)
		if not size or size == 0 or size > 200 then
			card.Status.Text = if size == 0 then "Напишите текст" else "Не больше 200 букв"
			return
		end
		free = os.clock() + 0.5
		local speaker = Players:GetPlayerByUserId(chosen)
		-- Любой текст в Roblox обязан пройти фильтр; автором считается тот, кто его написал, то есть владелец
		local ok, clean = pcall(function()
			return TextService:FilterStringAsync(text, owner.UserId, Enum.TextFilterContext.PublicChat):GetNonChatStringForBroadcastAsync()
		end)
		if not ok or not speaker then
			card.Status.Text = "Не отправлено, попробуйте ещё раз"
			return
		end
		talk:FireAllClients(speaker.UserId, clean)
		card.Status.Text = `Сказано за {speaker.DisplayName}`
	end)
	panel(owner, card, "voice", "ChatToggle")
	api.add(gui, owner:WaitForChild("PlayerGui"))
end)
return "Чат за игрока готов"
