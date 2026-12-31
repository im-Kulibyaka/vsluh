-- Скрываемое меню владельца игры: серая полупрозрачная карточка с переключателями.
-- Здесь только вид: нажатия обрабатывают fog, night и monster, а состояние берётся из атрибутов,
-- которые они выставляют (FogOn, IsDay, IsMonster, MonsterKind, EspOn).
local api = ...
local TweenService = game:GetService("TweenService")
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
local function outline(parent)
	make("UIStroke", parent, {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Color3.fromHex("#D6D8DE"), Transparency = 0.65, Thickness = 1,
	})
end
local function button(parent, name, properties)
	properties.Name, properties.Font, properties.TextColor3 = name, Enum.Font.GothamBold, TEXT
	local item = make("TextButton", parent, properties)
	item:SetAttribute("Live", true)
	return item
end

local function row(parent, order, name, label)
	local item = button(parent, name, {
		LayoutOrder = order, Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = DARK, BackgroundTransparency = 0.5,
		Text = label, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	})
	round(item, 9)
	make("UIPadding", item, { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 8) })
	local track = make("Frame", item, {
		Name = "Track", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(34, 18),
		BackgroundColor3 = DARK, BackgroundTransparency = 0.3,
	})
	round(track, 9)
	local knob = make("Frame", track, {
		Name = "Knob", Position = UDim2.fromOffset(2, 2), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.fromHex("#8B8E96"),
	})
	round(knob, 7)
	local shown
	return item, function(on)
		on = on == true
		if on == shown then
			return
		end
		shown = on
		local info = TweenInfo.new(0.18)
		TweenService:Create(track, info, { BackgroundColor3 = if on then LIGHT else DARK, BackgroundTransparency = if on then 0.15 else 0.3 }):Play()
		TweenService:Create(knob, info, {
			Position = UDim2.fromOffset(if on then 18 else 2, 2), BackgroundColor3 = Color3.fromHex(if on then "#3C3E45" else "#8B8E96"),
		}):Play()
	end
end

local open = {}
api.eachPlayer(function(player)
	if player.UserId ~= game.CreatorId then
		return
	end
	local gui = make("ScreenGui", nil, { Name = "MainMenu", ResetOnSpawn = false })
	local card = make("Frame", gui, {
		Name = "Card", Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(176, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.45, Active = true,
	})
	make("UIGradient", card, { Rotation = 90, Color = ColorSequence.new(Color3.fromHex("#787B83"), Color3.fromHex("#4A4D54")) })
	round(card, 14)
	outline(card)
	local zoom = make("UIScale", card, { Scale = 0.62 })
	local gap = UDim.new(0, 8)
	make("UIPadding", card, { PaddingLeft = gap, PaddingRight = gap, PaddingTop = gap, PaddingBottom = gap })
	make("UIListLayout", card, { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
	local title = make("Frame", card, { Name = "Head", Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1 })
	card:SetAttribute("Drag", "MenuShow") -- перетаскивает src/client/Drag; кнопка с полосками едет вместе с карточкой
	round(make("Frame", title, { -- ручка: видно, за что тянуть
		Name = "Grip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.52, 0.5), Size = UDim2.fromOffset(34, 5), BackgroundColor3 = LIGHT, BackgroundTransparency = 0.5,
	}), 3)
	make("TextLabel", title, {
		Text = "МЕНЮ", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromHex("#D3D5DB"), BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -50, 1, 0), TextXAlignment = Enum.TextXAlignment.Left,
	})
	local hide = button(title, "MenuHide", {
		Text = "‹", TextSize = 20, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(46, 38),
		BackgroundColor3 = DARK, BackgroundTransparency = 0.5,
	})
	round(hide, 9)
	local _, fog = row(card, 1, "FogToggle", "Туман")
	-- Ползунки тумана: тянет их src/client/Sliders, действие в fog.luau
	local function slider(order, name, label, usual)
		local power = make("TextButton", card, {
			Name = name, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Text = "", AutoButtonColor = false,
		})
		round(power, 9)
		local function caption(part, side)
			return make("TextLabel", power, {
				Name = part, Text = label, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = TEXT, BackgroundTransparency = 1,
				Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -20, 0, 16), TextXAlignment = side,
			})
		end
		caption("Title", Enum.TextXAlignment.Left)
		caption("Amount", Enum.TextXAlignment.Right).Text = ""
		local bar = make("Frame", power, {
			Name = "Bar", Position = UDim2.new(0, 16, 1, -15), Size = UDim2.new(1, -32, 0, 6), BackgroundColor3 = DARK, BackgroundTransparency = 0.2,
		})
		round(bar, 3)
		round(make("Frame", bar, { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = LIGHT, BackgroundTransparency = 0.2 }), 3)
		round(make("Frame", bar, {
			Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = LIGHT,
		}), 8)
		power:SetAttribute("Value", workspace:GetAttribute(name) or usual)
		power:SetAttribute("Slider", name)
		return power
	end
	local power, height = slider(2, "FogPower", "Сила тумана", 74), slider(3, "FogHeight", "Высота тумана", 60)
	local lamps = slider(4, "LampClear", "Фонари и туман", 50) -- насколько фонари игроков рассеивают туман: flashlight.luau
	local _, day = row(card, 5, "DayToggle", "День")
	-- Монстры: кнопка светлая, пока вы этот монстр
	local beasts = make("Frame", card, { Name = "Beasts", LayoutOrder = 6, Size = UDim2.new(1, 0, 0, 72), BackgroundTransparency = 1 })
	local lights = {}
	for index, info in {
		{ "MonsterToggle", "Вендиго", "wendigo" }, { "LocustToggle", "Locust", "locust" }, { "OrganatorToggle", "Organator", "organator" },
		{ "HeadToggle", "Голова", "head" }, { "StingerToggle", "Жало", "stinger" }, { "PossessToggle", "Вселиться" },
	} do
		local side, line = (index - 1) % 3, (index - 1) // 3
		local item = button(beasts, info[1], {
			Text = info[2], TextSize = 10, BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Position = UDim2.new(side / 3, side * 2, 0, line * 38), Size = UDim2.new(1 / 3, -4, 0, 34),
		})
		round(item, 9)
		lights[item] = info[3] or ""
	end
	-- Только пока вы вендиго; действие в monster.luau
	local size, harm = slider(7, "WendigoSize", "Размер", 50), slider(8, "WendigoDamage", "Урон", 50)
	local espRow, esp = row(card, 10, "EspToggle", "ESP")

	-- Окна: voice.luau, catalog.luau, exit.luau, kick.luau, scare.luau; MapReset - действие, его выполняет grass.luau
	local windows = make("Frame", card, { Name = "Windows", LayoutOrder = 11, Size = UDim2.new(1, 0, 0, 110), BackgroundTransparency = 1 })
	for side, info in { { "ChatToggle", "Чат" }, { "CatalogToggle", "Гиры" }, { "CaveToggle", "Пещера" } } do
		round(button(windows, info[1], {
			Text = info[2], TextSize = 11, BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Position = UDim2.new((side - 1) / 3, (side - 1) * 2, 0, 0), Size = UDim2.new(1 / 3, -4, 0, 34),
		}), 9)
	end
	for side, info in { { "KickToggle", "Кик" }, { "ScareToggle", "Скримеры" } } do
		round(button(windows, info[1], {
			Text = info[2], TextSize = 11, BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Position = UDim2.new((side - 1) / 2, (side - 1) * 3, 0, 38), Size = UDim2.new(1 / 2, -3, 0, 34),
		}), 9)
	end

	local reset = button(windows, "MapReset", {
		Text = "Сброс карты", TextSize = 11, BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Position = UDim2.fromOffset(0, 76), Size = UDim2.new(1, 0, 0, 34),
	})
	round(reset, 9)

	-- Свёрнутый вид: одна кнопка с тремя полосками
	local show = button(gui, "MenuShow", {
		Text = "", Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(36, 36),
		BackgroundColor3 = Color3.fromHex("#6B6E75"), BackgroundTransparency = 0.5,
	})
	round(show, 14)
	outline(show)
	for line = 0, 2 do
		make("Frame", show, {
			Position = UDim2.fromOffset(10, 11 + line * 6), Size = UDim2.fromOffset(16, 2), BackgroundColor3 = TEXT, BorderSizePixel = 0,
		})
	end

	open[player] = true
	local function refresh()
		card.Visible, show.Visible = open[player], not open[player]
		player:SetAttribute("MenuOpen", open[player]) -- при открытом меню head и monster убирают джойстики головы
		reset.Text = workspace:GetAttribute("MapReset") or "Сброс карты"
		fog(workspace:GetAttribute("FogOn"))
		day(workspace:GetAttribute("IsDay"))
		power:SetAttribute("Value", workspace:GetAttribute("FogPower") or 74)
		height:SetAttribute("Value", workspace:GetAttribute("FogHeight") or 60)
		lamps:SetAttribute("Value", workspace:GetAttribute("LampClear") or 50)
		for item, kind in lights do
			local on = if kind == "" then player:GetAttribute("PossessMenu") or player:FindFirstChild("PossessTarget") ~= nil
				else player:GetAttribute("MonsterKind") == kind
			item.BackgroundColor3, item.BackgroundTransparency = if on then LIGHT else DARK, if on then 0.15 else 0.5
			item.TextColor3 = if on then DARK else TEXT
		end
		zoom.Scale = if player:GetAttribute("MonsterKind") == "wendigo" then 0.54 else 0.62 -- с двумя лишними ползунками меню иначе не влезает по высоте
		for _, item in { size, harm } do
			item:SetAttribute("Value", workspace:GetAttribute(item.Name) or 50)
			item.Visible = player:GetAttribute("MonsterKind") == "wendigo"
		end
		esp(player:GetAttribute("EspOn"))
		espRow.Visible = player:GetAttribute("IsMonster") == true
	end
	refresh()
	api.connect(player:GetAttributeChangedSignal("MonsterKind"), function()
		if player:GetAttribute("MonsterKind") == "head" then
			open[player] = false -- у головы на месте меню джойстики
			refresh()
		end
	end)
	api.connect(player:GetAttributeChangedSignal("PossessMenu"), function()
		if player:GetAttribute("PossessMenu") then
			player:SetAttribute("Panel", nil) -- списки открываются на одном месте
		end
	end)
	api.connect(workspace.AttributeChanged, refresh)
	api.connect(player.AttributeChanged, refresh)
	api.onInput(function(from, kind, value)
		if from == player and kind == "button" and (value == "MenuHide" or value == "MenuShow") then
			open[player] = value == "MenuShow"
			refresh()
		end
	end)
	api.add(gui, player:WaitForChild("PlayerGui"))
end)
return "Меню готово"
