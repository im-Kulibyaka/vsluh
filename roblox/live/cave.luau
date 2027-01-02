-- Костёр в пещере на месте появления. Саму пещеру вырезает grass.luau; пол на высоте 10.
local api = ...
local FLOOR = 10
local Players = game:GetService("Players")
local at = Vector3.new(0, FLOOR, -17)
local camp = Instance.new("Model")
camp.Name = "Campfire"
local random = Random.new(7)

local function part(size, cframe, color, material, shape)
	local item = Instance.new("Part")
	item.Anchored = true
	item.Shape = shape or Enum.PartType.Block
	item.Size, item.CFrame, item.Color, item.Material = size, cframe, color, material
	item.TopSurface, item.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	item.Parent = camp
	return item
end
-- Камни вокруг, поленья шалашом, угли
for index = 1, 11 do
	local place = CFrame.new(at) * CFrame.Angles(0, index / 11 * 2 * math.pi, 0) * CFrame.new(0, 0.3, -3.4)
	local size = Vector3.new(random:NextNumber(1.3, 1.9), random:NextNumber(0.9, 1.4), random:NextNumber(1.1, 1.6))
	local grey = random:NextInteger(70, 105)
	part(size, place * CFrame.Angles(random:NextNumber(-0.3, 0.3), random:NextNumber(0, 3), random:NextNumber(-0.3, 0.3)),
		Color3.fromRGB(grey, grey, grey + 4), Enum.Material.Slate)
end
for index = 1, 6 do
	part(Vector3.new(3.6, 0.6, 0.6),
		CFrame.new(at + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, index / 6 * 2 * math.pi, 0) * CFrame.new(1.1, 0, 0) * CFrame.Angles(0, 0, math.rad(-48)),
		Color3.fromRGB(74, 48, 30), Enum.Material.Wood, Enum.PartType.Cylinder)
end
local coals = part(Vector3.new(0.5, 4.2, 4.2), CFrame.new(at + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)),
	Color3.fromRGB(255, 96, 28), Enum.Material.Neon, Enum.PartType.Cylinder)
coals.Transparency = 0.25
-- Брёвна, чтобы сидеть у огня
for _, turn in { 90, -90 } do
	local log = part(Vector3.new(8, 1.8, 1.8), CFrame.new(at + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, math.rad(turn), 0) * CFrame.new(0, 0, -9),
		Color3.fromRGB(92, 62, 40), Enum.Material.Wood, Enum.PartType.Cylinder)
	log.Name = "Log"
end

local heart = part(Vector3.new(2, 1, 2), CFrame.new(at + Vector3.new(0, 1, 0)), Color3.new(), Enum.Material.SmoothPlastic)
heart.Transparency, heart.CanCollide, heart.CanQuery, heart.CanTouch = 1, false, false, false
local function emitter(properties)
	local item = Instance.new("ParticleEmitter")
	for name, value in properties do
		item[name] = value
	end
	item.Parent = heart
end
emitter({
	Texture = "rbxasset://textures/particles/fire_main.dds", LightEmission = 1, LightInfluence = 0, Rate = 38,
	Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 70, 20)),
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.6), NumberSequenceKeypoint.new(0.4, 2.2), NumberSequenceKeypoint.new(1, 0.4) }),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(1, 1) }),
	Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(4, 7), SpreadAngle = Vector2.new(9, 9),
	Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
})
emitter({ -- искры
	Texture = "rbxasset://textures/particles/sparkles_main.dds", LightEmission = 1, LightInfluence = 0, Rate = 9,
	Color = ColorSequence.new(Color3.fromRGB(255, 170, 70)), Size = NumberSequence.new(0.22, 0.05), Transparency = NumberSequence.new(0, 1),
	Lifetime = NumberRange.new(1.2, 2.4), Speed = NumberRange.new(5, 10), SpreadAngle = Vector2.new(22, 22), Drag = 1,
})
emitter({ -- дым
	Texture = "rbxasset://textures/particles/smoke_main.dds", LightInfluence = 1, Rate = 5, Color = ColorSequence.new(Color3.fromRGB(70, 68, 66)),
	Size = NumberSequence.new(2, 7), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.8), NumberSequenceKeypoint.new(1, 1) }),
	Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(4, 6), SpreadAngle = Vector2.new(12, 12),
})
local light = Instance.new("PointLight")
light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 150, 70), 55, 2.6, true
light.Parent = heart
local crackle = Instance.new("Sound")
crackle.SoundId = "rbxassetid://98383991515992" -- Knisterndes Kaminfeuer, лицензированная библиотека Roblox
crackle.Looped, crackle.Volume, crackle.RollOffMinDistance, crackle.RollOffMaxDistance = true, 0.7, 8, 90
crackle.Parent = heart
api.add(camp, workspace)
crackle:Play()

-- Убранство: места ищем лучами по настоящим стенам, поэтому ждём, пока grass.luau построит пещеру.
local function decorate(decor)
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Include
	rays.FilterDescendantsInstances = { workspace.Terrain }
	local function cast(from, direction)
		return workspace:Raycast(from, direction, rays)
	end
	local dice = Random.new(19)
	local STONES = { Color3.fromRGB(88, 84, 82), Color3.fromRGB(66, 67, 74), Color3.fromRGB(76, 72, 70) }
	local function put(size, cframe, color, material, solid)
		local item = Instance.new("Part")
		item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, solid == true, false, false
		item.Size, item.CFrame, item.Color, item.Material = size, cframe, color, material
		item.TopSurface, item.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		item.Parent = decor
		return item
	end
	local function oval(size, cframe, color, material, solid) -- вытянутая капля
		local item = put(size, cframe, color, material, solid)
		Instance.new("SpecialMesh", item).MeshType = Enum.MeshType.Sphere
		return item
	end
	local function glow(parent, color, range, brightness)
		local item = Instance.new("PointLight")
		item.Color, item.Range, item.Brightness = color, range, brightness
		item.Parent = parent
		return item
	end

	-- Сталактиты гроздьями; над проходом и серединой короткие, чтобы монстр не задевал
	for index = 1, 34 do
		local tunnel = index > 24
		local x = if tunnel then dice:NextNumber(-10, 10) else dice:NextNumber(-27, 27)
		local z = if tunnel then dice:NextNumber(-76, -34) else dice:NextNumber(-25, 25)
		local hit = cast(Vector3.new(x, 18, z), Vector3.new(0, 45, 0))
		if hit then
			local longest = math.clamp(hit.Position.Y - 30, 1.5, 9)
			for piece = 1, dice:NextInteger(2, 4) do
				local length = longest * dice:NextNumber(0.45, 1) / (if piece == 1 then 1 else 1.7)
				local width = math.clamp(length * 0.34, 0.7, 2.6)
				local shift = if piece == 1 then Vector3.zero else Vector3.new(dice:NextNumber(-2, 2), 0, dice:NextNumber(-2, 2))
				oval(Vector3.new(width, length * 2, width), CFrame.new(hit.Position + shift + Vector3.new(0, 0.6, 0))
					* CFrame.Angles(dice:NextNumber(-0.07, 0.07), dice:NextNumber(0, 3), dice:NextNumber(-0.07, 0.07)),
					STONES[dice:NextInteger(1, 3)], Enum.Material.Slate)
			end
		end
	end
	-- Сталагмиты и валуны вдоль стен зала; проход к выходу свободен
	for index = 1, 26 do
		local angle = index / 26 * 2 * math.pi + dice:NextNumber(-0.1, 0.1)
		local way = Vector3.new(math.sin(angle), 0, math.cos(angle))
		local wall = cast(Vector3.new(0, 13, 0), way * 60)
		if wall and not (way.Z < -0.6) then
			local spot = Vector3.new(wall.Position.X, FLOOR, wall.Position.Z) - way * dice:NextNumber(1, 4)
			local color = STONES[dice:NextInteger(1, 3)]
			if index % 2 == 0 then
				local height = dice:NextNumber(3, 8)
				oval(Vector3.new(height * 0.45, height * 2, height * 0.45), CFrame.new(spot), color, Enum.Material.Slate, true)
				oval(Vector3.new(height * 0.3, height, height * 0.3), CFrame.new(spot + Vector3.new(dice:NextNumber(-2, 2), 0, dice:NextNumber(-2, 2))), color, Enum.Material.Slate, true)
			else
				local size = dice:NextNumber(2.5, 5)
				oval(Vector3.new(size * 1.3, size, size * 1.1), CFrame.new(spot + Vector3.new(0, size * 0.2, 0)) * CFrame.Angles(dice:NextNumber(-0.4, 0.4), dice:NextNumber(0, 3), dice:NextNumber(-0.4, 0.4)), color, Enum.Material.Rock, true)
			end
		end
	end
	-- Кристаллы светят холодно: спорят с тёплым костром
	for _, place in { { 62, Color3.fromRGB(90, 190, 255) }, { 178, Color3.fromRGB(120, 130, 255) }, { 292, Color3.fromRGB(80, 225, 215) } } do
		local way = Vector3.new(math.sin(math.rad(place[1])), 0, math.cos(math.rad(place[1])))
		local wall = cast(Vector3.new(0, 14, 0), way * 60)
		if wall then
			local foot = Vector3.new(wall.Position.X, FLOOR - 0.3, wall.Position.Z) - way * 2.5
			for piece = 1, 7 do
				local height = if piece == 1 then 6 else dice:NextNumber(1.6, 4.2)
				local width = height * 0.2 + 0.2
				local lean = CFrame.new(foot + Vector3.new(dice:NextNumber(-2.2, 2.2), 0, dice:NextNumber(-2.2, 2.2)) * (if piece == 1 then 0 else 1))
					* CFrame.Angles(dice:NextNumber(-0.45, 0.45), dice:NextNumber(0, 3), dice:NextNumber(-0.45, 0.45))
				local body = put(Vector3.new(width, height, width), lean * CFrame.new(0, height / 2, 0), place[2], Enum.Material.Glass)
				body.Transparency, body.Reflectance = 0.3, 0.1
				put(Vector3.new(width * 0.55, height * 0.86, width * 0.55), body.CFrame * CFrame.Angles(0, 0.8, 0), place[2], Enum.Material.Neon).Transparency = 0.15
				if piece == 1 then
					glow(body, place[2], 22, 1.5)
				end
			end
		end
	end
	-- Факелы по стенам прохода, через один с каждой стороны
	local flames = {}
	for index, z in { -36, -50, -64, -78 } do
		local side = if index % 2 == 0 then 1 else -1
		local wall = cast(Vector3.new(0, 17, z), Vector3.new(side * 40, 0, 0))
		if wall then
			local hold = CFrame.new(wall.Position - Vector3.new(side * 0.9, 0, 0)) * CFrame.Angles(0, 0, math.rad(side * 24))
			put(Vector3.new(0.45, 3, 0.45), hold, Color3.fromRGB(78, 52, 34), Enum.Material.Wood)
			put(Vector3.new(0.8, 0.7, 0.8), hold * CFrame.new(0, 1.3, 0), Color3.fromRGB(40, 38, 38), Enum.Material.Metal)
			local tip = put(Vector3.new(0.6, 0.3, 0.6), hold * CFrame.new(0, 1.8, 0), Color3.fromRGB(255, 120, 40), Enum.Material.Neon)
			local fire = Instance.new("ParticleEmitter")
			fire.Texture, fire.LightEmission, fire.LightInfluence, fire.Rate = "rbxasset://textures/particles/fire_main.dds", 1, 0, 16
			fire.Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 70, 20))
			fire.Size, fire.Transparency = NumberSequence.new(1.1, 0.2), NumberSequence.new(0.2, 1)
			fire.Lifetime, fire.Speed, fire.SpreadAngle = NumberRange.new(0.4, 0.8), NumberRange.new(2, 3.5), Vector2.new(8, 8)
			fire.Parent = tip
			table.insert(flames, glow(tip, Color3.fromRGB(255, 150, 70), 26, 1.6))
		end
	end
	-- Лужа, в которую капает с потолка
	local pool = Vector3.new(15, FLOOR + 0.12, 13)
	for _, blot in { { 0, 0, 11, 8 }, { -4, 2.5, 7, 6 }, { 4, -2, 6, 5 } } do
		local water = oval(Vector3.new(blot[3], 0.22, blot[4]), CFrame.new(pool + Vector3.new(blot[1], 0, blot[2])), Color3.fromRGB(38, 58, 70), Enum.Material.Glass)
		water.Transparency, water.Reflectance = 0.25, 0.25
	end
	local roof = cast(pool + Vector3.new(0, 4, 0), Vector3.new(0, 45, 0))
	local height = if roof then roof.Position.Y - pool.Y else 15
	local source = put(Vector3.new(2, 0.2, 2), CFrame.new(pool + Vector3.new(0, height - 0.5, 0)), Color3.new(), Enum.Material.SmoothPlastic)
	source.Transparency = 1
	local drops = Instance.new("ParticleEmitter")
	drops.Texture, drops.Rate, drops.Color = "rbxasset://textures/particles/sparkles_main.dds", 1.4, ColorSequence.new(Color3.fromRGB(170, 215, 240))
	drops.Size, drops.Transparency, drops.EmissionDirection = NumberSequence.new(0.28), NumberSequence.new(0.2), Enum.NormalId.Bottom
	drops.Acceleration, drops.Speed, drops.SpreadAngle = Vector3.new(0, -50, 0), NumberRange.new(0), Vector2.zero
	drops.Lifetime = NumberRange.new(math.sqrt(2 * height / 50))
	drops.Parent = source
	-- Пылинки в свете огня
	local air = put(Vector3.new(44, 16, 44), CFrame.new(0, FLOOR + 9, 0), Color3.new(), Enum.Material.SmoothPlastic)
	air.Transparency = 1
	local dust = Instance.new("ParticleEmitter")
	dust.Texture, dust.Rate, dust.LightEmission = "rbxasset://textures/particles/sparkles_main.dds", 7, 0.6
	dust.Color, dust.Size = ColorSequence.new(Color3.fromRGB(255, 205, 150)), NumberSequence.new(0.09)
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime, dust.Speed, dust.SpreadAngle = NumberRange.new(6, 10), NumberRange.new(0.2, 0.7), Vector2.new(180, 180)
	dust.Parent = air
	local drip = Instance.new("Sound")
	drip.SoundId, drip.Looped, drip.Volume = "rbxassetid://9126190860", true, 0.35
	drip.RollOffMinDistance, drip.RollOffMaxDistance = 6, 70
	drip.Parent = source
	drip.Playing = true
	return flames
end
local decor, torches
local function furnish()
	if decor then
		decor:Destroy()
	end
	decor, torches = nil, {}
	if workspace:GetAttribute("CaveReady") then
		decor = Instance.new("Model")
		decor.Name = "CaveDecor"
		torches = decorate(decor)
		decor.Parent = workspace
	end
end
furnish()
api.connect(workspace:GetAttributeChangedSignal("CaveReady"), furnish)
api.onStop(function()
	if decor then
		decor:Destroy()
	end
end)

-- Внутри пещеры тумана нет: он начинается дальше выхода. Туман и дальность у каждого игрока свои.
-- Насколько игрок внутри (0..1), видно в его атрибуте CaveLevel; монстру зрение настраивает monster.luau.
local CLEAR, LIMIT = 90, 140 -- до какого расстояния чисто и где туман снова сплошной
local levels = {}
local function look(player)
	if player:GetAttribute("IsMonster") then
		return
	end
	local level, fog = levels[player] or 0, workspace:GetAttribute("FogAmount") or 0
	if level <= 0 or fog <= 0 then
		api.view(player, {})
		return
	end
	local shared = game:GetService("Lighting").FogEnd
	api.view(player, {
		FogStart = CLEAR * level, FogEnd = math.max(shared * (math.max(LIMIT, shared) / shared) ^ level, CLEAR * level + 1),
		HideParticles = if level > 0.3 then { "Mist", "HighMist" } else nil,
	})
end
local function inside(point)
	if workspace:GetAttribute("Map") then
		return false -- на полях пещеры нет
	end
	if point.Y > FLOOR + 45 or point.Y < FLOOR - 5 then
		return false
	end
	local hall = (point.X / 36) ^ 2 + (point.Z / 36) ^ 2 < 1
	return hall or (math.abs(point.X) < 17 and point.Z < 0 and point.Z > -84)
end
local function setLevel(player, level)
	levels[player] = level
	player:SetAttribute("CaveLevel", level)
	look(player)
end
api.spawn(function()
	while true do
		local delta = task.wait(0.1)
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local goal = if root and inside(root.Position) then 1 else 0
			local level = levels[player] or 0
			if level ~= goal then
				setLevel(player, level + math.clamp(goal - level, -delta / 1.5, delta / 1.5))
			end
		end
	end
end)
api.connect(Players.PlayerRemoving, function(player)
	levels[player] = nil
end)
for _, name in { "FogAmount", "FogNear" } do
	api.connect(workspace:GetAttributeChangedSignal(name), function()
		for player, level in levels do
			if level > 0 then
				look(player)
			end
		end
	end)
end
api.eachPlayer(function(player)
	-- Монстр снова стал человеком: возвращаем зрение пещеры
	api.connect(player:GetAttributeChangedSignal("ViewAsk"), function()
		task.defer(look, player)
	end)
end)
api.onStop(function()
	for player in levels do
		if player.Parent then
			player:SetAttribute("CaveLevel", nil)
			if not player:GetAttribute("IsMonster") then
				api.view(player, {})
			end
		end
	end
end)

-- Roblox ставит появившегося игрока в толщу потолка: сразу переносим его на пол, лицом к костру.
local function arrive(player, character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:WaitForChild("Humanoid", 10)
	while root and humanoid and player.Character == character and not character:IsDescendantOf(workspace) do
		task.wait()
	end
	if not root or not humanoid or player.Character ~= character then
		return
	end
	task.wait()
	local stand = humanoid.HipHeight + root.Size.Y / 2
	local place = Vector3.new(random:NextNumber(-5, 5), FLOOR + stand + 0.2, random:NextNumber(-3, 5))
	local bed = shared.Bed and shared.Bed(player, stand) -- спальный мешок в бэкрумс: sleepbag.luau
	if bed then
		character:PivotTo(bed)
		setLevel(player, 0)
		return
	end
	if workspace:GetAttribute("Map") then -- поля: просто на траву
		local x, z = random:NextNumber(-9, 9), random:NextNumber(-9, 9)
		local rays = RaycastParams.new()
		rays.FilterType, rays.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain }
		local hit = workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -160, 0), rays)
		character:PivotTo(CFrame.lookAlong(Vector3.new(x, (if hit then hit.Position.Y else workspace.SpawnLocation.Position.Y + 0.5) + stand + 0.3, z), -Vector3.zAxis))
		setLevel(player, 0)
		return
	end
	if workspace:GetAttribute("CaveClosed") then -- вход закрыт (exit.luau): появляется снаружи
		character:PivotTo(CFrame.lookAlong(Vector3.new(random:NextNumber(-16, 16), FLOOR + stand + 1.5, random:NextNumber(-130, -108)), -Vector3.zAxis))
		setLevel(player, 0)
		return
	end
	character:PivotTo(CFrame.lookAt(place, Vector3.new(at.X, place.Y, at.Z)))
	setLevel(player, 1)
end
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, function(character)
		if not player:GetAttribute("StayPut") and not character:FindFirstChild("DogServer") then -- тело из модуля ставит на место monster.luau
			arrive(player, character)
		end
	end)
	-- Владелец сменил карту (grass.luau): все переносятся на её начало
	api.connect(workspace:GetAttributeChangedSignal("MapAt"), function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and workspace:GetAttribute("MapAt") then
			humanoid.Sit = false
			local root = character:FindFirstChild("HumanoidRootPart")
			if root then
				root.AssemblyLinearVelocity = Vector3.zero
			end
			arrive(player, character)
		end
	end)
	-- На новом сервере игрок мог появиться раньше, чем загрузилась пещера
	if player.Character and workspace.DistributedGameTime < 60 then
		local character = player.Character
		api.spawn(function()
			arrive(player, character)
		end)
	end
end)

api.spawn(function()
	local TweenService = game:GetService("TweenService")
	while true do -- огонь мерцает
		local time = random:NextNumber(0.12, 0.3)
		TweenService:Create(light, TweenInfo.new(time), { Brightness = random:NextNumber(2, 3.2), Range = random:NextNumber(50, 58) }):Play()
		for _, torch in torches do
			TweenService:Create(torch, TweenInfo.new(time), { Brightness = random:NextNumber(1.2, 1.9) }):Play()
		end
		task.wait(time)
	end
end)
return "Костёр горит"
