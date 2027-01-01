-- Бэкрумс: бесконечные жёлтые комнаты. Здесь только расчёт, без деталей: по номеру куска и числу карты он всегда даёт одно и то
-- же, поэтому телефон (src/client/Rooms) и сервер (live/rooms.luau) строят одинаковые стены, ничего не пересылая.
-- Клетки CELL x CELL, клетка 0,0 с серединой в начале карты; стены стоят только по границам клеток, середина всегда свободна.
-- Запертых мест нет: из каждой клетки есть проход к соседней в сторону +X или +Z, и такие пути рано или поздно сходятся.
local Rooms = {}

local CELL, COUNT = 26, 5
Rooms.CELL, Rooms.COUNT = CELL, COUNT
Rooms.SIDE = CELL * COUNT -- сторона куска
Rooms.FLOOR, Rooms.HEIGHT = 16.1, 20 -- верх ковра и высота потолка над ним
local THICK, GAP, DOOR = 1, 11, 15 -- толщина стен, ширина и высота проёма

-- Случайное 0..1 по целым числам; всегда одно и то же
local function roll(x: number, z: number, salt: number): number
	local h = bit32.bxor(bit32.band(x, 0xFFFFF) * 3731 + 17, bit32.band(z, 0xFFFFF) * 1907 + 91, salt * 7919 + 13)
	h = bit32.bxor(h, bit32.rshift(h, 13))
	h = (bit32.band(h, 0xFFFF) * 40503 + bit32.rshift(h, 16) * 2897) % 4294967296
	h = bit32.bxor(h, bit32.rshift(h, 15))
	h = (bit32.band(h, 0xFFFF) * 60493 + bit32.rshift(h, 16) * 1223) % 4294967296
	return bit32.bxor(h, bit32.rshift(h, 11)) % 65536 / 65536
end
Rooms.roll = roll
-- Плавные пятна 0..1 размером wide клеток
local function field(x: number, z: number, wide: number, salt: number): number
	local u, v = x / wide, z / wide
	local i, k = math.floor(u), math.floor(v)
	u, v = u - i, v - k
	u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
	local a, b = roll(i, k, salt), roll(i + 1, k, salt)
	local c, d = roll(i, k + 1, salt), roll(i + 1, k + 1, salt)
	return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v
end

-- Какая здесь местность: зал с колоннами, путаница комнат, длинные коридоры или обычные комнаты
local known: { [number]: string }, asked, whose = {}, 0, 0 -- посчитанное недавно: соседние клетки спрашивают по много раз
local guess: (number, number, number) -> string
local function place(x: number, z: number, seed: number): string
	if asked > 4000 or whose ~= seed then
		known, asked, whose = {}, 0, seed
	end
	local key = (x + 50000) * 131072 + z + 50000
	local kind = known[key]
	if not kind then
		kind = guess(x, z, seed)
		known[key] = kind
		asked += 1
	end
	return kind
end
function guess(x: number, z: number, seed: number): string
	local a, b = field(x, z, 7, seed + 1), field(x, z, 9, seed + 2)
	if math.max(math.abs(x), math.abs(z)) <= 1 then
		return "start"
	elseif a > 0.68 then
		return "hall"
	elseif b > 0.7 then
		return "alongX"
	elseif b < 0.3 then
		return "alongZ"
	elseif a < 0.36 then
		return "maze"
	end
	return "rooms"
end
Rooms.place = place
-- Темнота 0..1 в точке карты: в таких местах лампы не горят
function Rooms.dark(x: number, z: number, seed: number): number
	local far = math.max(math.abs(x), math.abs(z)) / CELL
	local part = math.clamp((field(x / CELL, z / CELL, 11, seed + 3) - 0.66) / 0.1, 0, 1) * math.clamp((far - 3) / 2, 0, 1)
	return part * part * (3 - 2 * part)
end
-- Середина ближайшей клетки
function Rooms.free(x: number, z: number): (number, number)
	return math.round(x / CELL) * CELL, math.round(z / CELL) * CELL
end

-- Доли: стена, проём, полстены, балка под потолком; остальное открыто
local SHARE = {
	hall = { { 0.04, 0.02, 0.05, 0.1 }, { 0.04, 0.02, 0.05, 0.1 } },
	maze = { { 0.58, 0.2, 0.1, 0.04 }, { 0.58, 0.2, 0.1, 0.04 } },
	rooms = { { 0.36, 0.2, 0.14, 0.08 }, { 0.36, 0.2, 0.14, 0.08 } },
	alongX = { { 0.06, 0.06, 0.02, 0.12 }, { 0.76, 0.16, 0.02, 0 } },
	alongZ = { { 0.76, 0.16, 0.02, 0 }, { 0.06, 0.06, 0.02, 0.12 } },
}
-- Граница клетки x, z: way 1 - со стороны +X, 2 - со стороны +Z. Ответ: 0 открыто, 1 стена, 2 проём, 3 полстены, 4 балка
local function edge(x: number, z: number, way: number, seed: number): number
	local kind = place(x, z, seed)
	local other = place(if way == 1 then x + 1 else x, if way == 2 then z + 1 else z, seed)
	if kind == "start" or other == "start" then
		return if kind == other then 0 elseif roll(x, z, seed + 10 + way) < 0.5 then 2 else 0
	end
	local luck, pass = roll(x, z, seed + 20 + way), 0
	local turn = if kind == "alongX" then 0.9 elseif kind == "alongZ" then 0.1 else 0.5
	pass = if roll(x, z, seed + 30) < turn then 1 else 2
	for index, share in SHARE[kind][way] do
		if luck < share then
			return if index == 1 and pass == way then 2 else index -- вместо глухой стены проём: выход есть всегда
		end
		luck -= share
	end
	return 0
end
Rooms.edge = edge

export type Block = { size: Vector3, at: Vector3, kind: string }
export type Lamp = { at: Vector3, state: string }
-- Кусок cx, cz: стены и колонны ("wall"), плинтусы ("trim"), лампы
function Rooms.chunk(cx: number, cz: number, seed: number): ({ Block }, { Lamp })
	local blocks: { Block }, lamps: { Lamp } = {}, {}
	local low, high = Rooms.FLOOR, Rooms.HEIGHT
	local function put(along: number, from: number, to: number, line: number, bottom: number, top: number, trim: boolean)
		local long, middle = to - from, (from + to) / 2
		local function add(thick: number, a: number, b: number, kind: string)
			local y = low + (a + b) / 2
			table.insert(blocks, {
				size = if along == 1 then Vector3.new(long, b - a, thick) else Vector3.new(thick, b - a, long),
				at = if along == 1 then Vector3.new(middle, y, line) else Vector3.new(line, y, middle), kind = kind,
			})
		end
		add(THICK, bottom, top, "wall")
		if trim then
			add(THICK + 0.3, 0, 0.9, "trim")
		end
	end
	-- Вдоль каждой линии соседние куски стены сливаются в одну деталь
	for way = 1, 2 do
		for line = 0, COUNT - 1 do
			local open: number? = nil
			for step = 0, COUNT - 1 do
				local x = cx * COUNT + (if way == 1 then line else step)
				local z = cz * COUNT + (if way == 1 then step else line)
				local kind = edge(x, z, way, seed)
				local wall = ((if way == 1 then x else z) + 0.5) * CELL
				local from = ((if way == 1 then z else x) - 0.5) * CELL
				local axis = if way == 1 then 2 else 1
				local function close(at: number)
					if open and at - open > 0.1 then
						put(axis, open, at, wall, 0, high, true)
					end
					open = nil
				end
				if kind == 1 then
					open = open or from
				elseif kind == 2 then
					local a, b = from + (CELL - GAP) / 2, from + (CELL + GAP) / 2
					open = open or from
					close(a)
					put(axis, a, b, wall, DOOR, high, false)
					open = b
				elseif kind == 3 then
					open = open or from
					close(from + CELL * 0.45)
				else
					close(from)
					if kind == 4 then
						put(axis, from, from + CELL, wall, DOOR + 1.5, high, false)
					end
				end
				if step == COUNT - 1 then
					close(from + CELL)
				end
			end
		end
	end
	for i = 0, COUNT - 1 do
		for k = 0, COUNT - 1 do
			local x, z = cx * COUNT + i, cz * COUNT + k
			-- Угол: что подходит к нему с четырёх сторон
			local function reach(kind: number, far: boolean): boolean
				return kind == 1 or kind == 2 or kind == 3 and not far
			end
			local a, b = reach(edge(x, z, 2, seed), true), reach(edge(x + 1, z, 2, seed), false)
			local c, d = reach(edge(x, z, 1, seed), true), reach(edge(x, z + 1, 1, seed), false)
			local at = Vector3.new((x + 0.5) * CELL, low + high / 2, (z + 0.5) * CELL)
			if (a ~= b) and (c ~= d) then -- две стены сходятся углом
				table.insert(blocks, { size = Vector3.new(THICK + 0.1, high, THICK + 0.1), at = at, kind = "wall" })
			elseif not (a or b or c or d) and roll(x, z, seed + 40) < (if place(x, z, seed) == "hall" then 0.85 else 0.25) and math.max(math.abs(x + 0.5), math.abs(z + 0.5)) > 1 then
				table.insert(blocks, { size = Vector3.new(3, high, 3), at = at, kind = "wall" })
				table.insert(blocks, { size = Vector3.new(3.3, 0.9, 3.3), at = Vector3.new(at.X, low + 0.45, at.Z), kind = "trim" })
			end
			local luck = roll(x, z, seed + 50)
			local gloom = Rooms.dark(x * CELL, z * CELL, seed)
			table.insert(lamps, {
				at = Vector3.new(x * CELL, low + high - 0.1, z * CELL),
				state = if luck < gloom then "off" elseif luck > 0.95 and math.max(math.abs(x), math.abs(z)) > 1 then "blink" elseif luck > 0.87 then "off" else "on",
			})
		end
	end
	return blocks, lamps
end

return Rooms
