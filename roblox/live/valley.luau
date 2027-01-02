-- «Мглистый лог»: постройки и режим. Днём тихо; с темнотой просыпается Мглец (ум - live/mglets.luau). Чтобы вызвать рассвет раньше,
-- нужно запустить четыре маяка: к каждому принести аккумулятор (лежат у троп) и подержать кнопку. Иногда ложится Мгла: видно хуже, а он злее.
-- Земля и места - Land.PLACES, лес - src/client/Woods, выбор карты - maps.luau.
local api = ...
local Players, Lighting = game:GetService("Players"), game:GetService("Lighting")
local Collection, TweenService, Debris = game:GetService("CollectionService"), game:GetService("TweenService"), game:GetService("Debris")
local Land = require(game:GetService("ReplicatedStorage"):WaitForChild("Land"))
local DAY, NIGHT = 75, 540 -- секунд: сборы и ночь
local random = Random.new()
local M = Enum.Material
local WOOD, DARKWOOD, CONCRETE, RUST, IRON = Color3.fromRGB(96, 76, 56), Color3.fromRGB(58, 46, 36), Color3.fromRGB(118, 118, 112), Color3.fromRGB(104, 62, 44), Color3.fromRGB(62, 66, 70)

local world -- папка построек
local function block(size, frame, color, material, properties)
	local item = Instance.new("Part")
	item.Anchored, item.Size, item.CFrame, item.Color, item.Material = true, size, frame, color, material
	item.TopSurface, item.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for name, value in properties or {} do
		item[name] = value
	end
	item.Parent = world
	return item
end
local function beam(a, b, wide, color, material) -- брус от точки до точки
	return block(Vector3.new(wide, wide, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, material)
end
-- Стена вдоль X с проёмами { середина, ширина, низ, верх }
local function wall(frame, long, tall, holes, color, material)
	table.sort(holes, function(a, b)
		return a[1] < b[1]
	end)
	local from = -long / 2
	local function put(x0, x1, y0, y1)
		if x1 - x0 > 0.05 and y1 - y0 > 0.05 then
			block(Vector3.new(x1 - x0, y1 - y0, 0.8), frame * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, 0), color, material)
		end
	end
	for _, hole in holes do
		local x0, x1 = hole[1] - hole[2] / 2, hole[1] + hole[2] / 2
		put(from, x0, 0, tall)
		put(x0, x1, 0, hole[3])
		put(x0, x1, hole[4], tall)
		from = x1
	end
	put(from, long / 2, 0, tall)
end
local homes = {}
-- Дом: at - середина пола; окна во всех стенах, дверь спереди (-Z). Его окна и двери знает монстр
local function house(at, wide, deep, color, material, roof)
	local tall = 11
	local item = { at = at * CFrame.new(0, tall / 2, 0), size = Vector3.new(wide, tall, deep), windows = {}, doors = {} }
	block(Vector3.new(wide + 1, 6, deep + 1), at * CFrame.new(0, -2.9, 0), CONCRETE, M.Concrete)
	local sides = { { CFrame.new(0, 0, -deep / 2), wide, true }, { CFrame.new(0, 0, deep / 2) * CFrame.Angles(0, math.pi, 0), wide }, { CFrame.new(-wide / 2, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), deep }, { CFrame.new(wide / 2, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), deep } }
	for _, side in sides do
		local frame, holes = at * side[1], {}
		for _, x in if side[2] > 20 then { -side[2] * 0.3, side[2] * 0.3 } else { 0 } do
			if not (side[3] and side[2] <= 20) then
				table.insert(holes, { x, 4.4, 3.6, 7.6 })
				table.insert(item.windows, frame * CFrame.new(x, 5.6, 0))
				block(Vector3.new(4.4, 4, 0.15), frame * CFrame.new(x, 5.6, 0), Color3.fromRGB(150, 170, 172), M.Glass, { Transparency = 0.72, CanQuery = false })
				block(Vector3.new(0.25, 4, 0.3), frame * CFrame.new(x, 5.6, 0), DARKWOOD, M.Wood, { CanQuery = false })
				block(Vector3.new(4.4, 0.25, 0.3), frame * CFrame.new(x, 5.6, 0), DARKWOOD, M.Wood, { CanQuery = false })
				block(Vector3.new(5.2, 0.35, 1.4), frame * CFrame.new(x, 3.5, -0.3), DARKWOOD, M.Wood)
			end
		end
		if side[3] then
			table.insert(holes, { 0, 5, 0, 8.4 })
			table.insert(item.doors, frame)
			block(Vector3.new(0.3, 8.2, 4.8), frame * CFrame.new(-2.6, 4.1, -2.4) * CFrame.Angles(0, 0.35, 0), DARKWOOD, M.WoodPlanks, { CanCollide = false, CanQuery = false }) -- распахнутая дверь
		end
		wall(frame, side[2], tall, holes, color, material)
	end
	for _, sign in { -1, 1 } do -- двускатная крыша со свесом
		local half = deep / 2 + 2
		block(Vector3.new(wide + 3, 0.7, math.sqrt(half * half + 30)), at * CFrame.new(0, tall + 2.6, sign * half / 2) * CFrame.Angles(sign * math.atan(5.5 / half), 0, 0), roof, M.CorrodedMetal)
	end
	for _, x in { -wide / 2, wide / 2 } do
		block(Vector3.new(0.7, 2.6, deep * 0.55), at * CFrame.new(x, tall + 1.3, 0), color, material)
		block(Vector3.new(0.7, 2.6, deep * 0.22), at * CFrame.new(x, tall + 3.4, 0), color, material)
	end
	table.insert(homes, item)
	return item
end
local function lampAt(frame, range, color)
	local item = block(Vector3.new(1, 0.5, 1), frame, color or Color3.fromRGB(255, 206, 140), M.Neon, { CanCollide = false })
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Shadows, light.Parent = range, 1.1, item.Color, true, item
	return item
end
local function table_(frame)
	block(Vector3.new(5, 0.4, 2.6), frame * CFrame.new(0, 2.7, 0), WOOD, M.WoodPlanks)
	for _, x in { -2.1, 2.1 } do
		block(Vector3.new(0.4, 2.5, 2.2), frame * CFrame.new(x, 1.25, 0), DARKWOOD, M.Wood)
	end
end
local function ground(x, z)
	return Vector3.new(x, Land.height(x, z) + 2, z) -- видимая земля на 2 выше счёта
end
local function spot(name, x, z, turn) -- место на площадке, в её осях
	local item = Land.PLACES[name]
	return CFrame.new(item[1], item[4] + 2, item[2]) * CFrame.Angles(0, math.rad(turn or 0), 0) * CFrame.new(x, 0, z)
end

-- Маяк: мачта-тренога со щитком; рядом с ним кнопка
local beacons = {}
local function beacon(name, title, frame)
	local top = frame * CFrame.new(0, 34, 0)
	for index = 0, 2 do
		local turn = CFrame.Angles(0, index * math.rad(120), 0)
		beam((frame * turn * CFrame.new(0, -1, -5)).Position, (top * turn * CFrame.new(0, 0, -0.5)).Position, 0.7, RUST, M.CorrodedMetal)
		for high = 7, 28, 7 do
			local wide = 5 * (1 - high / 38)
			beam((frame * turn * CFrame.new(0, high, -wide)).Position, (frame * turn * CFrame.Angles(0, math.rad(120), 0) * CFrame.new(0, high, -wide)).Position, 0.35, RUST, M.CorrodedMetal)
		end
	end
	local head = block(Vector3.new(3, 3, 3), top * CFrame.new(0, 1.6, 0), Color3.fromRGB(60, 40, 34), M.Glass, { Shape = Enum.PartType.Ball })
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Enabled, light.Parent = 60, 3, Color3.fromRGB(255, 168, 84), false, head
	local ray = block(Vector3.new(260, 2.4, 2.4), top * CFrame.new(0, 132, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(255, 190, 120), M.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
	local case = block(Vector3.new(3, 4, 1.6), frame * CFrame.new(0, 2, -6.5), IRON, M.DiamondPlate)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText, prompt.ActionText, prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Parent = title, "Запустить маяк", 5, 10, false, case
	local item = { name = name, title = title, head = head, light = light, ray = ray, prompt = prompt, lit = false, at = frame.Position }
	table.insert(beacons, item)
	return item
end

local function build()
	-- Лагерь лесников: два дома, навес с костром
	house(spot("camp", -24, 22, 0), 26, 18, WOOD, M.WoodPlanks, RUST)
	house(spot("camp", 30, 14, -70), 18, 16, WOOD, M.WoodPlanks, RUST)
	table_(spot("camp", -24, 27, 0))
	lampAt(spot("camp", -24, 22) * CFrame.new(0, 10.4, 0), 24)
	lampAt(spot("camp", 30, 14, -70) * CFrame.new(0, 10.4, 0), 20)
	local fire = block(Vector3.new(3, 0.6, 3), spot("camp", 2, -20) * CFrame.new(0, 0.2, 0), Color3.fromRGB(40, 34, 30), M.Slate)
	local flame, glow = Instance.new("Fire"), Instance.new("PointLight")
	flame.Size, flame.Heat, flame.Parent = 6, 8, fire
	glow.Range, glow.Brightness, glow.Color, glow.Parent = 34, 1.6, Color3.fromRGB(255, 160, 80), fire
	for index = 0, 2 do
		local log = spot("camp", 2, -20) * CFrame.Angles(0, index * math.rad(120), 0) * CFrame.new(0, 0.8, -8)
		block(Vector3.new(7, 1.7, 1.7), log, DARKWOOD, M.Wood, { Shape = Enum.PartType.Cylinder })
	end
	-- Метеостанция: контора, купол, приборы
	house(spot("station", -18, 18, 20), 28, 20, CONCRETE, M.Concrete, IRON)
	lampAt(spot("station", -18, 18, 20) * CFrame.new(0, 10.4, 0), 22, Color3.fromRGB(190, 220, 255))
	table_(spot("station", -18, 23, 20))
	local dome = spot("station", 32, 20)
	block(Vector3.new(9, 20, 20), dome * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, 0, math.pi / 2), CONCRETE, M.Concrete, { Shape = Enum.PartType.Cylinder })
	block(Vector3.one * 20, dome * CFrame.new(0, 9, 0), Color3.fromRGB(150, 154, 150), M.Metal, { Shape = Enum.PartType.Ball })
	for index = 0, 4 do
		local pole = spot("station", -46 + index * 9, -28)
		block(Vector3.new(0.4, 9, 0.4), pole * CFrame.new(0, 4.5, 0), IRON, M.Metal)
		block(Vector3.new(2, 2, 2), pole * CFrame.new(0, 9.5, 0), Color3.fromRGB(190, 190, 182), M.WoodPlanks)
	end
	beacon("station", "Метеостанция", spot("station", 4, -30))
	-- Канатная дорога: нижняя станция, опоры, застывшие вагончики
	house(spot("lower", 6, 16, 0), 24, 18, CONCRETE, M.Brick, RUST)
	lampAt(spot("lower", 6, 16) * CFrame.new(0, 10.4, 0), 20)
	beacon("lower", "Канатная дорога", spot("lower", 22, -20))
	local low, high = spot("lower", -24, -10).Position + Vector3.new(0, 16, 0), spot("station", -30, 56).Position + Vector3.new(0, 16, 0)
	local before
	for index = 0, 6 do
		local at = low:Lerp(high, index / 6)
		local foot = ground(at.X, at.Z)
		local top = Vector3.new(at.X, math.max(foot.Y + 38, if index % 6 == 0 then 0 else at.Y + 10), at.Z)
		for _, x in { -4, 4 } do
			beam(foot + Vector3.new(x, -3, 0), top + Vector3.new(x * 0.4, 0, 0), 1.1, RUST, M.CorrodedMetal)
		end
		block(Vector3.new(16, 1, 1.4), CFrame.new(top), RUST, M.CorrodedMetal)
		for _, x in { -7, 7 } do
			if before then
				beam(before + Vector3.new(x, 0, 0), top + Vector3.new(x, 0, 0), 0.3, Color3.fromRGB(30, 30, 32), M.Metal).CanQuery = false
			end
		end
		if before and index % 2 == 0 then -- вагончик
			local cab = CFrame.new(before:Lerp(top, 0.5) + Vector3.new(7, -7, 0)) * CFrame.Angles(0.05, 0.1, 0.08)
			block(Vector3.new(0.4, 6, 0.4), cab * CFrame.new(0, 4, 0), IRON, M.Metal)
			block(Vector3.new(6, 0.5, 8), cab * CFrame.new(0, -5, 0), RUST, M.CorrodedMetal)
			block(Vector3.new(6, 0.5, 8), cab * CFrame.new(0, 1, 0), RUST, M.CorrodedMetal)
			for _, x in { -2.8, 2.8 } do
				block(Vector3.new(0.4, 2.6, 8), cab * CFrame.new(x, -3.5, 0), Color3.fromRGB(122, 88, 44), M.CorrodedMetal)
			end
		end
		before = top
	end
	-- Карьер: контора, кран над водой
	house(spot("quarry", -8, 14, 30), 24, 18, CONCRETE, M.Brick, RUST)
	lampAt(spot("quarry", -8, 14, 30) * CFrame.new(0, 10.4, 0), 20)
	beacon("quarry", "Карьер", spot("quarry", 14, -16))
	local crane = spot("quarry", 34, -26, 45)
	beam(crane.Position - Vector3.yAxis * 4, crane.Position + Vector3.yAxis * 44, 3, RUST, M.CorrodedMetal)
	beam((crane * CFrame.new(0, 42, 18)).Position, (crane * CFrame.new(0, 46, -58)).Position, 2, RUST, M.CorrodedMetal)
	beam((crane * CFrame.new(0, 46, -54)).Position, (crane * CFrame.new(0, 14, -54)).Position, 0.3, IRON, M.Metal)
	-- Тоннель: бетонная труба в гряде, рельсы и дрезина
	local pipe = spot("tunnel", 0, 4, 20)
	for index = -6, 6 do
		local ring = pipe * CFrame.new(0, 0, index * 8)
		block(Vector3.new(2, 15, 8), ring * CFrame.new(-10, 7, 0), CONCRETE, M.Concrete)
		block(Vector3.new(2, 15, 8), ring * CFrame.new(10, 7, 0), CONCRETE, M.Concrete)
		block(Vector3.new(22, 2, 8), ring * CFrame.new(0, 15, 0), CONCRETE, M.Concrete)
		block(Vector3.new(12, 0.4, 1.2), ring * CFrame.new(0, 0.1, 0), DARKWOOD, M.Wood)
		if index % 4 == 0 then
			lampAt(ring * CFrame.new(0, 13.6, 0), 16, Color3.fromRGB(255, 120, 70))
		end
	end
	for _, x in { -3, 3 } do
		block(Vector3.new(0.5, 0.6, 104), pipe * CFrame.new(x, 0.5, 0), RUST, M.CorrodedMetal)
	end
	block(Vector3.new(7, 1, 10), pipe * CFrame.new(0, 1.9, 12), RUST, M.DiamondPlate)
	beacon("tunnel", "Тоннель", spot("tunnel", 30, -20))
end

-- Аккумуляторы у троп и домов
local SPOTS = { { -130, 60 }, { -420, 190 }, { 90, -130 }, { 285, -360 }, { 105, 130 }, { 340, 330 }, { -290, -40 }, { -440, -350 }, { -70, -235 }, { 230, -470 } }
local batteries = {}
local function battery(at)
	local item = block(Vector3.new(2, 1.5, 1.2), CFrame.new(at + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, random:NextNumber(0, 6), 0), Color3.fromRGB(186, 150, 40), M.Metal)
	item.Name = "Battery"
	local light, prompt = Instance.new("PointLight"), Instance.new("ProximityPrompt")
	light.Range, light.Brightness, light.Color, light.Parent = 9, 0.9, Color3.fromRGB(255, 210, 90), item
	prompt.ObjectText, prompt.ActionText, prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Parent = "Аккумулятор", "Взять", 0.6, 10, false, item
	batteries[item] = true
	prompt.Triggered:Connect(function(player)
		if not player:GetAttribute("Battery") and not player:GetAttribute("IsMonster") and player.Character and batteries[item] then
			batteries[item] = nil
			item:Destroy()
			player:SetAttribute("Battery", true)
		end
	end)
end
local function pack(player) -- аккумулятор виден на спине
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local old = character and character:FindFirstChild("BatteryPack")
	if old and not player:GetAttribute("Battery") then
		old:Destroy()
	elseif root and not old and player:GetAttribute("Battery") then
		local item = Instance.new("Part")
		item.Name, item.Size, item.Color, item.Material, item.CanCollide, item.CanQuery, item.Massless = "BatteryPack", Vector3.new(1.6, 1.3, 0.8), Color3.fromRGB(186, 150, 40), M.Metal, false, false, true
		item.CFrame = root.CFrame * CFrame.new(0, 0.4, 0.95)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = root, item, item
		item.Parent = character
	end
end

-- Надписи. В темноте без фонаря идти помогает строка «куда и сколько»
local ARROWS = { "↑", "↗", "→", "↘", "↓", "↙", "←", "↖" }
local function guide(player) -- ближайший аккумулятор, а с ним - ближайший незапущенный маяк
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return ""
	end
	local loaded = player:GetAttribute("Battery")
	local best, far, name = nil, math.huge, if loaded then "маяк" else "аккумулятор"
	local function try(at)
		local gap = ((at - root.Position) * Vector3.new(1, 0, 1)).Magnitude
		if gap < far then
			best, far = at, gap
		end
	end
	if loaded then
		for _, item in beacons do
			if not item.lit then
				try(item.at)
			end
		end
	else
		for item in batteries do
			try(item.Position)
		end
	end
	if not best then
		return ""
	end
	local way = root.CFrame:VectorToObjectSpace(best - root.Position)
	local index = math.round(math.atan2(way.X, -way.Z) / (math.pi / 4)) % 8 + 1
	return `{name} {ARROWS[index]} {math.round(far)} м`
end
local state = { title = "", text = "", left = 0 }
local boards = {}
local function board(player)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "ValleyBoard", false, 2, false
	local card = Instance.new("Frame")
	card.AnchorPoint, card.Position, card.Size = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 6), UDim2.fromOffset(270, 44)
	card.BackgroundColor3, card.BackgroundTransparency, card.Parent = Color3.fromHex("#282A2F"), 0.5, gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0, 10), card
	for index, name in { "Title", "Text" } do
		local label = Instance.new("TextLabel")
		label.Name, label.BackgroundTransparency, label.Font, label.TextColor3 = name, 1, if index == 1 then Enum.Font.GothamBold else Enum.Font.GothamMedium, Color3.fromHex("#F0F1F4")
		label.TextSize, label.Position, label.Size, label.Parent = if index == 1 then 14 else 11, UDim2.fromOffset(6, 4 + (index - 1) * 19), UDim2.new(1, -12, 0, 18), card
	end
	boards[player] = api.add(gui, player:WaitForChild("PlayerGui")) or gui
end
local function show()
	local lit = 0
	for _, item in beacons do
		lit += if item.lit then 1 else 0
	end
	for player, gui in boards do
		gui.Enabled = world ~= nil
		local card = gui:FindFirstChildOfClass("Frame")
		card.Title.Text = if state.left > 0 then `{state.title}  {state.left // 60}:{string.format("%02d", state.left % 60)}` else state.title
		card.Text.Text = if state.left > 0 then `Маяки {lit} из {#beacons}  ·  {guide(player)}` else state.text
	end
end
api.eachPlayer(function(player)
	board(player)
	api.connect(player:GetAttributeChangedSignal("Battery"), function()
		pack(player)
		show()
	end)
	api.connect(player.CharacterAdded, function(character)
		player:SetAttribute("Battery", nil)
		if not world then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Died:Once(function()
				state.deaths = (state.deaths or 0) + 1
			end)
		end
	end)
end)
api.connect(Players.PlayerRemoving, function(player)
	boards[player] = nil
end)

local grade
local function light(item)
	item.lit, item.light.Enabled, item.prompt.Enabled = true, true, false
	item.head.Material, item.head.Color = M.Neon, Color3.fromRGB(255, 190, 120)
	TweenService:Create(item.ray, TweenInfo.new(3), { Transparency = 0.72 }):Play()
	workspace:SetAttribute("MgletsNoise", item.at) -- маяк гудит: Мглец придёт посмотреть
	local safe = block(Vector3.one, CFrame.new(item.at + Vector3.new(0, 3, 0)), Color3.new(), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false })
	Collection:AddTag(safe, "Flare") -- но первые полминуты к разгоревшемуся свету не подойдёт
	Debris:AddItem(safe, 30)
	show()
end
local function raise()
	world = Instance.new("Folder")
	world.Name = "Valley"
	homes, beacons = {}, {}
	build()
	shared.Homes = homes
	api.add(world, workspace)
	for _, item in beacons do
		item.prompt.Triggered:Connect(function(player)
			if item.lit or player:GetAttribute("IsMonster") then
				return
			elseif not player:GetAttribute("Battery") then
				item.prompt.ActionText = "Нужен аккумулятор"
				task.delay(2, function()
					item.prompt.ActionText = "Запустить маяк"
				end)
				return
			end
			player:SetAttribute("Battery", nil)
			light(item)
		end)
	end
	grade = Instance.new("ColorCorrectionEffect") -- холодная выцветшая картинка
	grade.Name, grade.Saturation, grade.Contrast, grade.TintColor = "ValleyGrade", -0.34, 0.08, Color3.fromRGB(210, 224, 236)
	api.add(grade, Lighting)
end
local function clear()
	workspace:SetAttribute("MgletsOn", 0)
	workspace:SetAttribute("ValleyNight", nil)
	shared.Homes = nil
	for _, item in { world or false, grade or false } do
		if item then
			item:Destroy()
		end
	end
	table.clear(batteries)
	world, grade = nil, nil
	show()
end
api.onStop(clear)
local function wait_(seconds, each) -- секунды идут на табло; each может закончить раньше
	for left = seconds, 1, -1 do
		state.left = left
		show()
		if not world or not Land.valley() or each and each(left) then
			break
		end
		task.wait(1)
	end
	state.left = 0
end
local function round_()
	for _, item in beacons do
		item.lit, item.light.Enabled, item.prompt.Enabled, item.ray.Transparency = false, false, true, 1
		item.head.Material, item.head.Color = M.Glass, Color3.fromRGB(60, 40, 34)
	end
	for item in table.clone(batteries) do
		batteries[item] = nil
		item:Destroy()
	end
	local order = table.clone(SPOTS)
	random:Shuffle(order)
	for index = 1, 6 do
		battery(ground(order[index][1], order[index][2]))
	end
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Battery", nil)
	end
	workspace:SetAttribute("MgletsOn", 0)
	workspace:SetAttribute("HourAsk", 71)
	state.title, state.text, state.deaths = "ТЕМНЕЕТ ЧЕРЕЗ", "Найдите аккумуляторы у троп", 0
	wait_(workspace:GetAttribute("ValleyDay") or DAY)
	if not world then
		return
	end
	workspace:SetAttribute("HourAsk", 97)
	workspace:SetAttribute("ValleyNight", true)
	state.title, state.text = "ДО РАССВЕТА", ""
	local at = Land.PLACES[({ "station", "lower", "quarry", "tunnel" })[random:NextInteger(1, 4)]]
	workspace:SetAttribute("MgletsAt", Vector3.new(at[1], 0, at[2]))
	workspace:SetAttribute("MgletsOn", 1)
	local murk, limit, won, lost = NIGHT - random:NextInteger(120, 260), 3 * math.max(#Players:GetPlayers(), 1), false, false
	wait_(NIGHT, function(left)
		local thick = left <= murk and left > murk - 90
		if thick ~= (workspace:GetAttribute("MgletsOn") == 2) then
			workspace:SetAttribute("MgletsOn", if thick then 2 else 1) -- туман сгущает src/client/Senses
			state.title = if thick then "МГЛА · ДО РАССВЕТА" else "ДО РАССВЕТА"
		end
		won = true
		for _, item in beacons do
			won = won and item.lit
		end
		lost = state.deaths >= limit
		return won or lost
	end)
	if not world then
		return
	end
	workspace:SetAttribute("MgletsOn", 0)
	workspace:SetAttribute("HourAsk", 28)
	workspace:SetAttribute("ValleyNight", nil)
	state.title = if won then "РАССВЕТ! МАЯКИ ГОРЯТ" elseif lost then "ЛОГ ЗАБРАЛ ВСЕХ" else "НОЧЬ ПЕРЕЖИТА"
	state.text = "Новая ночь скоро"
	wait_(20)
end
api.spawn(function()
	while true do
		task.wait(0.5)
		local here = Land.valley and Land.valley() and workspace:GetAttribute("ValleyReady")
		if here and not world then
			raise()
			workspace:SetAttribute("ValleyBuilt", #world:GetChildren())
		elseif world and not here then
			clear()
		end
		if world then
			round_()
		end
	end
end)
return "Мглистый лог: режим готов"
