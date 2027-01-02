-- Бэкрумс: бесконечные жёлтые комнаты. Здесь только расчёт, без деталей: по номеру куска и числу карты он всегда даёт одно и то
-- же, поэтому телефон (src/client/Rooms) и сервер (live/rooms.luau) строят одинаковые стены, ничего не пересылая.
-- Клетки CELL x CELL, клетка 0,0 с серединой в начале карты; стены стоят только по границам клеток, середина всегда свободна.
-- В обычных комнатах запертых мест нет: из каждой клетки есть проход к соседней в сторону +X или +Z, и такие пути рано или поздно сходятся.
local Rooms = {}

local CELL, COUNT = 26, 5
Rooms.CELL, Rooms.COUNT = CELL, COUNT
Rooms.SIDE = CELL * COUNT -- сторона куска
Rooms.FLOOR, Rooms.HEIGHT = 16.1, 18 -- верх ковра и высота потолка над ним
local THICK, GAP, DOOR = 1, 11, 13.5 -- толщина стен, ширина и высота проёма
local NICHE = 18 -- длина куска стены с нишей
-- Второй вид, по карте Kane Pixels: только толстые стены с одними обоями и колонны. Ни вещей, ни плинтусов, ни
-- дверных проёмов: проход - это разрыв в стене до потолка
local KANE, HEAVY = 65536, 3 -- с какого числа он начинается, толщина стен
function Rooms.kane(seed: number): boolean
	return seed >= KANE
end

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

-- Лабиринт Kane Pixels собран из кварталов BLOCK x BLOCK клеток. В каждом - извилистое дерево ходов с тупиками, которое обходит все
-- клетки, несколько петель и комнатка с колоннами; между соседними кварталами всегда есть проходы. Значит, дойти можно отовсюду куда
-- угодно, но почти никогда не прямо
local BLOCK = 8
type Warren = { open: { [number]: boolean }, room: { [number]: boolean } } -- ключ: клетка * 2 + сторона (0 - в +X, 1 - в +Z)
local warrens: { [number]: Warren }, built, plan = {}, 0, 0
local function warren(bx: number, bz: number, seed: number): Warren
	if built > 200 or plan ~= seed then
		warrens, built, plan = {}, 0, seed
	end
	local key = (bx + 50000) * 131072 + bz + 50000
	local ready = warrens[key]
	if ready then
		return ready
	end
	local count = 0
	local function luck(): number
		count += 1
		return roll(bx * 29 + count, bz * 31 - count * 7, seed + 200)
	end
	local open: { [number]: boolean }, room: { [number]: boolean } = {}, {}
	local function link(x: number, z: number, way: number) -- way: 1 +X, 2 -X, 3 +Z, 4 -Z
		if way == 1 then
			open[(x * BLOCK + z) * 2] = true
		elseif way == 2 then
			open[((x - 1) * BLOCK + z) * 2] = true
		elseif way == 3 then
			open[(x * BLOCK + z) * 2 + 1] = true
		else
			open[(x * BLOCK + z - 1) * 2 + 1] = true
		end
	end
	-- Ходы: идёт наугад, пока есть непройденные клетки, и старается сворачивать, чтобы не было длинных прямых
	local seen: { [number]: boolean } = {}
	local x, z, last = luck() * BLOCK // 1, luck() * BLOCK // 1, 0
	local trail: { { number } } = { { x, z, 0 } }
	seen[x * BLOCK + z] = true
	while #trail > 0 do
		local top = trail[#trail]
		x, z, last = top[1], top[2], top[3]
		local ways: { number } = {}
		for way = 1, 4 do
			local i, k = x + (if way == 1 then 1 elseif way == 2 then -1 else 0), z + (if way == 3 then 1 elseif way == 4 then -1 else 0)
			if i >= 0 and k >= 0 and i < BLOCK and k < BLOCK and not seen[i * BLOCK + k] then
				table.insert(ways, way)
				if way ~= last then
					table.insert(ways, way)
					table.insert(ways, way)
				end
			end
		end
		if #ways == 0 then
			table.remove(trail)
		else
			local way = ways[1 + luck() * #ways // 1]
			link(x, z, way)
			x += if way == 1 then 1 elseif way == 2 then -1 else 0
			z += if way == 3 then 1 elseif way == 4 then -1 else 0
			seen[x * BLOCK + z] = true
			table.insert(trail, { x, z, way })
		end
	end
	for i = 0, BLOCK - 1 do -- петли: можно ходить по кругу и не заметить
		for k = 0, BLOCK - 1 do
			for side = 0, 1 do
				if (if side == 0 then i else k) < BLOCK - 1 and luck() < 0.045 then
					open[(i * BLOCK + k) * 2 + side] = true
				end
			end
		end
	end
	if luck() < 0.7 then -- комнатка
		local wide, deep = 2 + luck() * 2 // 1, 2 + luck() * 2 // 1
		local left, near = luck() * (BLOCK - wide + 1) // 1, luck() * (BLOCK - deep + 1) // 1
		for i = left, left + wide - 1 do
			for k = near, near + deep - 1 do
				room[i * BLOCK + k] = true
				if i < left + wide - 1 then
					open[(i * BLOCK + k) * 2] = true
				end
				if k < near + deep - 1 then
					open[(i * BLOCK + k) * 2 + 1] = true
				end
			end
		end
	end
	for side = 0, 1 do -- проходы в следующие кварталы: один или два
		for _ = 1, 1 + luck() * 2 // 1 do
			local at = luck() * BLOCK // 1
			open[(if side == 0 then (BLOCK - 1) * BLOCK + at else at * BLOCK + BLOCK - 1) * 2 + side] = true
		end
	end
	local result = { open = open, room = room }
	warrens[key] = result
	built += 1
	return result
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
	if seed >= KANE then
		if x == 0 and z == 0 then
			return "start"
		end
		return if warren(x // BLOCK, z // BLOCK, seed).room[x % BLOCK * BLOCK + z % BLOCK] then "hall" else "maze"
	end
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
-- Какие обои в клетке: 1..4, редко 5 - красные комнаты
function Rooms.skin(x: number, z: number, seed: number): number
	if seed >= KANE then
		return 1
	elseif field(x, z, 8, seed + 4) > 0.84 and math.max(math.abs(x), math.abs(z)) > 4 then
		return 5
	end
	return math.min(1 + field(x, z, 6, seed + 5) * 4.6 // 1, 4)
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
	if seed >= KANE then
		if not warren(x // BLOCK, z // BLOCK, seed).open[(x % BLOCK * BLOCK + z % BLOCK) * 2 + way - 1] then
			return 1
		end
		return if place(x, z, seed) ~= "hall" and roll(x, z, seed + 20 + way) < 0.4 then 3 else 0 -- полстены: проход сбоку, вглубь не видно
	end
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

export type Block = { size: Vector3, at: Vector3, kind: string, skin: number, luck: number }
-- Вещь: у стены ("wall", at - точка на стене у пола, way - куда смотрит), на полу ("floor") или под потолком ("roof"); какая именно, решает luck
export type Prop = { at: Vector3, way: Vector3, kind: string, luck: number }
export type Lamp = { at: Vector3, state: string }
-- Кусок cx, cz: стены ("wall"), стены с нишей ("niche"), колонны ("pillar"), плинтусы ("trim"), лампы и вещи
function Rooms.chunk(cx: number, cz: number, seed: number): ({ Block }, { Lamp }, { Prop })
	local blocks: { Block }, lamps: { Lamp }, props: { Prop } = {}, {}, {}
	local low, high = Rooms.FLOOR, Rooms.HEIGHT
	local kane = seed >= KANE
	local THICK = if kane then HEAVY else THICK
	local function put(along: number, from: number, to: number, line: number, bottom: number, top: number, trim: boolean)
		local long, middle = to - from, (from + to) / 2
		local i, k = math.round((if along == 1 then middle else line) / CELL), math.round((if along == 1 then line else middle) / CELL)
		local skin, luck = Rooms.skin(i, k, seed), roll(i * 2 + along, k, seed + 60)
		local function add(thick: number, a: number, b: number, kind: string)
			local y = low + (a + b) / 2
			table.insert(blocks, {
				size = if along == 1 then Vector3.new(long, b - a, thick) else Vector3.new(thick, b - a, long),
				at = if along == 1 then Vector3.new(middle, y, line) else Vector3.new(line, y, middle), kind = kind, skin = skin, luck = luck,
			})
		end
		add(THICK, bottom, top, if long == NICHE then "niche" else "wall")
		if trim and not kane then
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
				if kane then
					kind = if kind == 2 then 3 elseif kind == 4 then 0 else kind
				end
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
				elseif kind == 3 and not kane and not open and roll(x, z, seed + 70 + way) < 0.45 then
					put(axis, from, from + NICHE, wall, 0, high, false)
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
				return kind == 1 or kind == 2 and not (kane and far) or kind == 3 and not far
			end
			local a, b = reach(edge(x, z, 2, seed), true), reach(edge(x + 1, z, 2, seed), false)
			local c, d = reach(edge(x, z, 1, seed), true), reach(edge(x, z + 1, 1, seed), false)
			local at = Vector3.new((x + 0.5) * CELL, low + high / 2, (z + 0.5) * CELL)
			if (a ~= b) and (c ~= d) then -- две стены сходятся углом
				table.insert(blocks, { size = Vector3.new(THICK + 0.1, high, THICK + 0.1), at = at, kind = "wall", skin = Rooms.skin(x, z, seed), luck = 1 })
			elseif not (a or b or c or d) and roll(x, z, seed + 40) < (if place(x, z, seed) == "hall" then 0.85 else 0.25) and math.max(math.abs(x + 0.5), math.abs(z + 0.5)) > 1 then
				local luck = roll(x, z, seed + 80)
				-- Колонны Kane Pixels вытянуты: первая и третья вдоль Z, вторая и четвёртая вдоль X
				local size = if not kane then Vector3.new(2.9, high, 2.9) elseif luck * 4 // 1 % 2 == 0 then Vector3.new(4.8, high, 10.5) else Vector3.new(10.5, high, 4.8)
				table.insert(blocks, { size = size, at = at, kind = "pillar", skin = Rooms.skin(x, z, seed), luck = luck })
			end
			-- Вещи: у одной из глухих стен клетки, на полу в стороне от середины, под потолком
			local from = Vector3.new(x * CELL, low, z * CELL)
			if not kane and math.max(math.abs(x), math.abs(z)) > 1 then
				local sides: { Vector3 } = {}
				for _, info in { { edge(x, z, 1, seed), Vector3.xAxis }, { edge(x - 1, z, 1, seed), -Vector3.xAxis }, { edge(x, z, 2, seed), Vector3.zAxis }, { edge(x, z - 1, 2, seed), -Vector3.zAxis } } :: { any } do
					if info[1] == 1 then
						table.insert(sides, info[2])
					end
				end
				if #sides > 0 and roll(x, z, seed + 90) < 0.42 then
					local side = sides[1 + roll(x, z, seed + 91) * #sides // 1]
					local slide = side:Cross(Vector3.yAxis) * (roll(x, z, seed + 92) - 0.5) * 9
					table.insert(props, { at = from + side * (CELL - THICK) / 2 + slide, way = -side, kind = "wall", luck = roll(x, z, seed + 93) })
				end
				if roll(x, z, seed + 94) < 0.13 then
					local turn = roll(x, z, seed + 95) * 2 * math.pi
					local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
					table.insert(props, { at = from + way * 6, way = Vector3.new(-way.Z, 0, way.X), kind = "floor", luck = roll(x, z, seed + 96) })
				end
				if roll(x, z, seed + 97) < 0.12 then
					table.insert(props, { at = from + Vector3.new(CELL / 4, high, CELL / 4), way = Vector3.zAxis, kind = "roof", luck = roll(x, z, seed + 98) })
				end
			end
			local luck = roll(x, z, seed + 50)
			local gloom = Rooms.dark(x * CELL, z * CELL, seed)
			table.insert(lamps, {
				at = Vector3.new(x * CELL, low + high - 0.1, z * CELL),
				state = if luck < gloom then "off" elseif luck > 0.95 and math.max(math.abs(x), math.abs(z)) > 1 then "blink" elseif luck > 0.87 then "off" else "on",
			})
		end
	end
	return blocks, lamps, props
end

return Rooms
