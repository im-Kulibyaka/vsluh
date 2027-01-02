-- Форма земли: одна на сервер (live/grass.luau строит по ней рельеф) и на телефон (Senses узнаёт, под землёй ли камера).
-- Холмы считаются по шуму с постоянным числом SEED, поэтому карта везде одинаковая.
-- Карт две, какая стоит, видно в атрибуте workspace.Map: пусто - лес с пещерой, "fields" - бесконечные поля без них
-- (какие именно холмы на полях, решает число workspace.MapSeed), "rooms" - бэкрумс: ровный пол под бесконечными комнатами (Rooms).
-- Land.fields() верно для обеих бесконечных карт: ни леса, ни пещеры, ни края; Land.rooms() - только для комнат.
-- Число от 1001 у комнат - не бесконечный лабиринт, а готовая карта номер 1, 2, 3 (live/ready.luau): Land.ready() даёт номер.
-- "valley" - «Мглистый лог»: своя конечная карта ночного режима (live/valley.luau), лес на ней есть, пещеры нет. Land.valley()
-- От 2001 - бесконечный лабиринт из частей карты Kane Pixels (Rooms.kane узнаёт его по большому числу).
local Land = {}

local SEED, HEIGHT = 41.7, 92
Land.GROUND = 8 -- уровень пола пещеры; видимая земля на 2 выше
Land.HALF = 3072 -- половина стороны карты
Land.WATER = 7 -- уровень воды в озёрах и реках
Land.CAVE = 135 -- радиус холма с пещерой
Land.BOTTOM = -1024 -- ниже этой отметки каменный слой и плита с сеткой
local GROUND, CAVE = Land.GROUND, Land.CAVE

function Land.smooth(value: number): number
	value = math.clamp(value, 0, 1)
	return value * value * (3 - 2 * value)
end
local smooth = Land.smooth

local seed: number? = nil -- число полей, пока стоят они
local maze: number? = nil -- число комнат
local whole: number? = nil -- номер готовой карты
local vale = false -- стоит «Мглистый лог»
function Land.refresh()
	local kind = workspace:GetAttribute("Map")
	vale = kind == "valley"
	local chosen = if kind == "fields" or kind == "rooms" then workspace:GetAttribute("MapSeed") else nil
	seed = if type(chosen) == "number" then chosen % 997 + 0.37 else nil
	maze = if kind == "rooms" and type(chosen) == "number" then chosen % 997 * 64 + (if chosen > 2000 then 65536 else 0) else nil
	whole = if maze and chosen > 1000 and chosen <= 2000 then chosen - 1000 else nil
end
function Land.fields(): boolean
	return seed ~= nil
end
function Land.rooms(): number?
	return maze
end
function Land.ready(): number?
	return whole
end
function Land.valley(): boolean
	return vale
end
Land.VALLEY = 1024 -- половина стороны «Мглистого лога»
function Land.half(): number
	return if vale then Land.VALLEY else Land.HALF
end
if typeof(workspace) == "Instance" then
	Land.refresh()
	workspace:GetAttributeChangedSignal("Map"):Connect(Land.refresh)
	workspace:GetAttributeChangedSignal("MapSeed"):Connect(Land.refresh)
end

-- Поля: пологие волны и мелкие кочки, перепад до трёх десятков. Место появления ровное
local LEVEL = GROUND + 6
local function meadow(x: number, z: number, mark: number): number
	local wide = math.noise(x / 610, z / 610, mark + 40.1) * 15
	local hills = smooth((math.noise(x / 210, z / 210, mark) + 0.35) / 0.9) * 17
	local bumps = math.noise(x / 62, z / 62, mark + 80.7) * 3
	return LEVEL + math.max(wide + hills + bumps, -5) * smooth((math.sqrt(x * x + z * z) - 14) / 120)
end

-- «Мглистый лог»: котловина в горах, лес без единой тропы. Ровные площадки { x, z, радиус, высота }
Land.PLACES = {
	glade = { 0, 0, 12, 26 }, -- прогалина, начало карты
	house = { 84, -62, 27, 27 }, -- единственный дом
}
Land.PIT = { 560, -560, 150 } -- затопленный карьер: x, z, радиус
function Land.clear(x: number, z: number): number -- до края ближайшей площадки, меньше нуля - на ней
	local least = math.huge
	for _, spot in Land.PLACES do
		least = math.min(least, math.sqrt((x - spot[1]) ^ 2 + (z - spot[2]) ^ 2) - spot[3])
	end
	return math.min(least, math.sqrt((x - Land.PIT[1]) ^ 2 + (z - Land.PIT[2]) ^ 2) - Land.PIT[3])
end
local function hollowed(x: number, z: number): number
	local hills = smooth((math.noise(x / 260, z / 260, 17.3) + 0.3) / 0.85) * 46
	local bumps = math.noise(x / 46, z / 46, 23.9) * 7
	local peak = smooth(1 - math.sqrt((x + 540) ^ 2 + (z + 500) ^ 2) / 420) * 92 -- гора метеостанции
	local ridge = smooth(1 - math.abs((x - 470) * 0.35 + (z - 470) * 0.94 - math.noise(x / 120, 5.1, 2.2) * 30) / 90) * 58 * smooth((x - 180) / 150)
	local high = 20 + hills * (1 - smooth(peak / 60)) + peak + ridge + bumps
	local rim = smooth((math.max(math.abs(x), math.abs(z)) - 730 - math.noise(x / 150, z / 150, 6.6) * 90) / 240)
	high += rim * (120 + (1 - math.min(math.abs(math.noise(x / 130, z / 130, 8.8)) * 2.4, 1)) * 90)
	local pit = math.sqrt((x - Land.PIT[1]) ^ 2 + (z - Land.PIT[2]) ^ 2) + math.noise(x / 40, z / 40, 4.4) * 22
	if pit < Land.PIT[3] then -- карьер уступами, внизу вода
		local down = (Land.PIT[3] - pit) / 26
		high = math.min(high, 36 - (down // 1 + smooth((down % 1) * 3)) * 13)
	end
	for _, spot in Land.PLACES do
		local near = 1 - smooth((math.sqrt((x - spot[1]) ^ 2 + (z - spot[2]) ^ 2) - spot[3]) / 60)
		high += (spot[4] - high) * near
	end
	return math.max(high, -14)
end

function Land.height(x: number, z: number): number
	if vale then
		return hollowed(x, z)
	elseif maze then
		return LEVEL -- видимый пол на 2 выше, как и везде
	elseif seed then
		return meadow(x, z, seed)
	end
	local far = math.sqrt(x * x + z * z)
	local bumps = (math.noise(x / 75, z / 75, SEED + 9) + 0.5) * 4
	if far < CAVE then
		return GROUND + smooth((1 - far / CAVE) * 1.15) * 56 + bumps * smooth(1 - math.abs(far / CAVE - 0.5) * 2)
	end
	local hills = smooth((math.noise(x / 400, z / 400, SEED) + 0.12) / 0.7) * HEIGHT
	local high = GROUND + (hills + bumps) * smooth((far - CAVE) / 200)
	-- Дальше от пещеры местность разнообразнее: горы с гребнями, озёра и речные каньоны
	local out = smooth((far - 600) / 450)
	if out > 0 then
		local range = smooth((math.noise(x / 850, z / 850, SEED + 20) - 0.06) / 0.34)
		if range > 0 then
			local ridge = 1 - math.min(math.abs(math.noise(x / 270, z / 270, SEED + 31)) * 2.4, 1)
			local rough = math.noise(x / 48, z / 48, SEED + 38) * 16
			high += out * range * (30 + ridge * ridge * 190 + rough)
		end
		local lake = smooth((-math.noise(x / 520, z / 520, SEED + 50) - 0.29) / 0.14) * (1 - range)
		high += (GROUND - 15 - high) * lake * out
		local river = smooth((0.052 - math.abs(math.noise(x / 640, z / 640, SEED + 70))) / 0.036)
		high += (math.min(high, GROUND - 9) - high) * river * out
	end
	return high
end

-- Густота леса: 0 поляна .. 1 чаща; второе число: больше 0 - хвойный, меньше - лиственный
function Land.forest(x: number, z: number): (number, number)
	if vale then
		return smooth((math.noise(x / 190, z / 190, 61.2) + 0.5) / 0.35), math.noise(x / 330, z / 330, 71.5) + 0.2
	elseif seed then
		return 0, 0
	end
	return smooth((math.noise(x / 430, z / 430, SEED + 90) + 0.3) / 0.22), math.noise(x / 600, z / 600, SEED + 110) + 0.14
end

-- Где в клетке леса растёт дерево; одно и то же на сервере и на всех телефонах
local SEEDS = { 11, 29 }
Land.STEPS = Vector2.new(50, 24) -- клетки «Мглистого лога»: деревья и подлесок
function Land.seat(layer: number, cx: number, cz: number, step: number): (Random, number, number)
	local dice = Random.new((cx * 73856093 + cz * 19349663 + SEEDS[layer] * 83492791) % 2147483647)
	local x = (cx + 0.5 + dice:NextNumber(-0.33, 0.33)) * step
	return dice, x, (cz + 0.5 + dice:NextNumber(-0.33, 0.33)) * step
end
-- Большие деревья лога: готовые модели, которые взял себе владелец (заготовки собирает live/woods.luau). Порядок важен: по нему и сервер,
-- и телефоны одинаково решают, какое дерево где стоит. scale - во сколько раз крупнее, wide - толщина ствола для монстра,
-- climb - ровный ствол, по которому он лазает, shift - ось ствола в самой модели, sink - посадка в землю
Land.WOODS = {
	fir = {
		{ pack = 130515502281374, name = "Ponderosa 6", scale = 3.2, wide = 2, climb = true },
		{ pack = 130515502281374, name = "Ponderosa 4", scale = 3.5, wide = 2.9, climb = true, shift = Vector2.new(0.4, 0.1) },
		{ pack = 130515502281374, name = "Ponderosa 5", scale = 3.7, wide = 2, climb = true },
		{ pack = 130515502281374, name = "Ponderosa 9", scale = 3.4, wide = 2.7, climb = true },
		{ pack = 130515502281374, name = "Ponderosa 12", scale = 3.9, wide = 1.8, climb = true, shift = Vector2.new(0.1, -0.2) },
		{ pack = 130515502281374, name = "Ponderosa 1", scale = 4, wide = 2, climb = true },
	},
	oak = { { mesh = 1805940800, skin = 1805428183, scale = 1.15, wide = 3.6, shift = Vector2.new(3, 3.7) }, { mesh = 1805940800, skin = 1805428183, scale = 1.45, wide = 4.4, shift = Vector2.new(3, 3.7) } },
	dead = { { pack = 15113312104, trunk = 14, scale = 1.7, wide = 3.2 }, { pack = 15113312104, trunk = 16.7, scale = 1.7, wide = 3.6 }, { pack = 15113312104, trunk = 22.3, scale = 1.5, wide = 3.8 }, { pack = 15113312104, trunk = 27.2, scale = 1.3, wide = 4.6 } },
}
-- «Мглистый лог»: лес стоит стеной, под ним сплошной подлесок; свободны только прогалина, двор дома и карьер
function Land.sow(dice: Random, layer: number, x: number, z: number): (string?, number)
	local open, high = Land.clear(x, z), Land.height(x, z)
	local slope = math.max(math.abs(Land.height(x + 4, z) - high), math.abs(Land.height(x, z + 4) - high)) / 4
	local thick, kind = Land.forest(x, z)
	local luck, sort = dice:NextNumber(), dice:NextNumber()
	if high < Land.WATER + 0.8 or open < 3 then
		return nil, high
	elseif layer == 1 then
		if open < 9 or slope > 1 then
			return if slope > 1 and luck < 0.35 then "stone" else nil, high
		elseif luck > 0.6 + thick * 0.4 then
			return nil, high
		end
		local bare = kind + (sort - 0.5) * 0.9 -- где-то бор, где-то мёртвый лес
		return if bare > -0.02 then "fir" elseif bare > -0.24 then "oak" else "dead", high
	elseif slope > 1.3 then
		return nil, high
	end
	return if sort < 0.5 then "bush" elseif sort < 0.74 then "fern" elseif sort < 0.82 then "young" elseif sort < 0.87 then "low" elseif sort < 0.95 then "log" elseif sort < 0.98 then "stone" else "flower", high
end
-- Большие деревья лога списком: монстр за ними прячется и по ним лазает (live/mglets.luau)
function Land.trees(): { { at: Vector3, wide: number, climb: boolean } }
	local list, step = {}, Land.STEPS.X
	local wide = math.ceil(Land.VALLEY / step)
	for cx = -wide, wide - 1 do
		for cz = -wide, wide - 1 do
			local dice, x, z = Land.seat(1, cx, cz, step)
			if math.abs(x) < Land.VALLEY - 30 and math.abs(z) < Land.VALLEY - 30 then
				local kind, high = Land.sow(dice, 1, x, z)
				local sorts = kind and Land.WOODS[kind]
				if sorts then
					local sort = sorts[dice:NextInteger(1, #sorts)] -- тем же броском модель выбирает Woods.client
					table.insert(list, { at = Vector3.new(x, high, z), wide = sort.wide, climb = sort.climb == true })
				end
			end
		end
	end
	return list
end
-- Кусты вокруг места: в них он устраивает засады
function Land.bushes(at: Vector3, far: number): { Vector3 }
	local list, step = {}, Land.STEPS.Y
	for cx = (at.X - far) // step, (at.X + far) // step do
		for cz = (at.Z - far) // step, (at.Z + far) // step do
			local dice, x, z = Land.seat(2, cx, cz, step)
			local kind, high = Land.sow(dice, 2, x, z)
			if kind == "bush" or kind == "low" then
				table.insert(list, Vector3.new(x, high, z))
			end
		end
	end
	return list
end

-- Расстояние до пустоты пещеры: меньше нуля внутри. Зал и ход в сторону -Z, высотой под монстра.
function Land.hollow(x: number, y: number, z: number): number
	if seed or vale then
		return 1000 -- пещеры нет
	end
	local up = y - GROUND
	local hall = (math.sqrt((x / 36) ^ 2 + ((up - 4) / 27) ^ 2 + (z / 36) ^ 2) - 1) * 27
	local tunnel = math.huge
	if z < -10 then
		tunnel = (math.sqrt((x / 14) ^ 2 + ((up - 4) / 20) ^ 2) - 1) * 14
	end
	return math.min(hall, tunnel) + math.noise(x / 13, y / 13, z / 13) * 5
end

-- 0 на поверхности и в пещере .. 1 под землёй
function Land.deep(point: Vector3): number
	if maze then
		return 0
	end
	local under = smooth((Land.height(point.X, point.Z) - 2 - point.Y) / 8)
	if under > 0 and point.X ^ 2 + point.Z ^ 2 < CAVE ^ 2 and point.Y > GROUND - 6 then
		under *= smooth((Land.hollow(point.X, math.max(point.Y, GROUND + 4), point.Z) - 4) / 6)
	end
	return under
end

-- Сила рассеивания тумана фонарём по ползунку 0..100: 0 - нет, 50 - обычная (1), 100 - втрое
function Land.lamp(slider: any): number
	return (math.clamp(tonumber(slider) or 50, 0, 100) / 50) ^ 1.585
end

-- Яркость ламп лабиринта Kane Pixels по ползунку: 0 - погашены, 1 - обычная, 2 - самая яркая. На других картах всегда 1
function Land.glow(): number
	if maze and maze >= 65536 then
		return math.clamp(tonumber(workspace:GetAttribute("KaneLight")) or 50, 0, 100) / 50
	end
	return 1
end

return Land
