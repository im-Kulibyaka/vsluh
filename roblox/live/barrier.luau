-- «Барьер» у каждого игрока: касание ставит перед собой полупрозрачную светящуюся стену. Сколько их, не ограничено;
-- все стены игрока исчезают, когда он выходит. Цвет игрок выбирает сам (кружки видны, пока предмет в руках), он запоминается.
-- Меч разбивает за HITS ударов. Монстры пробивают барьер все: с разбега и любой атакой (BREAK внизу); «Гончая» ещё и сама (beast.luau).
local api = ...
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local NAME, PAUSE = "Барьер", 0.6
local WIDE, TALL, AWAY = 17, 12, 10
local HITS = 3
local COLORS = { "#46E1FF", "#3A66FF", "#A24DFF", "#FF5FC4", "#FF3B30", "#FF8A1F", "#FFE03A", "#3DFF6E", "#FFFFFF" }
local GLOW = Color3.fromHex(COLORS[1])
local function glassOf(glow) -- стекло того же оттенка, но темнее
	return glow:Lerp(Color3.fromRGB(40, 60, 90), 0.4)
end
local HUM, CRASH = "rbxassetid://9117406326", "rbxassetid://9114592245"

local home = Instance.new("Folder")
home.Name = "Barriers"
api.add(home, workspace)
local placed, last = {}, {} -- игрок -> его барьеры по порядку

local function piece(model, name, size, color, material, transparency)
	local part = Instance.new("Part")
	part.Name, part.Size, part.Color, part.Material, part.Transparency = name, size, color, material, transparency
	part.Anchored, part.CastShadow, part.CanTouch = true, false, false
	part.CanCollide, part.CanQuery = name == "Panel", name == "Panel"
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part:SetAttribute("Barrier", true)
	part.Parent = model
	return part
end
local function sound(part, id, volume, speed)
	local item = Instance.new("Sound")
	item.SoundId, item.Volume, item.PlaybackSpeed, item.RollOffMaxDistance = id, volume, speed, 180
	item.Parent = part
	item:Play()
	Debris:AddItem(item, 5)
end
local function build(at, glow)
	glow = glow or GLOW
	local model = Instance.new("Model")
	model.Name = "Barrier"
	model:SetAttribute("Barrier", true)
	model:SetAttribute("Glow", glow)
	local neon = Enum.Material.Neon
	local parts = { [piece(model, "Panel", Vector3.new(WIDE, TALL, 0.5), glassOf(glow), Enum.Material.Glass, 0.62)] = CFrame.identity }
	for _, side in { -1, 1 } do
		parts[piece(model, "Edge", Vector3.new(0.35, TALL + 0.5, 0.75), glow, neon, 0.1)] = CFrame.new(side * WIDE / 2, 0.25, 0)
		parts[piece(model, "Edge", Vector3.new(WIDE, 0.25, 0.7), glow, neon, 0.15)] = CFrame.new(0, side * TALL / 2, 0)
		-- Узор: наклонные линии от углов к середине
		parts[piece(model, "Line", Vector3.new(0.12, TALL * 0.62, 0.6), glow, neon, 0.45)] = CFrame.new(side * WIDE * 0.29, 0, 0) * CFrame.Angles(0, 0, side * 0.6)
		parts[piece(model, "Line", Vector3.new(WIDE * 0.3, 0.12, 0.6), glow, neon, 0.45)] = CFrame.new(0, side * TALL * 0.255, 0)
	end
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness = glow, 16, 0.9
	for part, place in parts do
		part.CFrame = at * CFrame.new(0, -TALL, 0) * place
		TweenService:Create(part, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = at * place }):Play()
		if part.Name == "Panel" then
			model.PrimaryPart = part
			lamp.Parent = part
		end
	end
	model.Parent = home
	sound(model.PrimaryPart, HUM, 0.5, 1.5)
	return model
end
-- Разлетается осколками по ходу удара
local function smash(model, way, speed)
	if not model or model.Parent ~= home then
		return false
	end
	local middle = model.PrimaryPart and model.PrimaryPart.CFrame or model:GetPivot()
	local glow = model:GetAttribute("Glow") or GLOW
	model:Destroy()
	local push = math.clamp(speed * 0.6, 60, 260)
	for index = 1, 14 do
		local shard = Instance.new("WedgePart")
		shard.Name, shard.Material, shard.Color, shard.Transparency = "BarrierShard", if index % 3 == 0 then Enum.Material.Neon else Enum.Material.Glass, if index % 3 == 0 then glow else glassOf(glow), 0.35
		shard.Size = Vector3.new(0.3, math.random(10, 32) / 10, math.random(10, 32) / 10)
		shard.CanCollide, shard.CanQuery, shard.CanTouch, shard.CastShadow = false, false, false, false
		shard.CFrame = middle * CFrame.new((math.random() - 0.5) * WIDE, (math.random() - 0.5) * TALL, 0) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		shard.Parent = workspace
		shard.AssemblyLinearVelocity = way * push * (0.5 + math.random() * 0.7) + Vector3.new(math.random(-25, 25), math.random(10, 55), math.random(-25, 25))
		shard.AssemblyAngularVelocity = Vector3.new(math.random(-14, 14), math.random(-14, 14), math.random(-14, 14))
		TweenService:Create(shard, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
		Debris:AddItem(shard, 1.7)
	end
	local spot = Instance.new("Part")
	spot.Name, spot.Anchored, spot.Transparency, spot.CanCollide, spot.CanQuery, spot.CFrame = "BarrierSound", true, 1, false, false, middle
	spot.Parent = workspace
	sound(spot, CRASH, 1.2, 1)
	Debris:AddItem(spot, 4)
	return true
end
-- Мечом: достаёт до ближайшей точки стены перед бьющим. Каждый удар оставляет трещины, последний разбивает
local function cut(root, reach)
	local count = 0
	for _, model in home:GetChildren() do
		local panel = model.PrimaryPart
		if panel then
			local spot, half = panel.CFrame:PointToObjectSpace(root.Position), panel.Size / 2
			local near = panel.CFrame * Vector3.new(math.clamp(spot.X, -half.X, half.X), math.clamp(spot.Y, -half.Y, half.Y), 0)
			local gap = near - root.Position
			if gap.Magnitude <= reach and (gap.Magnitude < 1.5 or gap.Unit:Dot(root.CFrame.LookVector) > 0.35) then
				count += 1
				local hits = (model:GetAttribute("Hits") or 0) + 1
				model:SetAttribute("Hits", hits)
				if hits >= HITS then
					smash(model, root.CFrame.LookVector, 110)
				else
					local at = panel.CFrame:PointToObjectSpace(near)
					for index = 1, 7 do
						local long, turn = math.random(14, 34) / 10, index / 7 * math.pi * 2 + math.random() * 0.6
						local crack = piece(model, "Crack", Vector3.new(0.09, long, 0.64), Color3.new(1, 1, 1), Enum.Material.Neon, 0.25)
						crack.CFrame = panel.CFrame * CFrame.new(at.X, at.Y, 0) * CFrame.Angles(0, 0, turn) * CFrame.new(0, long / 2, 0)
					end
					panel.Transparency += 0.1
					sound(panel, CRASH, 0.6, 1.6)
				end
			end
		end
	end
	return count
end
-- Монстры. ram - с какой скорости пробивает собой, wide - насколько тело большое, reach - докуда достаёт атака от середины тела
local BREAK = {
	wendigo = { ram = 30, wide = 6, reach = 17 }, locust = { ram = 30, wide = 5, reach = 17 }, organator = { ram = 28, wide = 6, reach = 20 },
	head = { ram = 24, wide = 6, reach = 24, around = true }, stinger = { ram = 45, wide = 4, reach = 12 }, beast = { ram = 60, wide = 8, reach = 18, around = true },
	spider = { ram = 22, wide = 7, reach = 21, around = true }, harken = { ram = 32, wide = 8, reach = 28 }, -- around - бьёт в любую сторону
}
local ATTACKS = {
	MonsterAttack = 0.3, MonsterHeavy = 0.5, MonsterGrab = 0.35, MonsterPierce = 0.4, MonsterHead = 0.3, MonsterDash = 0.15, HeadBite = 0.3, HeadFar = 0.3, StingerStab = 0.1, BeastStrike = 0.25, BeastTail = 0.3,
	HarkenSwipe = 0.55, HarkenPound = 0.92, HarkenDash = 0.15, HarkenGrab = 0.35, HarkenStomp = 0.6, SpiderGrab = 0.5, SpiderStab = 0.5, SpiderImpale = 0.5, SpiderBite = 0.44, -- через сколько секунд после кнопки приходится удар
}
local function monster(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local info = BREAK[player:GetAttribute("MonsterKind")] or BREAK.wendigo
	if info == BREAK.harken and shared.HarkenScale then -- у него ползунок размера
		info = { ram = info.ram, wide = info.wide * shared.HarkenScale, reach = info.reach * shared.HarkenScale }
	end
	return player:GetAttribute("IsMonster") and root, info
end
local function toward(panel, from) -- от точки до ближайшего места стены
	local spot, half = panel.CFrame:PointToObjectSpace(from), panel.Size / 2
	return panel.CFrame * Vector3.new(math.clamp(spot.X, -half.X, half.X), math.clamp(spot.Y, -half.Y, half.Y), 0) - from
end
local function strike(player)
	local root, info = monster(player)
	local count = 0
	for _, model in if root then home:GetChildren() else {} do
		local gap = model.PrimaryPart and toward(model.PrimaryPart, root.Position)
		if gap and gap.Magnitude <= info.reach and (info.around or gap.Magnitude < info.wide or gap.Unit:Dot(root.CFrame.LookVector) > 0.3) then
			smash(model, if gap.Magnitude > 0.5 then gap.Unit else root.CFrame.LookVector, 130)
			count += 1
		end
	end
	return count
end
api.onInput(function(player, kind, value)
	local wait = kind == "button" and player:GetAttribute("IsMonster") and ATTACKS[value]
	if wait and #home:GetChildren() > 0 then
		task.delay(wait, strike, player)
	end
end)
api.connect(game:GetService("RunService").Heartbeat, function()
	local list = home:GetChildren()
	for _, player in if #list > 0 then Players:GetPlayers() else {} do
		local root, info = monster(player)
		local run = if root then root.AssemblyLinearVelocity else Vector3.zero
		for _, model in if run.Magnitude >= info.ram then list else {} do
			local gap = model.PrimaryPart and toward(model.PrimaryPart, root.Position)
			-- Разбивается чуть раньше касания: иначе тело успеет остановиться о стену, пока весть о ней дойдёт до игрока
			if gap and gap.Magnitude < info.wide + run.Magnitude * 0.15 and (gap.Magnitude < 1 or gap.Unit:Dot(run.Unit) > 0.5) and smash(model, run.Unit, run.Magnitude) then
				api.camera(player, { Shake = 0.9 })
			end
		end
	end
end)
shared.Barriers = { smash = smash, home = home, build = build, cut = cut, strike = strike }

local floor = RaycastParams.new()
floor.FilterType, floor.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain, workspace.Baseplate }
local glows = {} -- игрок -> номер цвета
local function glowOf(player)
	return Color3.fromHex(COLORS[glows[player] or 1])
end
local function place(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or humanoid.PlatformStand or player:GetAttribute("IsMonster") or os.clock() - (last[player] or 0) < PAUSE then
		return
	end
	last[player] = os.clock()
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.05 then look.Unit else -Vector3.zAxis
	local spot = root.Position + look * AWAY
	local hit = workspace:Raycast(spot + Vector3.new(0, 14, 0), Vector3.new(0, -60, 0), floor)
	local low = if hit then hit.Position.Y else root.Position.Y - 3
	local list = placed[player] or {}
	placed[player] = list
	for index = #list, 1, -1 do
		if list[index].Parent ~= home then
			table.remove(list, index)
		end
	end
	table.insert(list, build(CFrame.lookAlong(Vector3.new(spot.X, low + TALL / 2 - 1, spot.Z), look), glowOf(player)))
end

local menus = {}
-- Меню цвета, предмет в руках, превью (Ghost читает Glow) и уже стоящие стены игрока
local function show(player)
	local glow = glowOf(player)
	local character, backpack = player.Character, player:FindFirstChildOfClass("Backpack")
	local held = character and character:FindFirstChild(NAME)
	local tool = held or backpack and backpack:FindFirstChild(NAME)
	if tool then
		tool:SetAttribute("Glow", glow)
		for _, part in tool:GetChildren() do
			if part:IsA("BasePart") and part.Material == Enum.Material.Neon then
				part.Color = glow
			end
		end
	end
	for _, model in placed[player] or {} do
		model:SetAttribute("Glow", glow)
		for _, part in model:GetChildren() do
			if part.Name == "Panel" then
				part.Color, part.PointLight.Color = glassOf(glow), glow
			elseif part.Name ~= "Crack" then
				part.Color = glow
			end
		end
	end
	local gui = menus[player]
	if gui and gui.Parent then
		gui.Enabled = held ~= nil and not player:GetAttribute("IsMonster")
		for index in COLORS do
			gui.Card["BarrierColor" .. index].UIStroke.Transparency = if index == (glows[player] or 1) then 0 else 1
		end
	end
end
local function menu(player)
	local function make(class, parent, properties)
		local item = Instance.new(class)
		for name, value in properties do
			item[name] = value
		end
		item.Parent = parent
		return item
	end
	local gui = make("ScreenGui", nil, { Name = "BarrierMenu", ResetOnSpawn = false, Enabled = false })
	local card = make("Frame", gui, {
		Name = "Card", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -76), Size = UDim2.fromOffset(12 + #COLORS * 34, 42),
		BackgroundColor3 = Color3.fromHex("#5E6168"), BackgroundTransparency = 0.45,
	})
	make("UICorner", card, { CornerRadius = UDim.new(0, 21) })
	make("UIStroke", card, { Color = Color3.fromHex("#D6D8DE"), Transparency = 0.65 })
	for index, color in COLORS do
		local swatch = make("TextButton", nil, {
			Name = "BarrierColor" .. index, Text = "", Position = UDim2.fromOffset(9 + (index - 1) * 34, 7), Size = UDim2.fromOffset(28, 28),
			BackgroundColor3 = Color3.fromHex(color), BackgroundTransparency = 0.1,
		})
		make("UICorner", swatch, { CornerRadius = UDim.new(1, 0) })
		make("UIStroke", swatch, { Color = Color3.new(1, 1, 1), Thickness = 3, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		swatch:SetAttribute("Live", true)
		swatch.Parent = card
	end
	menus[player] = api.add(gui, player:WaitForChild("PlayerGui")) or gui
	show(player)
end
local function give(player)
	local backpack = player:WaitForChild("Backpack", 10)
	local character = player.Character
	if not backpack or backpack:FindFirstChild(NAME) or character and character:FindFirstChild(NAME) then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name, tool.ToolTip, tool.CanBeDropped = NAME, "Коснитесь, чтобы поставить стену", false
	tool:SetAttribute("Ghost", Vector3.new(WIDE, TALL, AWAY)) -- где встанет, показывает src/client/Ghost
	local handle: any
	for _, info in {
		{ Vector3.new(0.5, 0.5, 1.3), CFrame.identity, Color3.fromRGB(46, 50, 58), Enum.Material.Metal },
		{ Vector3.new(0.9, 0.9, 0.25), CFrame.new(0, 0, -0.75), Color3.fromRGB(70, 76, 88), Enum.Material.Metal },
		{ Vector3.new(0.6, 0.6, 0.12), CFrame.new(0, 0, -0.92), GLOW, Enum.Material.Neon },
		{ Vector3.new(0.12, 0.12, 1), CFrame.new(0, 0.28, 0), GLOW, Enum.Material.Neon },
	} do
		local part = Instance.new("Part")
		part.Name, part.Size, part.Color, part.Material = if handle then "Detail" else "Handle", info[1], info[3], info[4]
		part.CanCollide, part.CanTouch, part.CanQuery, part.Massless, part.CFrame = false, false, false, true, info[2]
		if handle then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = handle, part, part
		end
		handle = handle or part
		part.Parent = tool
	end
	tool.Activated:Connect(function()
		place(player)
	end)
	tool.Equipped:Connect(function()
		show(player)
	end)
	tool.Unequipped:Connect(function()
		task.defer(show, player)
	end)
	api.add(tool, backpack)
	show(player)
end
local store = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local unsaved = {}
local function save(player)
	if unsaved[player] then
		unsaved[player] = nil
		if not pcall(store.SetAsync, store, "barrier" .. player.UserId, glows[player]) then
			unsaved[player] = true
		end
	end
end
api.spawn(function()
	while true do
		task.wait(7)
		for player in table.clone(unsaved) do
			save(player)
		end
	end
end)
api.onInput(function(player, kind, value)
	local index = kind == "button" and tonumber(value:match("^BarrierColor(%d+)$"))
	if index and COLORS[index] then
		glows[player], unsaved[player] = index, true
		show(player)
	end
end)
api.eachPlayer(function(player)
	task.spawn(menu, player)
	task.spawn(function()
		local ok, index = pcall(store.GetAsync, store, "barrier" .. player.UserId)
		if ok and COLORS[index] and not glows[player] and player.Parent then
			glows[player] = index
			show(player)
		end
	end)
	api.connect(player.CharacterAdded, function()
		task.wait(0.5)
		give(player)
	end)
	if player.Character then
		give(player)
	end
end)
api.connect(Players.PlayerRemoving, function(player)
	for _, model in placed[player] or {} do
		model:Destroy()
	end
	save(player)
	placed[player], last[player], glows[player], menus[player], unsaved[player] = nil, nil, nil, nil, nil
end)
api.onStop(function()
	shared.Barriers = nil
end)
return "Барьеры розданы"
