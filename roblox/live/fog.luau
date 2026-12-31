-- Плотный тёмный туман; кнопка FogToggle в меню владельца (действует на всех).
-- Появляется, исчезает и меняет цвет плавно; ход перехода 0..1 виден в атрибуте workspace.FogAmount.
-- Atmosphere не подходит: ночью она чернеет, а FogEnd при ней не действует.
local api = ...
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local function pick()
	return if workspace:GetAttribute("IsDay") then Color3.fromRGB(150, 156, 164) else Color3.fromRGB(38, 41, 49)
end
local COLOR = pick() -- днём туман светлый, ночью тёмный
local before = { FogStart = Lighting.FogStart, FogEnd = Lighting.FogEnd, FogColor = Lighting.FogColor }

local FAR = 1500 -- с какой дальности начинается переход
-- Сила тумана 0..100 (ползунок FogPower в меню): дальность видимости от WEAK до THICK
local WEAK, THICK, USUAL = 320, 14, 74
local wanted, power = USUAL, USUAL -- выбрано и сейчас (доезжает плавно)
local function near()
	return WEAK * (THICK / WEAK) ^ (power / 100)
end
-- Высота тумана 0..100 (ползунок FogHeight): до какой отметки над землёй он доходит. Как он сходит в чистый воздух,
-- считает src/client/Senses по высоте камеры
local wantedHeight, height = 60, 60
local function top()
	return 18 * (400 / 18) ^ (height / 100)
end
local function thick(y) -- 1 в гуще .. 0 над туманом
	local share = math.clamp((y / top() - 0.25) / 0.85, 0, 1)
	return 1 - share * share * (3 - 2 * share)
end
local FADE, RECOLOR = 5, 10 -- секунды: появление и смена цвета (как у смены дня и ночи)
local EDGE = 3090 -- чуть дальше края карты

local enabled = false
local clouds = {} -- дымка вокруг игроков: деталь -> частота клубов (мало и плотных: сотни прозрачных клубов вдвое замедляют телефон)
local scene -- небо и коробка, пока туман хоть немного виден

local function cloud(name, size, puff, opacity, rate)
	local item = Instance.new("Part")
	item.Name = name
	item.Size = size
	item.Transparency = 1
	item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
	item.Massless = true
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(COLOR)
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new(puff, puff * 1.5)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 1 - opacity),
		NumberSequenceKeypoint.new(0.8, 1 - opacity), NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(6, 9)
	emitter.Rate = rate
	emitter.Speed = NumberRange.new(0.5, 2)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-8, 8)
	emitter.Parent = item
	clouds[item] = rate
	item.Destroying:Once(function()
		clouds[item] = nil
	end)
	return item
end

local function mist(character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	while root and not character:IsDescendantOf(workspace) do
		if not character.Parent and not Players:GetPlayerFromCharacter(character) then
			return
		end
		task.wait()
	end
	if not root or not enabled or character:FindFirstChild("Mist") then
		return
	end
	local low = cloud("Mist", Vector3.new(70, 14, 70), 18, 0.45, 13)
	low.CFrame = root.CFrame * CFrame.new(0, 3, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, low
	weld.Parent = low
	low.Parent = character
	-- Густой слой над головой: следует за игроком и на холмах.
	local high = cloud("HighMist", Vector3.new(90, 30, 90), 30, 0.75, 14)
	high.Anchored = true
	high.Position = Vector3.new(root.Position.X, math.max(40, root.Position.Y + 27), root.Position.Z)
	high.Parent = workspace
	local roof = RaycastParams.new()
	roof.FilterType = Enum.RaycastFilterType.Include
	roof.FilterDescendantsInstances = { workspace.Terrain }
	task.spawn(function()
		while high.Parent and root.Parent and character.Parent do
			high.Position = Vector3.new(root.Position.X, math.max(40, root.Position.Y + 27), root.Position.Z)
			-- В пещере воздух чистый
			local covered = workspace:Raycast(root.Position, Vector3.new(0, 70, 0), roof) ~= nil
			for item, share in { [low] = if covered then 0 else thick(low.Position.Y), [high] = if covered then 0 else thick(high.Position.Y) } do
				if clouds[item] then
					item.ParticleEmitter.Rate = if enabled then clouds[item] * share * math.min(power / USUAL, 1) * math.clamp(near() / 45, 0.35, 1) else 0
				end
			end
			task.wait(0.2)
		end
		high:Destroy()
	end)
end

local function build()
	scene = { hidden = {}, parts = {} }
	for _, item in Lighting:GetChildren() do
		if item:IsA("Atmosphere") or item:IsA("Sky") then
			item.Parent = nil
			table.insert(scene.hidden, item)
		end
	end
	scene.sky = Instance.new("Sky")
	scene.sky.StarCount = 0
	scene.sky.CelestialBodiesShown = false
	-- Обычный туман не закрывает небо, зато далёкая деталь полностью становится его цвета:
	-- коробка вокруг карты выглядит сплошной пеленой.
	scene.shell = Instance.new("Model")
	scene.shell.Name = "FogShell"
	local function side(size, position)
		local item = Instance.new("Part")
		item.Anchored = true
		item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow = false, false, false, false
		item.Size = size
		item.Position = position
		item.Transparency = 1
		item.Material = Enum.Material.SmoothPlastic
		item.Parent = scene.shell
		table.insert(scene.parts, item)
	end
	local tile = EDGE / 2 -- деталь не бывает длиннее 2048
	for a = -1.5, 1.5 do
		for b = -1.5, 1.5 do
			side(Vector3.new(tile, 4, tile), Vector3.new(a * tile, 600, b * tile))
		end
		for _, sign in { -1, 1 } do
			side(Vector3.new(4, 640, tile), Vector3.new(EDGE * sign, 290, a * tile))
			side(Vector3.new(tile, 640, 4), Vector3.new(a * tile, 290, EDGE * sign))
		end
	end
	scene.shell.Parent = workspace
end
local function clear()
	if scene then
		scene.shell:Destroy()
		scene.sky:Destroy()
		for _, item in scene.hidden do
			item.Parent = Lighting
		end
		scene = nil
	end
	for name, value in before do
		Lighting[name] = value
	end
end

local function show(amount)
	if amount <= 0 then
		clear()
	else
		if not scene then
			build()
		end
		scene.sky.Parent = if amount >= 1 then Lighting else nil -- звёзды убираем, когда их уже не видно
		Lighting.FogStart = 0
		Lighting.FogColor = COLOR
		-- Равномерно на глаз: каждую секунду туман подходит во столько же раз ближе
		Lighting.FogEnd = FAR * (near() / FAR) ^ amount
		for _, item in scene.parts do
			item.Color = COLOR
			item.Transparency = 1 - math.min(amount * 1.4, 1)
		end
	end
	workspace:SetAttribute("FogAmount", math.round(amount * 25) / 25)
	workspace:SetAttribute("FogNear", math.round(near()))
	workspace:SetAttribute("FogTop", math.round(top() * 10) / 10)
end

local function set(on)
	enabled = on
	workspace:SetAttribute("FogOn", on)
	for _, player in Players:GetPlayers() do
		if on and player.Character then
			task.spawn(mist, player.Character)
		end
	end
	if not on then -- новые клубы не появляются, старые сами тают
		local old = table.clone(clouds)
		for item in old do
			item.ParticleEmitter.Rate = 0
		end
		task.delay(9, function()
			for item in old do
				if not enabled then
					item:Destroy()
				end
			end
		end)
	end
end

-- Включён ли туман и какой силы - как оставили в прошлый раз
local store = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local found, last = pcall(store.GetAsync, store, "fogOn")
set(not (found and last == false))
local amount = if enabled then 1 else 0
show(amount)
api.spawn(function()
	local from, goal, progress = COLOR, COLOR, 1
	while true do
		local delta = task.wait(0.05)
		local target = if enabled then 1 else 0
		local moved = amount ~= target
		if moved then
			amount += math.clamp(target - amount, -delta / FADE, delta / FADE)
		end
		if power ~= wanted then
			moved = true
			power += math.clamp(wanted - power, -delta * 120, delta * 120)
		end
		if height ~= wantedHeight then
			moved = true
			height += math.clamp(wantedHeight - height, -delta * 60, delta * 60)
		end
		if pick() ~= goal then
			from, goal, progress = COLOR, pick(), 0
		end
		if progress < 1 then
			moved = true
			progress = math.min(progress + delta / RECOLOR, 1)
			COLOR = from:Lerp(goal, progress)
			for item in clouds do
				item.ParticleEmitter.Color = ColorSequence.new(COLOR)
			end
		end
		if moved and (amount > 0 or scene) then
			show(amount)
		end
	end
end)
api.onStop(function()
	enabled = false
	for item in table.clone(clouds) do
		item:Destroy()
	end
	clear()
	workspace:SetAttribute("FogOn", nil)
	workspace:SetAttribute("FogAmount", nil)
	workspace:SetAttribute("FogNear", nil)
	workspace:SetAttribute("FogPower", nil)
	workspace:SetAttribute("FogTop", nil)
	workspace:SetAttribute("FogHeight", nil)
end)

api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, mist)
end)
-- Выбор владельца помнится между серверами
workspace:SetAttribute("FogPower", wanted)
workspace:SetAttribute("FogHeight", wantedHeight)
local touched, saved = false, true
api.spawn(function()
	local ok, value = pcall(store.GetAsync, store, "fogPower")
	if ok and type(value) == "number" and not touched then
		wanted = math.clamp(value, 0, 100)
		workspace:SetAttribute("FogPower", wanted)
	end
	ok, value = pcall(store.GetAsync, store, "fogHeight")
	if ok and type(value) == "number" and not touched then
		wantedHeight = math.clamp(value, 0, 100)
		workspace:SetAttribute("FogHeight", wantedHeight)
	end
	while true do
		task.wait(7)
		if not saved then
			saved = true
			local power, on = pcall(store.SetAsync, store, "fogPower", wanted), pcall(store.SetAsync, store, "fogOn", enabled)
			local tall = pcall(store.SetAsync, store, "fogHeight", wantedHeight)
			if not (power and on and tall) then
				saved = false
			end
		end
	end
end)
local lastPress = 0
api.onInput(function(player, kind, value)
	if player.UserId == game.CreatorId and kind == "button" and value == "FogToggle" and os.clock() - lastPress > 0.4 then
		lastPress = os.clock()
		set(not enabled)
		saved = false
	end
	local chosen = player.UserId == game.CreatorId and kind == "button" and value:match("^FogPower=(%d+)$")
	if chosen then
		wanted = math.clamp(tonumber(chosen) or USUAL, 0, 100)
		touched, saved = true, false
		workspace:SetAttribute("FogPower", wanted)
	end
	local tall = player.UserId == game.CreatorId and kind == "button" and value:match("^FogHeight=(%d+)$")
	if tall then
		wantedHeight = math.clamp(tonumber(tall) or 60, 0, 100)
		touched, saved = true, false
		workspace:SetAttribute("FogHeight", wantedHeight)
	end
end)
return if enabled then "Туман стоит" else "Туман выключен"
