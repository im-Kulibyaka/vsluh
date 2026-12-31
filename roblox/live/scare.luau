-- Меню владельца «Скримеры»: лицо монстра с криком на весь экран выбранного игрока или всех, кроме владельца.
-- Показывает src/client/Scare; здесь лица и кнопки.
local api = ...
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local FACES = { -- имя, название, звук
	{ "wendigo", "Вендиго", 9113985604 }, { "locust", "Locust", 132283738952435 }, { "head", "Голова", 9116454961 },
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


-- Лица: центр в начале координат, смотрят в сторону -Z, атрибут Face - размер
local faces = Instance.new("Folder")
faces.Name = "ScareFaces"
api.add(faces, game:GetService("ReplicatedStorage"))
local function put(name, model, center, size)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
		elseif item:IsA("LuaSourceContainer") or item:IsA("Humanoid") and name ~= "wendigo" then
			item:Destroy()
		end
	end
	model.PrimaryPart = nil
	model.WorldPivot = center
	model:PivotTo(CFrame.identity)
	model.Name = name
	model:SetAttribute("Face", size)
	model.Parent = faces
end
local function eyes(model, center, apart, size) -- горящие глаза
	for _, side in { -1, 1 } do
		local eye = Instance.new("Part")
		eye.Shape, eye.Size, eye.Material, eye.Color = Enum.PartType.Ball, Vector3.one * size, Enum.Material.Neon, Color3.fromRGB(255, 236, 190)
		eye.CFrame = center * CFrame.new(side * apart, 0, 0)
		eye.Parent = model
	end
end
api.spawn(function()
	local ok, problem = pcall(function()
		local look = Players:GetHumanoidDescriptionFromOutfitId(5082350605412153)
		look.HairAccessory = "97483287253992"
		for _, name in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
			look[name] = Color3.fromRGB(45, 42, 42)
		end
		local model = Players:CreateHumanoidModelFromDescriptionAsync(look, Enum.HumanoidRigType.R15)
		local head = model.Head
		eyes(model, head.CFrame * CFrame.new(0, head.Size.Y * 0.1, -head.Size.Z * 0.47), head.Size.X * 0.2, head.Size.X * 0.13)
		put("wendigo", model, head.CFrame, head.Size.Y * 1.7)
	end)
	if not ok then
		warn("[Скримеры] вендиго:", problem)
	end
end)
api.spawn(function()
	local bodies = ServerStorage:WaitForChild("MonsterBodies", 60)
	local body = bodies and bodies:WaitForChild("locust", 60)
	if body then
		local copy = body:Clone()
		copy:PivotTo(body:GetAttribute("Foot") or CFrame.identity) -- стоит прямо, лицом к -Z
		local head = copy:FindFirstChild("Head", true)
		put("locust", copy, CFrame.new(head.WorldPosition) * CFrame.new(0, 0.7, 0), 3)
	end
end)
api.spawn(function()
	local parts = ServerStorage:WaitForChild("HeadParts", 60)
	if parts then
		local copy = Instance.new("Model")
		for _, part in parts:GetChildren() do
			local item = part:Clone()
			item.CFrame = CFrame.identity
			local at = item:GetAttribute("At")
			if at then
				item.CFrame = at
			end
			if item.Name == "Jaw" then -- пасть открыта
				local hinge = CFrame.new(Vector3.new(0, -0.18, 0.3) * 4.6) -- 4.6: радиус головы в head.luau
				item.CFrame = hinge * CFrame.Angles(math.rad(-32), 0, 0) * hinge:Inverse() * item.CFrame
			end
			local teeth = item:FindFirstChild("Teeth")
			local weld = teeth and teeth:FindFirstChildOfClass("Weld")
			if weld then
				teeth.CFrame = item.CFrame * weld.C0
				weld:Destroy()
			end
			item.Parent = copy
		end
		eyes(copy, CFrame.new(0, 1.3, -4.3), 1.5, 0.75)
		put("head", copy, CFrame.new(0, -0.7, 0), 5.3)
	end
end)

local signal = remote("Scare")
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
					signal:FireClient(target, look[1], `rbxassetid://{look[3]}`)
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
