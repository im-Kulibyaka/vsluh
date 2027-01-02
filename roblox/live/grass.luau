-- Карт три: лес с пещерой, бесконечные поля и бэкрумс (здесь только ровный пол под ковром, комнаты строят rooms.luau и src/client/Rooms); владелец выбирает в окне «Карты» (maps.luau), после перезапуска сервер строит выбранную.
-- Поля строятся кусками вокруг игроков, далёкие куски убираются; какие там холмы, решает число MapSeed.
-- Лес: 6144 x 6144: тёмный лес, поляны, горы, озёра, реки и пещера на месте появления (костёр в ней ставит cave.luau).
-- Стебельки включены в файле игры (Terrain.Decoration), их качает ветер.
-- Форма земли в src/shared/Land. Вглубь порода идёт до отметки BOTTOM, под ней и по краям тонкий камень, который
-- ничем не пробить, а ещё ниже плита с сеткой. Взрывы копают землю везде, кроме пещеры.
local api = ...
local Players = game:GetService("Players")
local Land = require(game:GetService("ReplicatedStorage"):WaitForChild("Land", 5))
local terrain = workspace.Terrain
local base, spawn = workspace.Baseplate, workspace.SpawnLocation
local before = { base = base.Position, color = terrain:GetMaterialColor(Enum.Material.Grass), wind = workspace.GlobalWind, look = spawn.Transparency, place = spawn.Position }
local GROUND, CAVE, HALF, BOTTOM = Land.GROUND, Land.CAVE, Land.HALF, Land.BOTTOM
local heightAt, hollow = Land.height, Land.hollow
local THIN = 4 -- толщина каменного слоя
local FOREVER = 100000 -- дальше этого движок теряет точность: край полей
local function fields()
	return Land.fields ~= nil and Land.fields()
end
local function valley()
	return Land.valley ~= nil and Land.valley()
end
local function rooms()
	return Land.rooms ~= nil and Land.rooms() ~= nil
end
if fields() or valley() then -- карту обновляют на ходу: стены леса ниже считаются по лесу
	workspace:SetAttribute("Map", nil)
	Land.refresh()
end

api.onStop(function()
	terrain:Clear()
	base.Position = before.base
	spawn.Transparency, spawn.Position = before.look, before.place
	terrain:SetMaterialColor(Enum.Material.Grass, before.color)
	workspace.GlobalWind = before.wind
end)

base.Position = Vector3.new(0, BOTTOM - THIN - base.Size.Y / 2, 0)
-- Непробиваемый слой: детали, а не рельеф, поэтому взрывы их не берут
local shell = Instance.new("Folder")
shell.Name = "Bedrock"
local function slab(size, position, home)
	local item = Instance.new("Part")
	item.Name, item.Anchored, item.Locked, item.CastShadow = "Bedrock", true, true, false
	item.Material, item.Color = Enum.Material.Slate, Color3.fromRGB(58, 58, 64)
	item.TopSurface, item.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	item.Size, item.Position = size, position
	item.Parent = home or shell
	return item
end
local TILE = HALF / 2 -- деталь не бывает длиннее 2048
for x = -1.5, 1.5 do
	for z = -1.5, 1.5 do
		slab(Vector3.new(TILE, THIN, TILE), Vector3.new(x * TILE, BOTTOM - THIN / 2, z * TILE))
	end
end
-- Стены чуть внутри края, сверху повторяют рельеф и наружу не торчат
local WIDE, EDGE = 128, HALF - 14
for along = -HALF + WIDE / 2, HALF, WIDE do
	for _, side in { -EDGE, EDGE } do
		for _, turned in { false, true } do
			local peak = math.huge
			for step = -WIDE / 2, WIDE / 2, 8 do
				local x, z = along + step, side
				peak = math.min(peak, if turned then heightAt(z, x) else heightAt(x, z))
			end
			local tall = peak - 1.5 - BOTTOM
			slab(
				if turned then Vector3.new(THIN, tall, WIDE) else Vector3.new(WIDE, tall, THIN),
				if turned then Vector3.new(side, BOTTOM + tall / 2, along) else Vector3.new(along, BOTTOM + tall / 2, side)
			)
		end
	end
end
api.add(shell)
local meadowShell = Instance.new("Folder") -- такой же слой под полями: по плите на кусок
meadowShell.Name = "Bedrock"
api.add(meadowShell)
-- Невидимая твёрдая опора вровень с землёй: появившийся игрок стоит, пока телефон загружает карту
spawn.Transparency, spawn.CanCollide = 1, true
spawn.Position = Vector3.new(0, GROUND + 2 - spawn.Size.Y / 2, 0)
workspace.GlobalWind = Vector3.new(9, 0, 5)
local waterBefore = { terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance, terrain.WaterWaveSize }
terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance, terrain.WaterWaveSize = Color3.fromRGB(16, 30, 32), 0.45, 0.35, 0.08
api.onStop(function()
	terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance, terrain.WaterWaveSize = table.unpack(waterBefore)
end)

local CELL, CHUNK = 4, 64
local SIDE = CELL * CHUNK
local grass, air, rock, soil = Enum.Material.Grass, Enum.Material.Air, Enum.Material.Rock, Enum.Material.Ground

-- Сразу вся толща слишком тяжела для телефона (зависает на полминуты), поэтому сначала земля строится до SHALLOW,
-- а глубже, до самого камня, дорастает под тем местом, где копают: снаружи этого не видно
local DEPTHS = { { 0, -32, soil }, { -32, -256, rock }, { -256, -640, Enum.Material.Slate }, { -640, BOTTOM, Enum.Material.Basalt } } -- верх, низ, порода
local SHALLOW, STEP, AHEAD = -64, 128, 110
local bottoms = {} -- кусок карты -> докуда построен
local function deepen(cx, cz, goal)
	local key = Vector3.new(cx, 0, cz) -- Vector2 ключом таблицы быть не может
	local from = bottoms[key] or 0
	goal = math.max(goal, BOTTOM)
	if goal >= from then
		return
	end
	bottoms[key] = goal
	for _, layer in DEPTHS do
		local high, low = math.min(layer[1], from), math.max(layer[2], goal)
		if high > low then
			terrain:FillBlock(CFrame.new(cx + SIDE / 2, (high + low) / 2, cz + SIDE / 2), Vector3.new(SIDE, high - low, SIDE), layer[3])
		end
	end
end
local function piece(x, z)
	if fields() then
		return x // SIDE * SIDE, z // SIDE * SIDE
	end
	return math.clamp(x // SIDE * SIDE, -HALF, HALF - SIDE), math.clamp(z // SIDE * SIDE, -HALF, HALF - SIDE)
end
local function digging(at, margin) -- земли под этим местом должно хватать с запасом
	if at.Y - margin > SHALLOW then
		return
	end
	local goal = (at.Y - margin) // STEP * STEP
	for _, x in { -60, 60 } do
		for _, z in { -60, 60 } do
			local cx, cz = piece(at.X + x, at.Z + z)
			if bottoms[Vector3.new(cx, 0, cz)] then -- ещё не построенный кусок не трогаем
				deepen(cx, cz, goal)
			end
		end
	end
end

local STONE = { [rock] = Color3.fromRGB(88, 84, 82), [Enum.Material.Slate] = Color3.fromRGB(66, 67, 74), [Enum.Material.Basalt] = Color3.fromRGB(44, 44, 50), [soil] = Color3.fromRGB(84, 70, 56), [Enum.Material.Mud] = Color3.fromRGB(46, 38, 32), [Enum.Material.LeafyGrass] = Color3.fromRGB(50, 52, 32) }
local stoneBefore = {}
for material, color in STONE do
	stoneBefore[material] = terrain:GetMaterialColor(material)
	terrain:SetMaterialColor(material, color)
end
api.onStop(function()
	workspace:SetAttribute("CaveReady", nil)
	for material, color in stoneBefore do
		terrain:SetMaterialColor(material, color)
	end
end)
-- Порода меняется пятнами и слоями; у выхода стены зарастают
local function stone(x, y, z)
	if z < -66 and math.noise(x / 9, y / 9, z / 9 + 5) > 0.05 then
		return grass
	end
	local vein = math.noise(x / 22, y / 8, z / 22 + 40)
	return if vein > 0.16 then Enum.Material.Slate elseif vein < -0.2 then Enum.Material.Basalt else rock
end
-- Что лежит на поверхности: в чаще опавшая листва и земля, у воды грязь, на кручах и вершинах скала
local mud, leaves = Enum.Material.Mud, Enum.Material.LeafyGrass
local function cover(x, z, high, slope)
	local spot = math.noise(x / 26, 8, z / 26)
	if fields() then
		return grass -- на полях сплошная трава
	elseif valley() then
		local road = Land.road(x, z) + spot * 5
		if high < Land.WATER + 1.5 + spot * 3 then
			return mud
		elseif road < 5 then
			return if spot > 0.15 then mud else soil
		elseif slope > 1.3 + spot * 0.5 then
			return if spot > 0 then Enum.Material.Slate else rock
		elseif Land.clear(x, z) > 4 and spot > 0.2 then
			return leaves
		end
		return grass
	end
	if high < Land.WATER + 1.5 + spot * 3 then
		return mud
	elseif slope > 1.15 + spot * 0.5 or high > 175 + spot * 50 then
		return if spot > 0.1 then Enum.Material.Slate else rock
	elseif spot > 0.12 and Land.forest(x, z) > 0.5 then
		return if spot > 0.36 then soil else leaves
	end
	return grass
end
local function ground(x, z)
	local spot = math.noise(x / 11, 3, z / 11)
	return if spot > 0.25 then rock elseif spot < -0.25 then Enum.Material.Mud else soil
end
local top = 0

local function build(cx, cz)
	if rooms() then
		bottoms[Vector3.new(cx, 0, cz)] = 0
		terrain:FillBlock(CFrame.new(cx + SIDE / 2, (GROUND + 6) / 2, cz + SIDE / 2), Vector3.new(SIDE, GROUND + 6, SIDE), Enum.Material.Sand)
		return
	end
	local heights, low, high = {}, math.huge, 0
	for i = 1, CHUNK do
		heights[i] = {}
		for k = 1, CHUNK do
			local h = heightAt(cx + (i - 0.5) * CELL, cz + (k - 0.5) * CELL)
			heights[i][k] = h
			low, high = math.min(low, h), math.max(high, h)
		end
	end
	top = math.max(top, high)
	local covers = {}
	for i = 1, CHUNK do
		covers[i] = {}
		for k = 1, CHUNK do
			local h = heights[i][k]
			local a, b = heights[if i < CHUNK then i + 1 else i - 1][k], heights[i][if k < CHUNK then k + 1 else k - 1]
			covers[i][k] = cover(cx + (i - 0.5) * CELL, cz + (k - 0.5) * CELL, h, math.sqrt((a - h) ^ 2 + (b - h) ^ 2) / CELL)
		end
	end
	local open = fields()
	local wet = low < Land.WATER and not open
	deepen(cx, cz, SHALLOW)
	local caved = not open and not valley() and math.abs(cx + SIDE / 2) <= SIDE and math.abs(cz + SIDE / 2) <= SIDE
	local first = if caved then 0 else math.floor(low / CELL) - 2 -- ниже этого слоя сплошная земля; запас, чтобы она не проступала сквозь траву в низинах
	local layers = math.ceil(math.max(high, if wet then Land.WATER else high) / CELL) + 1 - first
	if first > 0 then
		terrain:FillBlock(CFrame.new(cx + SIDE / 2, first * CELL / 2, cz + SIDE / 2), Vector3.new(SIDE, first * CELL, SIDE), soil)
	end
	local materials, amounts, waters = table.create(CHUNK), table.create(CHUNK), table.create(CHUNK)
	for i = 1, CHUNK do
		local x = cx + (i - 0.5) * CELL
		materials[i], amounts[i], waters[i] = table.create(layers), table.create(layers), table.create(layers)
		for j = 1, layers do
			local bottom = (first + j - 1) * CELL
			local material, amount, water = table.create(CHUNK), table.create(CHUNK), nil
			for k = 1, CHUNK do
				local fill, kind = math.clamp((heights[i][k] - bottom) / CELL, 0, 1), if heights[i][k] - bottom > 9 then soil else covers[i][k]
				local z = cz + (k - 0.5) * CELL
				if caved and fill > 0 and x * x + z * z < CAVE * CAVE then
					local floor = math.clamp((GROUND - bottom) / CELL, 0, 1)
					local wall = hollow(x, math.max(bottom + CELL / 2, GROUND + 4), z)
					fill = math.min(fill, math.max(floor, math.clamp(wall / CELL + 0.5, 0, 1)))
					if wall < 1 and floor > 0 then
						kind = ground(x, z)
					elseif wall < 8 then
						kind = stone(x, bottom, z)
					end
				end
				amount[k], material[k] = fill, if fill > 0 then kind else air
			end
			if wet then
				water = table.create(CHUNK)
				local level = math.clamp((Land.WATER - bottom) / CELL, 0, 1)
				for k = 1, CHUNK do
					water[k] = if amount[k] < 1 and heights[i][k] < Land.WATER then level else 0
				end
			end
			materials[i][j], amounts[i][j], waters[i][j] = material, amount, water
		end
	end
	local region = Region3.new(Vector3.new(cx, first * CELL, cz), Vector3.new(cx + SIDE, (first + layers) * CELL, cz + SIDE))
	if wet then
		terrain:WriteVoxelChannels(region, CELL, { SolidMaterial = materials, SolidOccupancy = amounts, LiquidOccupancy = waters })
	else
		terrain:WriteVoxels(region, CELL, materials, amounts)
	end
end

-- От середины к краям, чтобы место появления было готово первым
local order = {}
for cx = -HALF, HALF - 1, SIDE do
	for cz = -HALF, HALF - 1, SIDE do
		table.insert(order, Vector2.new(cx, cz))
	end
end
table.sort(order, function(a, b)
	return (a + Vector2.one * SIDE / 2).Magnitude < (b + Vector2.one * SIDE / 2).Magnitude
end)

-- Сброс карты: заново строятся только куски, где копали или взрывали; рельеф не стирается, и никто не падает
local ServerStorage = game:GetService("ServerStorage")
local dirty = {}
local function spoil(at, wide)
	for _, x in { -wide, wide } do
		for _, z in { -wide, wide } do
			local cx, cz = piece(at.X + x, at.Z + z)
			dirty[Vector3.new(cx, 0, cz)] = true
		end
	end
end
local function watchZones(zones)
	api.connect(zones.ChildAdded, function(zone)
		spoil(zone:GetAttribute("At"), zone:GetAttribute("Wide") + 4)
	end)
end
if ServerStorage:FindFirstChild("DigZones") then
	watchZones(ServerStorage.DigZones)
else
	api.connect(ServerStorage.ChildAdded, function(item)
		if item.Name == "DigZones" then
			watchZones(item)
		end
	end)
end
local function reset()
	local count, slice = 0, os.clock()
	local broken = dirty
	dirty = {}
	local zones = ServerStorage:FindFirstChild("DigZones")
	if zones then
		zones:ClearAllChildren()
	end
	for corner in broken do
		local goal = bottoms[corner]
		if goal then
			bottoms[corner] = nil
			deepen(corner.X, corner.Z, goal)
			build(corner.X, corner.Z)
			count += 1
			if os.clock() - slice > 0.015 then
				task.wait()
				slice = os.clock()
			end
		end
	end
	return count
end
local ready, asked, busy = false, 0, false
api.onInput(function(player, kind, value)
	if player.UserId ~= game.CreatorId or kind ~= "button" or value ~= "MapReset" or busy or not ready then
		return
	end
	if os.clock() - asked > 4 then -- случайное касание ничего не стирает: нужно нажать дважды
		local mark = os.clock()
		asked = mark
		workspace:SetAttribute("MapReset", "Точно? Нажмите ещё раз")
		task.wait(4)
		if asked == mark then
			workspace:SetAttribute("MapReset", nil)
		end
		return
	end
	asked, busy = 0, true
	workspace:SetAttribute("MapReset", "Восстанавливаю…")
	local ok, count = pcall(reset)
	workspace:SetAttribute("MapReset", if not ok then "Не получилось" elseif count > 0 then "Карта целая" else "Повреждений нет")
	task.wait(2.5)
	workspace:SetAttribute("MapReset", nil)
	busy = false
end)
api.onStop(function()
	workspace:SetAttribute("MapReset", nil)
end)

-- Взрывы роют ямы, но стены и пол пещеры остаются целыми
api.connect(workspace.DescendantAdded, function(item)
	if not item:IsA("Explosion") then
		return
	end
	local kind = item.ExplosionType
	local function check()
		local at = item.Position
		local near = hollow(at.X, math.max(at.Y, GROUND + 4), at.Z)
		local cave = not valley() and at.X ^ 2 + at.Z ^ 2 < (CAVE + 20) ^ 2 and at.Y > GROUND - 20 - item.BlastRadius and near < item.BlastRadius + 8
		item.ExplosionType = if cave then Enum.ExplosionType.NoCraters else kind
	end
	check()
	task.defer(function()
		check()
		digging(item.Position, AHEAD + item.BlastRadius)
		if item.ExplosionType == Enum.ExplosionType.Craters then
			spoil(item.Position, item.BlastRadius + 4)
		end
	end) -- место взрыва могут назначить строчкой позже
end)

-- Страховка: кто застрял в толще земли (например, телефон ещё не загрузил рельеф) или провалился под дно, того
-- поднимаем наверх, а с края карты возвращаем. В вырытых ямах быть можно.
local function solid(point)
	local cell = Vector3.new(point.X // 4, point.Y // 4, point.Z // 4) * 4
	local material, amount = terrain:ReadVoxels(Region3.new(cell, cell + Vector3.new(4, 8, 4)), 4)
	return material[1][1][1] ~= Enum.Material.Water and amount[1][1][1] > 0.95 and amount[1][2][1] > 0.95
end
local settled = false -- какая карта стоит, уже решено: до этого границ нет
api.spawn(function()
	while true do
		for _, player in if settled then Players:GetPlayers() else {} do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and humanoid and root:IsDescendantOf(workspace) and root.AssemblyRootPart == root then
				local at = root.Position
				local open = fields()
				local edge = if open then FOREVER elseif valley() then Land.VALLEY - 60 else HALF - 20
				local x, z = math.clamp(at.X, -edge, edge), math.clamp(at.Z, -edge, edge)
				digging(at, AHEAD)
				local cx, cz = piece(x, z)
				local floor = bottoms[Vector3.new(cx, 0, cz)]
				local buried = floor and at.Y < floor or open and not floor and at.Y < heightAt(x, z) or at.Y < 400 and solid(at)
				if buried or x ~= at.X or z ~= at.Z then
					local cave = not valley() and x * x + z * z < CAVE * CAVE and hollow(x, GROUND + 4, z) < 0
					local feet = at.Y - root.Size.Y / 2 - humanoid.HipHeight
					root.AssemblyLinearVelocity = Vector3.zero
					local lift = if buried then (if cave then GROUND else heightAt(x, z)) + 6 - feet else 0
					character:PivotTo(root.CFrame + Vector3.new(x - at.X, lift, z - at.Z))
				end
			end
		end
		task.wait(1)
	end
end)

local dug = game:GetService("ServerStorage"):FindFirstChild("DigZones")
if dug then -- земля снова целая
	dug:ClearAllChildren()
end
local stage = 0 -- растёт при каждой смене карты: прежняя стройка останавливается
local function forest()
	local mine, began, slice = stage, os.clock(), os.clock()
	top = 0
	for index, corner in order do
		build(corner.X, corner.Y)
		if index == 4 then
			workspace:SetAttribute("CaveReady", workspace:GetAttribute("CaveReady") or os.clock()) -- пещеру можно обставлять (cave.luau)
			workspace:SetAttribute("MapAt", os.clock()) -- и переносить на карту игроков
		end
		if os.clock() - slice > 0.015 then
			task.wait()
			if stage ~= mine then
				return 0
			end
			slice = os.clock()
		end
	end
	return os.clock() - began
end

-- Поля
local AROUND = 6 -- на сколько кусков во все стороны от игрока стоит земля
local plates = {}
-- Кто мчится быстрее RUSH, под тем подробная земля строиться не успевает: вперёд по пути кладём грубую, плитами. Когда он
-- замедлится, на её место встаёт обычная
local RUSH = 1200
local rough = {} -- кусок -> когда положен
local function coarse(key, tile) -- без толщи внизу: чем меньше земли, тем легче телефону
	bottoms[key] = 0
	for x = 0, SIDE - 1, tile do
		for z = 0, SIDE - 1, tile do
			local high = math.huge
			for dx = 0, tile, tile do
				for dz = 0, tile, tile do
					high = math.min(high, heightAt(key.X + x + dx, key.Z + z + dz))
				end
			end
			terrain:FillBlock(CFrame.new(key.X + x + tile / 2, high - 8, key.Z + z + tile / 2), Vector3.new(tile, 16, tile), grass)
		end
	end
	rough[key] = os.clock()
end
local function rush() -- возвращает, мчится ли кто-нибудь
	local any, started = false, os.clock()
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local way = if root then root.AssemblyLinearVelocity * Vector3.new(1, 0, 1) else Vector3.zero
		if way.Magnitude > RUSH then
			any = true
			local side = way.Unit:Cross(Vector3.yAxis) * SIDE
			for far = 0, way.Magnitude * 0.7, SIDE * 0.8 do
				for lane = -1, 1 do
					local at = root.Position + way.Unit * far + side * lane
					local key = Vector3.new(at.X // SIDE * SIDE, 0, at.Z // SIDE * SIDE)
					if not bottoms[key] and math.abs(key.X) <= FOREVER and math.abs(key.Z) <= FOREVER then
						coarse(key, if way.Magnitude > 4000 then SIDE else SIDE / 4)
						if os.clock() - started > 0.008 then
							return true
						end
					end
				end
			end
		end
	end
	return any
end
local function lay(key)
	rough[key] = nil
	build(key.X, key.Z)
	if rooms() then
		return
	end
	plates[key] = slab(Vector3.new(SIDE, THIN, SIDE), Vector3.new(key.X + SIDE / 2, BOTTOM - THIN / 2, key.Z + SIDE / 2), meadowShell)
end
local function lift(key)
	local low = bottoms[key]
	terrain:FillBlock(CFrame.new(key.X + SIDE / 2, (low + 128) / 2, key.Z + SIDE / 2), Vector3.new(SIDE, 128 - low, SIDE), air)
	bottoms[key], dirty[key], rough[key] = nil, nil, nil
	if plates[key] then
		plates[key]:Destroy()
		plates[key] = nil
	end
	local zones = ServerStorage:FindFirstChild("DigZones")
	for _, zone in if zones then zones:GetChildren() else {} do
		local at = zone:GetAttribute("At")
		if at and at.X // SIDE * SIDE == key.X and at.Z // SIDE * SIDE == key.Z then
			zone:Destroy() -- вернётся сюда кто-нибудь - земля будет целая
		end
	end
end
local function centers() -- { место, радиус в кусках }: начало карты, игроки и то, куда они летят
	local list = { { Vector3.zero, 1 } }
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local way = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			table.insert(list, { root.Position, if way.Magnitude > RUSH then 0 else AROUND })
			if way.Magnitude > 60 and way.Magnitude <= RUSH then
				table.insert(list, { root.Position + way * 3, 2 })
			end
		end
	end
	return list
end
local function away(key, list, spare) -- во сколько раз кусок дальше, чем нужно: до 1 - нужен
	local least = math.huge
	for _, info in list do
		local gap = (Vector3.new(key.X + SIDE / 2, 0, key.Z + SIDE / 2) - info[1] * Vector3.new(1, 0, 1)).Magnitude / SIDE
		least = math.min(least, gap / (info[2] + 0.5 + spare))
	end
	return least
end
local function roam()
	local mine = stage
	while stage == mine do
		local list, missing, seen = centers(), {}, {}
		for _, info in list do
			local cx, cz = info[1].X // SIDE * SIDE, info[1].Z // SIDE * SIDE
			for x = -info[2], info[2] do
				for z = -info[2], info[2] do
					local key = Vector3.new(cx + x * SIDE, 0, cz + z * SIDE)
					if not seen[key] and (not bottoms[key] or rough[key]) and math.abs(key.X) <= FOREVER + SIDE and math.abs(key.Z) <= FOREVER + SIDE then
						seen[key] = true
						local far = away(key, list, 0)
						if far <= 1 then
							table.insert(missing, { key = key, far = far })
						end
					end
				end
			end
		end
		table.sort(missing, function(a, b)
			return a.far < b.far
		end)
		local started = os.clock()
		for _, item in missing do -- по куску за кадр; раз в полсекунды смотрим заново, куда все ушли
			lay(item.key)
			task.wait()
			if stage ~= mine then
				return
			elseif os.clock() - started > 0.5 then
				break
			end
		end
		local rushing = rush()
		if #missing == 0 or rushing then
			local slice = os.clock()
			for key in table.clone(bottoms) do
				if away(key, list, 2) > 1 and os.clock() - (rough[key] or 0) > 3 then
					lift(key)
					if os.clock() - slice > 0.005 then
						task.wait()
						if stage ~= mine then
							return
						elseif rushing then
							break
						end
						slice = os.clock()
					end
				end
			end
			task.wait(if rushing then 0 else 0.25)
		end
	end
end

-- Чего на полях нет: пещера и постройки в лесу ждут вне мира
local aside = Instance.new("Folder")
aside.Name = "ForestAside"
aside.Parent = ServerStorage
local FOREST = { CaveDecor = true, CaveInterior = true, CaveGate = true, Campfire = true }
local function tidy(item)
	if (fields() or valley()) and item.Parent == workspace and (FOREST[item.Name] or item:GetAttribute("Forest")) then
		item.Parent = aside
	end
end
local function unpack()
	for _, item in aside:GetChildren() do
		item.Parent = workspace
	end
end
api.onStop(function()
	stage += 1
	unpack()
	aside:Destroy()
end)
api.connect(workspace.ChildAdded, function(item)
	task.defer(tidy, item) -- остальные части игры запускаются позже карты
end)

-- «Мглистый лог»: все куски сразу, от лагеря к горам
local function lowland()
	local mine, began, slice, count = stage, os.clock(), os.clock(), 0
	for _, corner in order do
		if corner.X >= -Land.VALLEY and corner.X < Land.VALLEY and corner.Y >= -Land.VALLEY and corner.Y < Land.VALLEY then
			lay(Vector3.new(corner.X, 0, corner.Y))
			count += 1
			if count == 4 then
				workspace:SetAttribute("MapAt", os.clock())
			end
			if os.clock() - slice > 0.015 then
				task.wait()
				if stage ~= mine then
					return 0
				end
				slice = os.clock()
			end
		end
	end
	workspace:SetAttribute("ValleyReady", os.clock()) -- можно ставить постройки (valley.luau)
	return os.clock() - began
end
local function show(kind, seed)
	stage += 1
	terrain:Clear()
	table.clear(bottoms)
	table.clear(dirty)
	table.clear(plates)
	table.clear(rough)
	meadowShell:ClearAllChildren()
	local zones = ServerStorage:FindFirstChild("DigZones")
	if zones then
		zones:ClearAllChildren()
	end
	local open = kind == "fields" and Land.fields ~= nil or kind == "rooms" and Land.rooms ~= nil
	workspace:SetAttribute("MapSeed", if open then seed else nil)
	local low = kind == "valley" and Land.valley ~= nil
	workspace:SetAttribute("ValleyReady", nil)
	workspace:SetAttribute("Map", if open or low then kind else nil)
	if Land.refresh then
		Land.refresh()
	end
	settled = true
	terrain:SetMaterialColor(Enum.Material.Grass, if open then Color3.fromRGB(98, 160, 56) else Color3.fromRGB(38, 54, 28)) -- поля яркие, лес тёмный
	shell.Parent, meadowShell.Parent = if open or low then nil else workspace, if open or low then workspace else nil
	if low then
		for _, item in workspace:GetChildren() do
			tidy(item)
		end
		spawn.Position = Vector3.new(0, heightAt(0, 0) + 1 - spawn.Size.Y / 2, 0)
		return lowland()
	end
	if open then
		for _, item in workspace:GetChildren() do
			tidy(item)
		end
		for _, x in { -SIDE, 0 } do
			for _, z in { -SIDE, 0 } do
				lay(Vector3.new(x, 0, z))
			end
		end
		spawn.Position = Vector3.new(0, heightAt(0, 0) + 1 - spawn.Size.Y / 2, 0)
		workspace:SetAttribute("MapAt", os.clock())
		api.spawn(roam)
		return 0
	end
	unpack()
	spawn.Position = Vector3.new(0, GROUND + 2 - spawn.Size.Y / 2, 0)
	return forest()
end

-- Какую карту владелец оставил в прошлый раз
local memory = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local chosen
for attempt = 1, 4 do
	local ok, last = pcall(memory.GetAsync, memory, "map")
	if ok then
		chosen = type(last) == "table" and last or nil
		break
	end
	task.wait(attempt)
end
-- Смена без перезапуска, для правок из чата: MapAsk = "fields 123" или "forest"
api.connect(workspace:GetAttributeChangedSignal("MapAsk"), function()
	local ask = workspace:GetAttribute("MapAsk")
	if not ask then
		return
	end
	while busy do -- идёт сброс карты
		task.wait(0.1)
	end
	workspace:SetAttribute("MapAsk", nil)
	local kind, seed = ask:match("^(%a+) ?(%d*)$")
	workspace:SetAttribute("MapBusy", true)
	local ok, problem = pcall(show, kind, tonumber(seed) or 1)
	if not ok then
		warn("[Живое] карта:", problem)
	end
	workspace:SetAttribute("MapBusy", nil)
	ready = true
end)
api.onStop(function()
	workspace:SetAttribute("MapBusy", nil)
	workspace:SetAttribute("MapAt", nil)
	workspace:SetAttribute("ValleyReady", nil)
end)
local took = show(if chosen then chosen.kind else "forest", if chosen then chosen.seed or 1 else 1)
ready = true
if rooms() then
	return `Бэкрумс, число {workspace:GetAttribute("MapSeed")}`
elseif fields() then
	return `Бесконечные поля, число {workspace:GetAttribute("MapSeed")}`
elseif valley() then
	return `Мглистый лог построен за {math.round(took * 10) / 10} с`
end
return `Карта {HALF * 2} x {HALF * 2}, вглубь {GROUND - BOTTOM}, самый высокий холм {math.round(top - GROUND)}, построена за {math.round(took * 10) / 10} с`
