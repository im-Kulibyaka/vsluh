-- Меню владельца «Каталог»: поиск по каталогу Roblox и выдача любому игроку прямо в игре, без покупки.
-- Вещи и оружие кладутся в инвентарь, шапки, одежда, тела и анимации надеваются. Действует до выхода игрока с сервера.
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
		Name = "Card", Position = UDim2.fromOffset(134, 8), Size = size, BackgroundColor3 = Color3.fromHex("#5E6169"), BackgroundTransparency = 0.25, Active = true, Visible = false,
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
local function kindOf(id) -- номер типа из карточки товара -> имя, как в поиске
	for _, item in Enum.AssetType:GetEnumItems() do
		if item.Value == id then
			return item.Name
		end
	end
	return ""
end

local GROUPS = {
	{ "all", "ВСЁ" }, { "gear", "ОРУЖИЕ И ВЕЩИ", { "Gear" } }, { "hat", "ШАПКИ", { "Hat" } }, { "hair", "ВОЛОСЫ", { "HairAccessory" } },
	{ "face", "ЛИЦА", { "Face", "FaceAccessory" } }, { "body", "АКСЕССУАРЫ", { "NeckAccessory", "ShoulderAccessory", "FrontAccessory", "BackAccessory", "WaistAccessory" } },
	{ "wear", "ОДЕЖДА", { "Shirt", "Pants", "TShirt", "ShirtAccessory", "TShirtAccessory", "PantsAccessory", "JacketAccessory", "SweaterAccessory", "ShortsAccessory", "DressSkirtAccessory" } },
	{ "bundle", "НАБОРЫ" },
}
local RIGID = { Hat = "HatAccessory", HairAccessory = "HairAccessory", FaceAccessory = "FaceAccessory", NeckAccessory = "NeckAccessory", ShoulderAccessory = "ShouldersAccessory", FrontAccessory = "FrontAccessory", BackAccessory = "BackAccessory", WaistAccessory = "WaistAccessory" }
local PLAIN = { Shirt = "Shirt", Pants = "Pants", TShirt = "GraphicTShirt", Face = "Face", Head = "Head", DynamicHead = "Head", Torso = "Torso", LeftArm = "LeftArm", RightArm = "RightArm", LeftLeg = "LeftLeg", RightLeg = "RightLeg" }
for _, name in { "Climb", "Fall", "Idle", "Jump", "Run", "Swim", "Walk", "Mood" } do
	PLAIN[name .. "Animation"] = name .. "Animation"
end

-- Добавить вещь к внешности. false - такой тип надеть нельзя
local function add(look, item)
	local field = RIGID[item.kind]
	if item.kind == "Bundle" then
		local some = false
		for _, part in item.parts do
			some = add(look, part) or some
		end
		return some
	elseif field then
		if not table.find(look[field]:split(","), tostring(item.id)) then
			look[field] = if look[field] == "" then tostring(item.id) else `{look[field]},{item.id}`
		end
		return true
	elseif PLAIN[item.kind] then
		look[PLAIN[item.kind]] = item.id
		return true
	end
	local ok, layer = pcall(function()
		return (Enum.AccessoryType :: any)[(item.kind:gsub("Accessory$", ""))]
	end)
	if not ok or not item.kind:find("Accessory$") then
		return false
	end
	local list = look:GetAccessories(false)
	table.insert(list, { AssetId = item.id, AccessoryType = layer, IsLayered = true, Order = #list + 1 })
	look:SetAccessories(list, false)
	return true
end

local worn, usual = {}, {} -- что выдали игроку и как он выглядел до этого
local function dress(player, items)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if player:GetAttribute("IsMonster") or not humanoid or humanoid.Health <= 0 then
		return true -- наденется, когда станет человеком или появится снова
	end
	local look = humanoid:GetAppliedDescription()
	usual[player] = usual[player] or look:Clone()
	for _, item in items do
		if not add(look, item) then
			return false, "такое не надеть"
		end
	end
	local ok = pcall(humanoid.ApplyDescriptionAsync, humanoid, look)
	return ok, if ok then nil else "Roblox не отдал вещь"
end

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
		tools[item.id] = tool
	end
	for _, place in { player:FindFirstChildOfClass("Backpack"), player:FindFirstChild("StarterGear") } do -- из StarterGear предмет вернётся после гибели
		tools[item.id]:Clone().Parent = place
	end
	return true
end
local function give(player, item)
	if item.kind == "Gear" then
		return gear(player, item)
	end
	local ok, why = dress(player, { item })
	if ok then
		worn[player] = worn[player] or {}
		table.insert(worn[player], item)
	end
	return ok, why
end
local function takeBack(player) -- забрать всё выданное
	for _, place in { player:FindFirstChildOfClass("Backpack"), player:FindFirstChild("StarterGear"), player.Character } do
		for _, item in place:GetChildren() do
			if item:IsA("Tool") and item:GetAttribute("Given") then
				item:Destroy()
			end
		end
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if worn[player] and usual[player] and humanoid and not player:GetAttribute("IsMonster") then
		pcall(humanoid.ApplyDescriptionAsync, humanoid, usual[player])
	end
	worn[player], usual[player] = nil, nil
end
api.eachPlayer(function(player)
	local function again(character)
		if not worn[player] then
			return
		end
		character:WaitForChild("Humanoid", 10)
		if not character:IsDescendantOf(workspace) then
			character.AncestryChanged:Wait()
		end
		task.wait(1)
		if player.Character == character and worn[player] and not player:GetAttribute("IsMonster") and not character:FindFirstChild("DogServer") then
			dress(player, worn[player])
		end
	end
	api.connect(player.CharacterAdded, again)
	api.connect(player:GetAttributeChangedSignal("IsMonster"), function()
		if not player:GetAttribute("IsMonster") and player.Character then
			again(player.Character)
		end
	end)
end)
api.connect(Players.PlayerRemoving, function(player)
	worn[player], usual[player] = nil, nil
end)

local form = remote("CatalogForm")
api.eachPlayer(function(owner)
	if owner.UserId ~= game.CreatorId then
		return
	end
	local gui, card = window("Catalog", "КАТАЛОГ", UDim2.fromOffset(430, 334))
	local names = strip(card, "Names", 34)
	field(card, "Find", "CatalogForm", "Название, ID или ссылка", UDim2.fromOffset(8, 67), UDim2.new(1, -188, 0, 28))
	local find = button(card, "CatalogFind", { Text = "НАЙТИ", Position = UDim2.new(1, -174, 0, 67), Size = UDim2.fromOffset(78, 28) })
	find:SetAttribute("Live", nil)
	find:SetAttribute("Submit", "Find")
	button(card, "CatalogTake", { Text = "ЗАБРАТЬ ВСЁ", TextSize = 10, Position = UDim2.new(1, -90, 0, 67), Size = UDim2.fromOffset(82, 28) })
	local groups = strip(card, "Groups", 100)
	for index, group in GROUPS do
		chip(groups, `Group_{group[1]}`, group[2], index)
	end
	local shelf = make("ScrollingFrame", card, {
		Name = "Shelf", Position = UDim2.fromOffset(8, 134), Size = UDim2.new(1, -16, 1, -142), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	make("UIGridLayout", shelf, { CellSize = UDim2.fromOffset(76, 92), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder })

	local target, group, word = owner.UserId, "gear", ""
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
		local key = `{if item.kind == "Bundle" then "b" else "a"}{item.id}`
		if stock[key] then
			return
		end
		stock[key] = item
		count += 1
		local tile = button(shelf, `Give_{key}`, { Text = "", LayoutOrder = count })
		make("ImageLabel", tile, {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 2), Size = UDim2.fromOffset(60, 60),
			Image = `rbxthumb://type={if item.kind == "Bundle" then "BundleThumbnail" else "Asset"}&id={item.id}&w=150&h=150`,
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
	local function parts(list)
		local result = {}
		for _, part in list or {} do
			if part.Type == "Asset" then
				table.insert(result, { id = part.Id, kind = part.AssetType or "", name = part.Name })
			end
		end
		return result
	end
	local function fill()
		for _, found in pages:GetCurrentPage() do
			if found.ItemType == "Bundle" then
				put({ id = found.Id, kind = "Bundle", name = found.Name, parts = parts(found.BundledItems) })
			else
				put({ id = found.Id, kind = found.AssetType, name = found.Name })
			end
		end
		if not pages.IsFinished then
			button(shelf, "CatalogMore", { Text = "ЕЩЁ", LayoutOrder = 1e6 })
		end
	end
	local function byId(id, bundle)
		if bundle then
			local info = game:GetService("AssetService"):GetBundleDetailsAsync(id)
			local list = {}
			for _, part in info.Items do
				if part.Type == "Asset" then
					local kind = Marketplace:GetProductInfoAsync(part.Id).AssetTypeId
					table.insert(list, { id = part.Id, kind = kindOf(kind), name = part.Name })
				end
			end
			put({ id = id, kind = "Bundle", name = info.Name, parts = list })
		else
			local info = Marketplace:GetProductInfoAsync(id)
			put({ id = id, kind = kindOf(info.AssetTypeId), name = info.Name })
		end
	end
	local search
	function search()
		asked += 1
		local mine = asked
		clear()
		mark(groups, `Group_{group}`)
		say("Ищу…")
		local bundle = word:match("bundles/(%d+)")
		local id = bundle or word:match("catalog/(%d+)") or word:match("^%d%d%d%d+$")
		local ok, result = pcall(function()
			if id then
				byId(tonumber(id), bundle ~= nil)
				return nil
			end
			local query = CatalogSearchParams.new()
			query.SearchKeyword = word
			for _, info in GROUPS do
				if info[1] == group and info[3] then
					local types = {}
					for _, name in info[3] do
						table.insert(types, (Enum.AvatarAssetType :: any)[name])
					end
					query.AssetTypes = types
				end
			end
			if group == "bundle" then
				query.BundleTypes = { Enum.BundleType.BodyParts, Enum.BundleType.DynamicHead, Enum.BundleType.Shoes, Enum.BundleType.Animations }
			end
			return AvatarEditor:SearchCatalogAsync(query)
		end)
		if mine ~= asked then
			return -- уже ищут другое
		end
		if not ok then
			warn("[Каталог]", result)
			say(if id then "Нет такого предмета" else "Каталог занят, повторите через минуту")
			return
		end
		if result then
			pages = result
			fill()
		end
		if count == 0 and word ~= "" and group ~= "all" then -- в этом разделе нет: ищем везде
			group = "all"
			search()
			return
		end
		say(if count == 0 then "Ничего не найдено" else `Найдено: {count}. Нажмите, чтобы выдать`)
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
		local to, key, chosen = value:match("^To_(%-?%d+)$"), value:match("^Give_(%w+)$"), value:match("^Group_(%a+)$")
		if to then
			target = tonumber(to)
			mark(names, `To_{target}`)
		elseif chosen then
			group = chosen
			if word:match("%d%d%d%d") then
				word = ""
			end
			search()
		elseif key and stock[key] then
			local item = stock[key]
			say(`Выдаю: {item.name}`)
			each(function(other)
				local ok, why = give(other, item)
				say(if not ok then `Не вышло: {why}` elseif item.kind ~= "Gear" and other:GetAttribute("IsMonster") then `{other.DisplayName} сейчас монстр: наденется потом` else `Выдано {other.DisplayName}: {item.name}`)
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
return "Каталог готов"
