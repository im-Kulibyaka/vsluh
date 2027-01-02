-- Меню владельца «Скримеры»: картинка с криком на весь экран выбранного игрока или всех, кроме владельца.
-- Картинки и звуки готовые, из магазина Roblox. Показывает src/client/Scare; здесь список и кнопки.
local api = ...
local Players = game:GetService("Players")
local FACES = { -- имя, название, картинка, крик
	{ "smile", "Улыбка", 1243374081, 104210546222583 }, { "nightmare", "Кошмар", 303041331, 114342167442853 },
	{ "huggy", "Хагги", 7775787392, 77129075685289 }, { "figure", "Фигура", 11347971999, 132287165710104 },
	{ "glitch", "A-90", 12351005389, 84909470598244 }, { "foxy", "Фокси", 189203248, 93093877629089 },
	{ "beast", "Тварь", 1146185601, 130990524400761 }, { "grin", "Оскал", 18558702152, 6150329916 },
}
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


local signal = remote("Scare")
local all = {} -- телефон загружает всё заранее, чтобы скример появлялся сразу
for index, info in FACES do
	all[index] = { `rbxthumb://type=Asset&id={info[3]}&w=420&h=420`, `rbxassetid://{info[4]}` }
end
signal:SetAttribute("List", game:GetService("HttpService"):JSONEncode(all))
api.eachPlayer(function(owner)
	if owner.UserId ~= game.CreatorId then
		return
	end
	local gui, card = window("Scare", "СКРИМЕРЫ", UDim2.fromOffset(340, 106))
	local names, looks = strip(card, "Names", 34), strip(card, "Looks", 69)
	looks.Size = UDim2.new(1, -106, 0, 28)
	for index, info in FACES do
		chip(looks, `ScareLook_{info[1]}`, info[2], index)
	end
	button(card, "ScareSend", { Text = "НАПУГАТЬ", BackgroundColor3 = Color3.fromHex("#8C2F2F"), BackgroundTransparency = 0.2, Position = UDim2.new(1, -92, 0, 69), Size = UDim2.fromOffset(84, 28) })
	local chosen, look = 0, FACES[1]
	local function list()
		if not card:FindFirstChild("Status") then
			return -- владелец вышел, окна уже нет
		end
		for _, item in names:GetChildren() do
			if item:IsA("TextButton") then
				item:Destroy()
			end
		end
		if chosen ~= 0 and not Players:GetPlayerByUserId(chosen) then
			chosen = 0
		end
		chip(names, "Scare_0", "ВСЕ, КРОМЕ МЕНЯ", 0)
		for index, player in Players:GetPlayers() do
			chip(names, `Scare_{player.UserId}`, player.DisplayName, index)
		end
		mark(names, `Scare_{chosen}`)
	end
	list()
	mark(looks, `ScareLook_{look[1]}`)
	api.connect(Players.PlayerAdded, list)
	api.connect(Players.PlayerRemoving, function()
		task.defer(list)
	end)
	local free = 0
	api.onInput(function(player, kind, value)
		if player ~= owner or kind ~= "button" then
			return
		end
		local id = tonumber(value:match("^Scare_(%-?%d+)$"))
		local name = value:match("^ScareLook_(%a+)$")
		if id then
			chosen = id
			mark(names, `Scare_{chosen}`)
		elseif name then
			for _, info in FACES do
				if info[1] == name then
					look = info
				end
			end
			mark(looks, `ScareLook_{look[1]}`)
		elseif value == "ScareSend" and os.clock() > free then
			free = os.clock() + 2
			local count = 0
			for _, target in Players:GetPlayers() do
				if target.UserId == chosen or chosen == 0 and target ~= owner then
					signal:FireClient(target, table.find(FACES, look))
					count += 1
				end
			end
			card.Status.Text = if count == 0 then "Кроме вас, никого нет" else `Напугано: {count}`
		end
	end)
	panel(owner, card, "scare", "ScareToggle")
	api.add(gui, owner:WaitForChild("PlayerGui"))
end)
return "Скримеры готовы"
