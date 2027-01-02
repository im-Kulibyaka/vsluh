-- Окно владельца «Карты»: какая карта стоит. Выбор запоминается, и серверы перезапускаются (restart.luau): новый
-- сервер строит уже выбранную карту. Саму землю строит grass.luau: сюда только кнопки. Новая карта = строка в MAPS и её вид в Land и grass.
local api = ...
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


local MAPS = { { "valley", "МГЛИСТЫЙ ЛОГ (РЕЖИМ)" }, { "forest", "ЛЕС И ПЕЩЕРА" }, { "fields", "БЕСКОНЕЧНЫЕ ПОЛЯ" }, { "rooms", "БЕСКОНЕЧНЫЙ БЭКРУМС" }, { "kane", "ЛАБИРИНТ KANE PIXELS" }, { "ready", "ГОТОВЫЙ БЭКРУМС" } }
local READY = 1000 -- готовые карты бэкрумс - это "rooms" с числом 1001, 1002... (ready.luau)
local KANE = 2000 -- лабиринт из частей Kane Pixels - "rooms" с числом от 2001
local memory = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local function current()
	local kind, seed = workspace:GetAttribute("Map") or "forest", workspace:GetAttribute("MapSeed")
	if kind == "rooms" and type(seed) == "number" and seed > READY then
		return if seed > KANE then "kane" else "ready"
	end
	return kind
end
local function number() -- какая из готовых карт стоит и сколько их
	return (workspace:GetAttribute("MapSeed") or READY + 1) - READY, workspace:GetAttribute("ReadyMaps") or 1
end
local function choose(kind, seed)
	for attempt = 1, 3 do
		local ok, problem = pcall(memory.SetAsync, memory, "map", { kind = kind, seed = seed })
		if ok then
			workspace:SetAttribute("RestartAsk", os.clock())
			return true
		end
		warn("[Карты] не запомнилось:", problem)
		task.wait(attempt)
	end
	return false -- без записи новый сервер поднял бы прежнюю карту, поэтому не перезапускаем
end
api.eachPlayer(function(owner)
	if owner.UserId ~= game.CreatorId then
		return
	end
	local gui, card = window("Maps", "КАРТЫ", UDim2.fromOffset(250, 290))
	local function line(name, text, order)
		return button(card, name, { Text = text, TextSize = 12, Position = UDim2.fromOffset(8, 34 + order * 36), Size = UDim2.new(1, -16, 0, 32) })
	end
	local rows = {}
	for index, info in MAPS do
		rows[info[1]] = line("MapPick_" .. info[1], info[2], index - 1)
		rows[info[1]]:SetAttribute("Title", info[2])
	end
	local fresh = line("MapFresh", "СОЗДАТЬ НОВЫЕ ПОЛЯ", #MAPS)
	local note, busy = nil, false
	local sure, asked = nil, 0 -- перезапуск касается всех, поэтому нужно второе нажатие
	local GOLD, WAIT = Color3.fromHex("#E8C15A"), 8
	local function refresh()
		local waiting = os.clock() - asked < WAIT
		for kind, item in rows do
			local on = current() == kind
			item.BackgroundColor3, item.BackgroundTransparency, item.TextColor3 = if on then LIGHT else DARK, if on then 0.1 else 0.5, if on then DARK else TEXT
			item.Text = item:GetAttribute("Title") .. (if on then "  ✓" else "")
		end
		fresh.Visible = current() ~= "forest" and current() ~= "valley"
		local which, many = number()
		fresh.Text = if current() == "ready" then `ДРУГАЯ ГОТОВАЯ ({which} из {many})` elseif current() == "rooms" or current() == "kane" then "НОВЫЙ ЛАБИРИНТ" else "СОЗДАТЬ НОВЫЕ ПОЛЯ"
		fresh.BackgroundColor3, fresh.BackgroundTransparency, fresh.TextColor3 = DARK, 0.5, TEXT
		local pressed = if sure and (waiting or note) then card:FindFirstChild(sure) else nil -- вопрос и ответ - на самой нажатой кнопке
		if pressed then
			pressed.Text = note or "НАЖМИТЕ ЕЩЁ РАЗ: ПЕРЕЗАПУСК"
			pressed.BackgroundColor3, pressed.BackgroundTransparency, pressed.TextColor3 = GOLD, 0.05, DARK
		end
	end
	api.onInput(function(player, kind, value)
		if player ~= owner or kind ~= "button" or busy then
			return
		end
		local pick = if value == "MapFresh" then current() else value:match("^MapPick_(%a+)$")
		if not pick or not rows[pick] or value ~= "MapFresh" and pick == current() then
			return
		end
		if sure ~= value or os.clock() - asked > WAIT then
			sure, asked = value, os.clock()
			refresh()
			task.delay(WAIT + 0.1, refresh)
			return
		elseif os.clock() - asked < 0.3 then
			return
		end
		note, busy = "ПЕРЕЗАПУСКАЮ…", true
		refresh()
		local which, many = number()
		local seed = if pick == "kane" then KANE + math.random(1, 996) elseif pick ~= "ready" then math.random(1, 996) elseif current() == "ready" then READY + which % many + 1 else READY + 1
		if not choose(if pick == "ready" or pick == "kane" then "rooms" else pick, seed) then
			note = "НЕ ЗАПОМНИЛОСЬ, ЕЩЁ РАЗ"
			refresh()
		else
			task.wait(50) -- остались на месте: перезапуск не удался
			note = "НЕ ПОЛУЧИЛОСЬ, ЕЩЁ РАЗ"
			refresh()
		end
		task.wait(4)
		sure, note, busy = nil, nil, false
		refresh()
	end)
	for _, name in { "Map", "MapSeed" } do
		api.connect(workspace:GetAttributeChangedSignal(name), refresh)
	end
	refresh()
	panel(owner, card, "maps", "MapsToggle")
	api.add(gui, owner:WaitForChild("PlayerGui"))
end)
return "Окно карт готово"
