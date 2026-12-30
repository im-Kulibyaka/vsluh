-- Земля: 4096 x 4096, холмы под травой и пещера на месте появления (костёр в ней ставит cave.luau).
-- Стебельки включены в файле игры (Terrain.Decoration), их качает ветер.
-- Холмы считаются по шуму с постоянным числом SEED, поэтому на каждом сервере карта одинаковая.
local api = ...
local Players = game:GetService("Players")
local terrain = workspace.Terrain
local base, spawn = workspace.Baseplate, workspace.SpawnLocation
local before = { base = base.Position, color = terrain:GetMaterialColor(Enum.Material.Grass), wind = workspace.GlobalWind, look = spawn.Transparency, place = spawn.Position }
local SEED, HEIGHT, HALF = 41.7, 92, 2048
local GROUND = before.base.Y + base.Size.Y / 2 -- верх плиты; видимая земля на 2 выше
local CAVE = 135 -- радиус холма с пещерой

api.onStop(function()
	terrain:Clear()
	base.Position = before.base
	spawn.Transparency, spawn.Position = before.look, before.place
	terrain:SetMaterialColor(Enum.Material.Grass, before.color)
	workspace.GlobalWind = before.wind
end)

local function smooth(value)
	value = math.clamp(value, 0, 1)
	return value * value * (3 - 2 * value)
end
local function heightAt(x, z)
	local far = math.sqrt(x * x + z * z)
	local bumps = (math.noise(x / 75, z / 75, SEED + 9) + 0.5) * 4
	if far < CAVE then
		return GROUND + smooth((1 - far / CAVE) * 1.15) * 56 + bumps * smooth(1 - math.abs(far / CAVE - 0.5) * 2)
	end
	local hills = smooth((math.noise(x / 400, z / 400, SEED) + 0.12) / 0.7) * HEIGHT
	return GROUND + (hills + bumps) * smooth((far - CAVE) / 200)
end
-- Расстояние до пустоты пещеры: меньше нуля внутри. Зал и ход в сторону -Z, высотой под монстра.
local function hollow(x, y, z)
	local up = y - GROUND
	local hall = (math.sqrt((x / 36) ^ 2 + ((up - 4) / 27) ^ 2 + (z / 36) ^ 2) - 1) * 27
	local tunnel = math.huge
	if z < -10 then
		tunnel = (math.sqrt((x / 14) ^ 2 + ((up - 4) / 20) ^ 2) - 1) * 14
	end
	return math.min(hall, tunnel) + math.noise(x / 13, y / 13, z / 13) * 5
end

terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(74, 98, 48))
base.Position = before.base - Vector3.new(0, 5, 0) -- плита остаётся опорой под травой
-- Невидимая твёрдая опора вровень с землёй: появившийся игрок стоит, пока телефон загружает карту
spawn.Transparency, spawn.CanCollide = 1, true
spawn.Position = Vector3.new(0, GROUND + 2 - spawn.Size.Y / 2, 0)
workspace.GlobalWind = Vector3.new(9, 0, 5)

local CELL, CHUNK = 4, 64
local SIDE = CELL * CHUNK
local grass, air, rock, soil = Enum.Material.Grass, Enum.Material.Air, Enum.Material.Rock, Enum.Material.Ground
local STONE = { [rock] = Color3.fromRGB(88, 84, 82), [Enum.Material.Slate] = Color3.fromRGB(66, 67, 74), [Enum.Material.Basalt] = Color3.fromRGB(44, 44, 50), [soil] = Color3.fromRGB(84, 70, 56), [Enum.Material.Mud] = Color3.fromRGB(62, 50, 42) }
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
local function ground(x, z)
	local spot = math.noise(x / 11, 3, z / 11)
	return if spot > 0.25 then rock elseif spot < -0.25 then Enum.Material.Mud else soil
end
local top = 0

local function build(cx, cz)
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
	local caved = math.abs(cx + SIDE / 2) <= SIDE and math.abs(cz + SIDE / 2) <= SIDE
	local first = if caved then 0 else math.floor(low / CELL) -- ниже этого слоя сплошная земля
	local layers = math.ceil(high / CELL) + 1 - first
	if first > 0 then
		terrain:FillBlock(CFrame.new(cx + SIDE / 2, first * CELL / 2, cz + SIDE / 2), Vector3.new(SIDE, first * CELL, SIDE), grass)
	end
	local materials, amounts = table.create(CHUNK), table.create(CHUNK)
	for i = 1, CHUNK do
		local x = cx + (i - 0.5) * CELL
		materials[i], amounts[i] = table.create(layers), table.create(layers)
		for j = 1, layers do
			local bottom = (first + j - 1) * CELL
			local material, amount = table.create(CHUNK), table.create(CHUNK)
			for k = 1, CHUNK do
				local fill, kind = math.clamp((heights[i][k] - bottom) / CELL, 0, 1), grass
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
			materials[i][j], amounts[i][j] = material, amount
		end
	end
	terrain:WriteVoxels(
		Region3.new(Vector3.new(cx, first * CELL, cz), Vector3.new(cx + SIDE, (first + layers) * CELL, cz + SIDE)),
		CELL, materials, amounts
	)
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

-- Страховка: кто оказался под землёй (например, телефон ещё не загрузил холмы), того поднимаем наверх,
-- а с края карты возвращаем.
api.spawn(function()
	while true do
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and humanoid then
				local at = root.Position
				local x, z = math.clamp(at.X, 20 - HALF, HALF - 20), math.clamp(at.Z, 20 - HALF, HALF - 20)
				-- Под холмом с пещерой быть можно, поэтому там земля — это пол пещеры
				local ground = if x * x + z * z < CAVE * CAVE then GROUND else heightAt(x, z)
				local feet = at.Y - root.Size.Y / 2 - humanoid.HipHeight
				local buried = feet < ground - 4 and at.Y > GROUND - 200
				if buried or x ~= at.X or z ~= at.Z then
					root.AssemblyLinearVelocity = Vector3.zero
					local lift = if buried then ground + 6 - feet else 0
					character:PivotTo(root.CFrame + Vector3.new(x - at.X, lift, z - at.Z))
				end
			end
		end
		task.wait(1)
	end
end)

local began, slice = os.clock(), os.clock()
for index, corner in order do
	build(corner.X, corner.Y)
	if index == 4 then
		workspace:SetAttribute("CaveReady", os.clock()) -- пещеру можно обставлять (cave.luau)
	end
	if os.clock() - slice > 0.015 then
		task.wait()
		slice = os.clock()
	end
end
return `Карта {HALF * 2} x {HALF * 2}, самый высокий холм {math.round(top - GROUND)}, построена за {math.round((os.clock() - began) * 10) / 10} с`
