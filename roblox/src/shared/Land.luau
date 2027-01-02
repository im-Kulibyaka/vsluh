-- Форма земли: одна на сервер (live/grass.luau строит по ней рельеф) и на телефон (Senses узнаёт, под землёй ли камера).
-- Холмы считаются по шуму с постоянным числом SEED, поэтому карта везде одинаковая.
-- Карт две, какая стоит, видно в атрибуте workspace.Map: пусто - лес с пещерой, "fields" - бесконечные поля без них
-- (какие именно холмы на полях, решает число workspace.MapSeed), "rooms" - бэкрумс: ровный пол под бесконечными комнатами (Rooms).
-- Land.fields() верно для обеих бесконечных карт: ни леса, ни пещеры, ни края; Land.rooms() - только для комнат.
-- Число от 1001 у комнат - не бесконечный лабиринт, а готовая карта номер 1, 2, 3 (live/ready.luau): Land.ready() даёт номер.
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
function Land.refresh()
	local kind = workspace:GetAttribute("Map")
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

function Land.height(x: number, z: number): number
	if maze then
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
	if seed then
		return 0, 0
	end
	return smooth((math.noise(x / 430, z / 430, SEED + 90) + 0.3) / 0.22), math.noise(x / 600, z / 600, SEED + 110) + 0.14
end

-- Расстояние до пустоты пещеры: меньше нуля внутри. Зал и ход в сторону -Z, высотой под монстра.
function Land.hollow(x: number, y: number, z: number): number
	if seed then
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
