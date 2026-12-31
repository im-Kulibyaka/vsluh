-- Форма земли: одна на сервер (live/grass.luau строит по ней рельеф) и на телефон (Senses узнаёт, под землёй ли камера).
-- Холмы считаются по шуму с постоянным числом SEED, поэтому карта везде одинаковая.
local Land = {}

local SEED, HEIGHT = 41.7, 92
Land.GROUND = 8 -- уровень пола пещеры; видимая земля на 2 выше
Land.HALF = 2048 -- половина стороны карты
Land.CAVE = 135 -- радиус холма с пещерой
Land.BOTTOM = -1024 -- ниже этой отметки каменный слой и плита с сеткой
local GROUND, CAVE = Land.GROUND, Land.CAVE

function Land.smooth(value: number): number
	value = math.clamp(value, 0, 1)
	return value * value * (3 - 2 * value)
end
local smooth = Land.smooth

function Land.height(x: number, z: number): number
	local far = math.sqrt(x * x + z * z)
	local bumps = (math.noise(x / 75, z / 75, SEED + 9) + 0.5) * 4
	if far < CAVE then
		return GROUND + smooth((1 - far / CAVE) * 1.15) * 56 + bumps * smooth(1 - math.abs(far / CAVE - 0.5) * 2)
	end
	local hills = smooth((math.noise(x / 400, z / 400, SEED) + 0.12) / 0.7) * HEIGHT
	return GROUND + (hills + bumps) * smooth((far - CAVE) / 200)
end

-- Расстояние до пустоты пещеры: меньше нуля внутри. Зал и ход в сторону -Z, высотой под монстра.
function Land.hollow(x: number, y: number, z: number): number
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
	local under = smooth((Land.height(point.X, point.Z) - 2 - point.Y) / 8)
	if under > 0 and point.X ^ 2 + point.Z ^ 2 < CAVE ^ 2 and point.Y > GROUND - 6 then
		under *= smooth((Land.hollow(point.X, math.max(point.Y, GROUND + 4), point.Z) - 4) / 6)
	end
	return under
end

return Land
