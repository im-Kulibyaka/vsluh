-- Скрываемое меню владельца игры: серая полупрозрачная карточка с переключателями.
-- Здесь только вид: нажатия обрабатывают fog, night и monster, а состояние берётся из атрибутов,
-- которые они выставляют (FogOn, DayPhase, IsMonster, MonsterKind, EspOn).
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
		Name = "Card", Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(380, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.45, Active = true,
	})
	make("UIGradient", card, { Rotation = 90, Color = ColorSequence.new(Color3.fromHex("#787B83"), Color3.fromHex("#4A4D54")) })
	round(card, 14)
	outline(card)
	make("UIScale", card, { Scale = 0.72 }) -- на экране 274 точки в ширину; окна справа (kick, voice и другие) стоят с 292
	local gap = UDim.new(0, 8)
	make("UIPadding", card, { PaddingLeft = gap, PaddingRight = gap, PaddingTop = gap, PaddingBottom = gap })
	make("UIListLayout", card, { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
	local title = make("Frame", card, { Name = "Head", Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1 })
	card:SetAttribute("Drag", "MenuShow") -- перетаскивает src/client/Drag; кнопка с полосками едет вместе с карточкой
	round(make("Frame", title, { -- ручка: видно, за что тянуть
		Name = "Grip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.52, 0.5), Size = UDim2.fromOffset(34, 5), BackgroundColor3 = LIGHT, BackgroundTransparency = 0.5,
	}), 3)
	make("TextLabel", title, {
		Text = "МЕНЮ", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromHex("#D3D5DB"), BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -50, 1, 0), TextXAlignment = Enum.TextXAlignment.Left,
	})
	local hide = button(title, "MenuHide", {
		Text = "‹", TextSize = 20, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(56, 34),
		BackgroundColor3 = DARK, BackgroundTransparency = 0.5,
	})
	round(hide, 9)
	-- Ячейка: какая по счёту из count в строке line
	local function cell(item, index, count, line)
		item.Position = UDim2.new(index / count, index * 6 / count, 0, line * 39)
		item.Size = UDim2.new(1 / count, -6 * (count - 1) / count, 0, item.Size.Y.Offset)
	end
	local function group(order, name, height)
		return make("Frame", card, { Name = name, LayoutOrder = order, Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1 })
	end
	local switches = group(1, "Switches", 34)
	local fogRow, fog = row(switches, 1, "FogToggle", "Туман")
	local dayRow = button(switches, "DayToggle", { -- каждое нажатие - следующее время: night.luau
		Text = "", TextSize = 13, BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Size = UDim2.fromOffset(0, 34),
	})
	round(dayRow, 9)
	local espRow, esp = row(switches, 3, "EspToggle", "ESP")
	-- Ползунки тумана: тянет их src/client/Sliders, действие в fog.luau
	local function slider(parent, side, name, label, usual)
		local power = make("TextButton", parent, {
			Name = name, Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Text = "", AutoButtonColor = false,
		})
		cell(power, side, 2, 0)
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
	local mists, lampRow, tunes = group(2, "Mists", 46), group(3, "Lamps", 46), group(5, "Tunes", 46)
	local power, height = slider(mists, 0, "FogPower", "Туман", 74), slider(mists, 1, "FogHeight", "Высота", 60)
	local bright = slider(mists, 2, "LampBright", "Фонарь", 100 / 3) -- яркость всех фонарей, от 0 до 300%: flashlight.luau
	bright:SetAttribute("Max", 300)
	bright:SetAttribute("Steps", 60) -- по 5%
	for index, item in { power, height, bright } do
		cell(item, index - 1, 3, 0)
	end
	local lamps = slider(lampRow, 0, "LampClear", "Фонари и туман", 50) -- насколько фонари игроков рассеивают туман: flashlight.luau
	cell(lamps, 0, 2, 0)
	local aimRow, aims = row(lampRow, 2, "TargetsToggle", "Мишени") -- поставить или убрать: targets.luau
	aimRow.Size = UDim2.fromOffset(0, 46)
	cell(aimRow, 1, 2, 0)
	local ceiling = slider(lampRow, 1, "KaneLight", "Лампы", 50) -- яркость ламп в лабиринте Kane Pixels: kanelight.luau
	local days = group(4, "Days", 56)
	local hour = slider(days, 0, "DayHour", "Время", 58) -- время суток: night.luau
	hour:SetAttribute("Clock", true)
	hour:SetAttribute("Steps", 288) -- по пять минут
	hour.Position, hour.Size = UDim2.fromOffset(44, 0), UDim2.new(1, -88, 1, 0)
	hour.Title.TextSize, hour.Amount.TextSize = 13, 16
	hour.Bar.Position, hour.Bar.Size, hour.Bar.Knob.Size = UDim2.new(0, 16, 1, -20), UDim2.new(1, -32, 0, 9), UDim2.fromOffset(22, 22)
	for _, info in { { "HourBack", "‹", 0 }, { "HourNext", "›", 1 } } do
		round(button(days, info[1], {
			Text = info[2], TextSize = 24, AnchorPoint = Vector2.new(info[3], 0), Position = UDim2.fromScale(info[3], 0), Size = UDim2.new(0, 38, 1, 0),
			BackgroundColor3 = DARK, BackgroundTransparency = 0.5,
		}), 9)
	end
	-- Только пока вы вендиго; действие в monster.luau
	local size, harm = slider(tunes, 0, "WendigoSize", "Размер", 50), slider(tunes, 1, "WendigoDamage", "Урон", 50)
	-- Только пока вы гончая; действие в beast.luau
	local paces = group(6, "Paces", 46)
	local pace = slider(paces, 0, "BeastSpeed", "Скорость", 30)
	cell(pace, 0, 1, 0)
	pace:SetAttribute("Low", 20)
	pace:SetAttribute("Top", 10000)
	-- Только пока вы Harken: рост в студах, от Locust до пяти Organator; действие в harken.luau
	local statures = group(6, "Statures", 46)
	local stature = slider(statures, 0, "HarkenSize", "Рост", 32)
	cell(stature, 0, 1, 0)
	stature:SetAttribute("Low", 26)
	stature:SetAttribute("Top", 155)
	-- Монстры: кнопка светлая, пока вы этот монстр
	local beasts = group(7, "Beasts", 73)
	local lights = {}
	for index, info in {
		{ "MonsterToggle", "Вендиго", "wendigo" }, { "LocustToggle", "Locust", "locust" }, { "OrganatorToggle", "Organator", "organator" },
		{ "HeadToggle", "Голова", "head" }, { "StingerToggle", "Жало", "stinger" }, { "BeastToggle", "Гончая", "beast" }, { "SpiderToggle", "Паук", "spider" }, { "HarkenToggle", "Harken", "harken" }, { "PossessToggle", "Вселиться" },
	} do
		local item = button(beasts, info[1], {
			Text = info[2], TextSize = 13, BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Size = UDim2.fromOffset(0, 34),
		})
		cell(item, (index - 1) % 5, 5, (index - 1) // 5)
		round(item, 9)
		lights[item] = info[3] or ""
	end
	local graves = button(beasts, "BodiesClean", { -- bodies.luau
		Text = "Убрать тела", TextScaled = true, TextWrapped = true, BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Size = UDim2.fromOffset(0, 34),
	})
	make("UITextSizeConstraint", graves, { MaxTextSize = 13 })
	local edge = UDim.new(0, 4)
	make("UIPadding", graves, { PaddingLeft = edge, PaddingRight = edge, PaddingTop = edge, PaddingBottom = edge })
	cell(graves, 4, 5, 1)
	round(graves, 9)
	-- Окна: voice, catalog, exit, kick, scare, hub; скрипты: infinite, knife; действия: MapReset (grass), ServerClean и ServerRestart (restart)
	local windows = group(11, "Windows", 151)
	local scripts, actions = {}, { [graves] = "Убрать тела" }
	for index, info in {
		{ "ChatToggle", "Чат" }, { "CatalogToggle", "Гиры" }, { "CaveToggle", "Пещера" }, { "KickToggle", "Кик" },
		{ "ScareToggle", "Скримеры" }, { "HubToggle", "Скрипты", "HubName" }, { "KnifeToggle", "Нож", "KnifeOn" }, { "FlyGuiToggle", "Fly GUI", "FlyGuiOn" },
		{ "YieldToggle", "Infinite Yield", "YieldOn" }, { "MapReset", "Сброс карты" }, { "ServerClean", "Очистка" }, { "ServerRestart", "Перезапуск" },
	} do
		local item = button(windows, info[1], {
			Text = info[2], TextScaled = true, TextWrapped = true, BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Size = UDim2.fromOffset(0, 34),
		})
		make("UITextSizeConstraint", item, { MaxTextSize = 13 })
		local pad = UDim.new(0, 4)
		make("UIPadding", item, { PaddingLeft = pad, PaddingRight = pad, PaddingTop = pad, PaddingBottom = pad })
		cell(item, (index - 1) % 4, 4, (index - 1) // 4)
		round(item, 9)
		if info[3] then
			scripts[item] = info[3]
		elseif index > 9 then
			actions[item] = info[2]
		end
	end

	-- Какая карта стоит и выбор другой: maps.luau
	local map = button(windows, "MapsToggle", { Text = "", TextScaled = true, BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Size = UDim2.fromOffset(0, 34) })
	make("UITextSizeConstraint", map, { MaxTextSize = 13 })
	cell(map, 0, 3, 3)
	local shades = button(windows, "ShadersToggle", { Text = "Шейдеры", TextSize = 13, BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Size = UDim2.fromOffset(0, 34) }) -- shaders.luau
	cell(shades, 1, 3, 3)
	round(shades, 9)
	round(map, 9)
	local godRow, god = row(windows, 20, "GodToggle", "Бессмертие") -- god.luau
	cell(godRow, 2, 3, 3)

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
		if not player.Parent then
			return -- вышел: окна уже нет
		end
		card.Visible, show.Visible = open[player], not open[player]
		player:SetAttribute("MenuOpen", open[player]) -- при открытом меню head и monster убирают джойстики головы
		for item, usual in actions do -- «Точно?», «Убираю…» и другие ответы
			item.Text = workspace:GetAttribute(item.Name) or usual
		end
		map.Text = `Карты: {({ valley = "лог", fields = "поля", rooms = "бэкрумс" })[workspace:GetAttribute("Map")] or "лес и пещера"}`
		fog(workspace:GetAttribute("FogOn"))
		dayRow.Text = `{workspace:GetAttribute("DayPhase") or "День"}  ›`
		aims(workspace:GetAttribute("TargetsOn"))
		god(player:GetAttribute("GodOn"))
		local shaded = (player:GetAttribute("Shaders") or "") ~= ""
		shades.BackgroundColor3, shades.BackgroundTransparency, shades.TextColor3 = if shaded then LIGHT else DARK, if shaded then 0.15 else 0.5, if shaded then DARK else TEXT
		hour:SetAttribute("Value", workspace:GetAttribute("DayHour") or 58)
		for item, name in scripts do
			local running = player:GetAttribute(name) == true or type(player:GetAttribute(name)) == "string"
			item.BackgroundColor3, item.BackgroundTransparency, item.TextColor3 = if running then LIGHT else DARK, if running then 0.15 else 0.5, if running then DARK else TEXT
		end
		power:SetAttribute("Value", workspace:GetAttribute("FogPower") or 74)
		height:SetAttribute("Value", workspace:GetAttribute("FogHeight") or 60)
		bright:SetAttribute("Value", workspace:GetAttribute("LampBright") or 100 / 3)
		lamps:SetAttribute("Value", workspace:GetAttribute("LampClear") or 50)
		ceiling:SetAttribute("Value", workspace:GetAttribute("KaneLight") or 50)
		ceiling.Visible = workspace:GetAttribute("Map") == "rooms" and (workspace:GetAttribute("MapSeed") or 0) > 2000
		lamps.Title.Text = if ceiling.Visible then "Рассеив." else "Фонари и туман" -- втроём тесно
		for index, item in if ceiling.Visible then { lamps, ceiling, aimRow } else { lamps, aimRow } do
			cell(item, index - 1, if ceiling.Visible then 3 else 2, 0)
		end
		for item, kind in lights do
			local on = if kind == "" then player:GetAttribute("PossessMenu") or player:FindFirstChild("PossessTarget") ~= nil
				else player:GetAttribute("MonsterKind") == kind
			item.BackgroundColor3, item.BackgroundTransparency = if on then LIGHT else DARK, if on then 0.15 else 0.5
			item.TextColor3 = if on then DARK else TEXT
		end
		for _, item in { size, harm } do
			item:SetAttribute("Value", workspace:GetAttribute(item.Name) or 50)
		end
		pace:SetAttribute("Value", workspace:GetAttribute("BeastSpeed") or 30)
		stature:SetAttribute("Value", workspace:GetAttribute("HarkenSize") or 32)
		statures.Visible = player:GetAttribute("MonsterKind") == "harken"
		paces.Visible = player:GetAttribute("MonsterKind") == "beast"
		tunes.Visible = player:GetAttribute("MonsterKind") == "wendigo"
		esp(player:GetAttribute("EspOn"))
		espRow.Visible = player:GetAttribute("IsMonster") == true
		local count = if espRow.Visible then 3 else 2
		for index, item in { fogRow, dayRow, espRow } do
			cell(item, index - 1, count, 0)
		end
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
