-- Меню владельца «Гиры»: поиск гиров (оружие, машины, вещи) в каталоге Roblox и выдача любому игроку прямо в игре, без покупки.
-- Гир кладётся в рюкзак и возвращается после гибели; действует до выхода игрока с сервера.
local api = ...
local AvatarEditor = game:GetService("AvatarEditorService")
local InsertService = game:GetService("InsertService")
local Marketplace = game:GetService("MarketplaceService")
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

-- Набор одной кнопкой: все мечи Periastron и предметы, которые выбрал владелец
local SET = {
	69499437, 73829193, 80661504, 80597060, 93136802, 99119240, -- Azure, Grimgold, Chartreuse, Fake Chartreuse, Amethyst, Crimson
	108158379, 120307951, 139577901, 159229806, 233520257, 2544549379, -- Ivory, Noir, Festive, Rainbow, Joyful, Fall
	130113146, 78730532, 129471121, 89487934, 225921000, 718245473, -- Hyperlaser Gun, Body Swap Potion, Trololo Cape, Medusa Head, Rainbow Magic Carpet, TechnoWizard Staff
}
-- Второй набор: известные мечи Roblox. Мечей Periastron выпущено ровно 12, все они в первом
local SWORDS = {
	16641274, 16895215, 37816777, 68603324, 77443704, 81154592, 83704165, -- Illumina, Darkheart, Ghostwalker, Venomshank, Windforce, Firebrand, Ice Dagger
	101191388, 108149175, 158069180, 77443461, 77443491, -- Dual Illumina, Dual Darkhearts, Dual Venomshanks, Sword of Light, Sword of Darkness
	341110180, 1340206957, 1033136271, 501941714, 1678314358, -- Rainbow Omega Katana, Black Hole Sword, Interplanetary Light Sword, Kernel Panic Katana, Crystal Blade
	99199463, 64220933, 105351545, 103359953, 62350883, 743691009, 834681176, 2845994810, -- Frost, Ghostfire, Dragon's Blaze, Shadow, Ancalagon, Blue LAZER, Red LAZER, Valkyrie
}
local BROKEN = { [718245473] = true } -- свой скрипт не работает, вместо него staff.luau
local tools = {}
local function gear(player, item)
	if not tools[item.id] then
		local ok, asset = pcall(InsertService.LoadAsset, InsertService, item.id)
		local tool = ok and asset:FindFirstChildWhichIsA("Tool", true)
		if not tool then
			return false, "Roblox не отдал предмет"
		end
		tool.Parent = nil
		tool:SetAttribute("Given", true)
		tool:SetAttribute("GearId", item.id)
		if BROKEN[item.id] then
			for _, part in tool:GetChildren() do
				if part:IsA("LuaSourceContainer") then
					part:Destroy()
				end
			end
		end
		tools[item.id] = tool
	end
	for _, place in { player:FindFirstChildOfClass("Backpack"), player:FindFirstChild("StarterGear") } do -- из StarterGear предмет вернётся после гибели
		tools[item.id]:Clone().Parent = place
	end
	return true
end
local function owns(player, id)
	for _, place in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		for _, item in place:GetChildren() do
			if item:GetAttribute("GearId") == id then
				return true
			end
		end
	end
	return false
end
-- Выдать набор: чего у игрока ещё нет. Возвращает, сколько выдано и сколько Roblox не отдал
local function giveSet(player, set)
	local given, failed, left = 0, 0, #set
	for _, id in set do
		task.spawn(function()
			if not owns(player, id) then
				local ok, result = pcall(gear, player, { id = id })
				if ok and result then
					given += 1
				else
					failed += 1
				end
			end
			left -= 1
		end)
	end
	local deadline = os.clock() + 30
	while left > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
	return given, failed + left
end
local function takeBack(player) -- забрать всё выданное
	for _, place in { player:FindFirstChildOfClass("Backpack"), player:FindFirstChild("StarterGear"), player.Character } do
		for _, item in place:GetChildren() do
			if item:IsA("Tool") and item:GetAttribute("Given") then
				item:Destroy()
			end
		end
	end
end

local form = remote("CatalogForm")
api.eachPlayer(function(owner)
	if owner.UserId ~= game.CreatorId then
		return
	end
	local gui, card = window("Catalog", "ГИРЫ", UDim2.fromOffset(430, 330))
	local names = strip(card, "Names", 34)
	field(card, "Find", "CatalogForm", "Название гира, ID или ссылка", UDim2.fromOffset(8, 67), UDim2.new(1, -188, 0, 28))
	local find = button(card, "CatalogFind", { Text = "НАЙТИ", Position = UDim2.new(1, -174, 0, 67), Size = UDim2.fromOffset(78, 28) })
	find:SetAttribute("Live", nil)
	find:SetAttribute("Submit", "Find")
	button(card, "CatalogTake", { Text = "ЗАБРАТЬ ВСЁ", TextSize = 10, Position = UDim2.new(1, -90, 0, 67), Size = UDim2.fromOffset(82, 28) })
	button(card, "CatalogSet", { Text = `PERIASTRON И НАБОР ({#SET})`, Position = UDim2.fromOffset(8, 101), Size = UDim2.new(0.5, -11, 0, 28) })
	button(card, "CatalogSwords", { Text = `ИЗВЕСТНЫЕ МЕЧИ ({#SWORDS})`, Position = UDim2.new(0.5, 3, 0, 101), Size = UDim2.new(0.5, -11, 0, 28) })
	local shelf = make("ScrollingFrame", card, {
		Name = "Shelf", Position = UDim2.fromOffset(8, 135), Size = UDim2.new(1, -16, 1, -143), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	make("UIGridLayout", shelf, { CellSize = UDim2.fromOffset(76, 92), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder })

	local target, word = owner.UserId, ""
	local stock, pages, asked, count = {}, nil, 0, 0
	local function say(text)
		card.Status.Text = text
	end
	local function people()
		for _, item in names:GetChildren() do
			if item:IsA("TextButton") then
				item:Destroy()
			end
		end
		if target ~= 0 and not Players:GetPlayerByUserId(target) then
			target = owner.UserId
		end
		chip(names, "To_0", "ВСЕМ", 0)
		for index, player in Players:GetPlayers() do
			chip(names, `To_{player.UserId}`, player.DisplayName, index)
		end
		mark(names, `To_{target}`)
	end
	people()
	api.connect(Players.PlayerAdded, people)
	api.connect(Players.PlayerRemoving, function()
		task.defer(people)
	end)

	local function put(item)
		local key = tostring(item.id)
		if stock[key] then
			return
		end
		stock[key] = item
		count += 1
		local tile = button(shelf, `Give_{key}`, { Text = "", LayoutOrder = count })
		make("ImageLabel", tile, {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 2), Size = UDim2.fromOffset(60, 60),
			Image = `rbxthumb://type=Asset&id={item.id}&w=150&h=150`,
		})
		make("TextLabel", tile, {
			Text = item.name, Font = Enum.Font.GothamMedium, TextSize = 9, TextColor3 = TEXT, BackgroundTransparency = 1, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(3, 62), Size = UDim2.new(1, -6, 0, 28),
		})
	end
	local function clear()
		stock, pages, count = {}, nil, 0
		for _, item in shelf:GetChildren() do
			if item:IsA("GuiButton") then
				item:Destroy()
			end
		end
		shelf.CanvasPosition = Vector2.zero
	end
	local function fill()
		for _, found in pages:GetCurrentPage() do
			put({ id = found.Id, name = found.Name })
		end
		if not pages.IsFinished then
			button(shelf, "CatalogMore", { Text = "ЕЩЁ", LayoutOrder = 1e6 })
		end
	end
	local function byId(id)
		local info = Marketplace:GetProductInfoAsync(id)
		if info.AssetTypeId == Enum.AssetType.Gear.Value then
			put({ id = id, name = info.Name })
		end
	end
	local function search()
		asked += 1
		local mine = asked
		clear()
		say("Ищу…")
		local id = word:match("catalog/(%d+)") or word:match("^%d%d%d%d+$")
		local ok, result = pcall(function()
			if id then
				byId(tonumber(id))
				return nil
			end
			local query = CatalogSearchParams.new()
			query.SearchKeyword = word
			query.AssetTypes = { Enum.AvatarAssetType.Gear }
			return AvatarEditor:SearchCatalogAsync(query)
		end)
		if mine ~= asked then
			return -- уже ищут другое
		end
		if not ok then
			warn("[Каталог]", result)
			say(if id then "Нет такого гира" else "Каталог занят, повторите через минуту")
			return
		end
		if result then
			pages = result
			fill()
		end
		say(if count == 0 then (if id then "Это не гир" else "Ничего не найдено") else `Найдено: {count}. Нажмите, чтобы выдать`)
	end

	local function each(action)
		for _, player in if target == 0 then Players:GetPlayers() else { Players:GetPlayerByUserId(target) } do
			task.spawn(action, player)
		end
	end
	local started = false
	local function press(player, kind, value)
		if player ~= owner or kind ~= "button" then
			return
		end
		local to, key = value:match("^To_(%-?%d+)$"), value:match("^Give_(%d+)$")
		if to then
			target = tonumber(to)
			mark(names, `To_{target}`)
		elseif key and stock[key] then
			local item = stock[key]
			say(`Выдаю: {item.name}`)
			each(function(other)
				local ok, why = gear(other, item)
				say(if not ok then `Не вышло: {why}` else `Выдано {other.DisplayName}: {item.name}`)
			end)
		elseif value == "CatalogSet" or value == "CatalogSwords" then
			say("Выдаю набор…")
			each(function(other)
				local given, failed = giveSet(other, if value == "CatalogSet" then SET else SWORDS)
				say(if failed > 0 then `{other.DisplayName}: выдано {given}, не вышло {failed}` elseif given == 0 then `У {other.DisplayName} уже всё есть` else `Выдано {other.DisplayName}: {given}`)
			end)
		elseif value == "CatalogTake" then
			each(takeBack)
			say("Выданное забрано")
		elseif value == "CatalogMore" and pages and not pages.IsFinished then
			local mine, more = pages, shelf:FindFirstChild("CatalogMore")
			if more then
				more:Destroy()
				if pcall(mine.AdvanceToNextPageAsync, mine) and mine == pages then
					fill()
					say(`Найдено: {count}. Нажмите, чтобы выдать`)
				end
			end
		end
	end
	api.onInput(press)
	api.connect(form.OnServerEvent, function(player, text)
		if player == owner and type(text) == "string" and #text <= 300 then
			word = text:match("^%s*(.-)%s*$")
			search()
		end
	end)
	api.connect(owner:GetAttributeChangedSignal("Panel"), function() -- первая полка появляется при открытии
		if owner:GetAttribute("Panel") == "catalog" and not started then
			started = true
			search()
		end
	end)
	panel(owner, card, "catalog", "CatalogToggle")
	api.add(gui, owner:WaitForChild("PlayerGui"))
end)
return "Гиры готовы"
