-- Скелет монстра «Паук» из палок: четыре длинные ноги по бокам, две руки спереди, пасть с четырьмя челюстями, сверху рука с шипом,
-- который раскрывается на три части, как щипцы. Здесь только счёт: какая поза в каждый миг каждого движения. Детали собирает
-- live/spider.luau, двигает src/client/Spider. Оси: опора (пол, стена, потолок) - ноль высоты, вперёд -Z, вправо +X.
local Spider = {}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad

Spider.BODY = 7.4 -- высота тела над полом
Spider.STAND = 3 -- высота корня персонажа над опорой
-- Через сколько секунд после начала движения удар: руки, шип, щипцы сомкнулись, челюсти, бросок
Spider.HIT = { attack = 0.74, stab = 0.5, grab = 0.58, bite = 0.44, eat = 0.5, throw = 0.42 }
local UPPER, FORE, PRONG = 4.2, 4.4, 3.8 -- верхняя рука: плечо, предплечье, шип
Spider.ANKLE, Spider.TOE = 0.75, 1.35 -- щиколотка над опорой, длина пальца ноги
Spider.PRONG, Spider.CONE = PRONG, 0.62 -- радиус шипа у запястья
Spider.SHOULDER = V(0, 0.8, 0.3) -- от середины тела
Spider.REACH = UPPER + FORE + PRONG -- докуда достаёт шип
-- Конечности: 1-4 ноги (перёд лево, перёд право, зад лево, зад право), 5-6 руки - они не шагают. hip - откуда растёт, out - куда торчит первая
-- палка, long - длины двух остальных, rest - где стоит, turn - когда шагает, lift - как высоко поднимает
local function limb(hip, out, a, b, rest, walk, run, lift, pole)
	return { hip = hip, out = out, a = a, b = b, rest = rest, walk = walk, run = run, lift = lift, pole = pole }
end
Spider.LIMBS = {
	limb(V(-0.9, 0, -1.7), V(-1.5, -2.1, -0.5), 4.1, 6.9, V(-8, 0, -6), 0.5, 0.5, 2.2, V(-0.5, 1, -0.3)),
	limb(V(0.9, 0, -1.7), V(1.5, -2.1, -0.5), 4.1, 6.9, V(8, 0, -6), 0, 0, 2.2, V(0.5, 1, -0.3)),
	limb(V(-0.8, 0.1, 2), V(-1.4, -2, 0.7), 4.1, 6.9, V(-7.8, 0, 6.4), 0.27, 0.08, 2, V(-0.5, 1, 0.3)),
	limb(V(0.8, 0.1, 2), V(1.4, -2, 0.7), 4.1, 6.9, V(7.8, 0, 6.4), 0.77, 0.58, 2, V(0.5, 1, 0.3)),
	limb(V(-0.8, -0.4, -2.2), V(-0.35, -1.3, -0.3), 3, 5.4, V(-2.5, 3.2, -6.6), 0.66, 0.3, 1.5, V(-0.5, 1, 0.2)),
	limb(V(0.8, -0.4, -2.2), V(0.35, -1.3, -0.3), 3, 5.4, V(2.5, 3.2, -6.6), 0.16, 0.8, 1.5, V(0.5, 1, 0.2)),
}
-- Палки: имя, размер, цвет, шар ли. Ось палки - Y, в суставах шары, чтобы нигде не было щелей
local GREY, YELLOW, GREEN, DARK, BONE = Color3.fromRGB(150, 148, 150), Color3.fromRGB(190, 186, 104), Color3.fromRGB(96, 196, 128), Color3.fromRGB(104, 102, 106), Color3.fromRGB(222, 212, 186)
Spider.STICKS = {
	{ "Hips", V(1.9, 1.7, 1.5), GREEN }, { "Spine", V(1.6, 1.8, 3), GREEN }, { "Chest", V(2.3, 2, 1.8), GREEN },
	{ "Maw", V(1.5, 1.4, 0.7), Color3.fromRGB(92, 24, 26) },
	{ "Upper", V(0.95, UPPER, 0.95), GREEN }, { "Fore", V(0.7, FORE, 0.7), GREEN }, { "Wrist", V(1.15, 1.15, 1.15), DARK, true },
	{ "Shoulder", V(1.3, 1.3, 1.3), DARK, true }, { "Elbow", V(1.05, 1.05, 1.05), DARK, true },
}
for index, info in Spider.LIMBS do
	local arm = index > 4
	local wide = if arm then 0.5 else 0.62
	for _, piece in {
		{ "Coxa", if arm then 0.62 else 0.85, info.out.Magnitude, GREY }, { "Femur", wide, info.a, if arm then YELLOW else GREY }, { "Tibia", wide * 0.8, info.b, if arm then GREEN else YELLOW },
	} do
		table.insert(Spider.STICKS, { piece[1] .. index, V(piece[2], piece[3], piece[2]), piece[4] })
	end
	table.insert(Spider.STICKS, { "Knuckle" .. index, Vector3.one * (if arm then 0.72 else 0.95), DARK, true })
	table.insert(Spider.STICKS, { "Knee" .. index, Vector3.one * (wide + 0.14), DARK, true })
	table.insert(Spider.STICKS, { "Toe" .. index, Vector3.one * (wide * 0.8 + 0.06), DARK, true })
	for finger = 1, 3 do -- у рук пальцы, у ног цепкие когти
		table.insert(Spider.STICKS, { `Finger{index}{finger}`, if arm then V(0.14, 0.9, 0.14) else V(0.24, Spider.TOE, 0.24), DARK })
	end
end
for index = 1, 4 do -- челюсти: толстый корень и загнутый внутрь клык
	table.insert(Spider.STICKS, { "Jaw" .. index, V(0.55, 1.7, 0.55), GREY })
	table.insert(Spider.STICKS, { "Fang" .. index, V(0.34, 1.7, 0.34), BONE })
end
for index = 1, 3 do -- шип - конус из трёх цельных долей: форму вырезает live/spider.luau, место - у основания на оси конуса, а не в середине
	table.insert(Spider.STICKS, { "Prong" .. index, V(0.5, PRONG, 0.5), BONE })
end

-- Палка от a к b
local function rod(a: Vector3, b: Vector3): CFrame
	local way = b - a
	local up = if way.Magnitude > 1e-4 then way.Unit else Vector3.yAxis
	local right = if math.abs(up.Z) < 0.95 then up:Cross(Vector3.zAxis).Unit else up:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix((a + b) / 2, right, up)
end
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Движения по видео. Ключ: время и то, что изменилось: y, z - сдвиг тела, pitch - нос вверх, yaw, roll, neck и head - наклоны верхней руки назад-вверх,
-- look - поворот верхней руки; l и r - где левая и правая кисть (от пола под телом), al и ar - насколько рука слушается движения;
-- curl - ноги поджаты, flare - челюсти раскрыты. w - запястье верхней руки от середины тела, d - куда смотрит шип, open - щипцы
-- раскрыты, aim - насколько рука тянется к цели. snap - рывок вместо плавного перехода
local CLIPS = {
	alert = { -- вскинулся, осел, насторожился
		{ 0 },
		{ 0.28, y = 0.7, z = 0.7, pitch = 13, neck = 9, head = 22, l = V(-2.4, 1.9, -6), r = V(2.4, 1.3, -6), al = 1, ar = 1, flare = 1 },
		{ 0.42, y = 0.8, z = 0.8, pitch = 14, neck = 10, head = 26, l = V(-2.4, 2, -6), r = V(2.4, 1.4, -6), al = 1, ar = 1, flare = 1 },
		{ 0.58, y = -0.7, z = -0.4, pitch = -6, neck = -4, head = -18, l = V(-2, 0, -7.4), r = V(2, 0, -7.4), al = 1, ar = 1, flare = 0.8, snap = true },
		{ 0.85, y = 0.1, pitch = 3, neck = 2, head = 4, look = 20, l = V(-2, 0, -7.4), r = V(2, 0, -7.4), al = 1, ar = 1, flare = 0.5 },
		{ 1.15, y = -0.15, pitch = 1, head = -5, look = -22, l = V(-2, 0, -7.4), r = V(2, 0, -7.4), al = 1, ar = 1, flare = 0.5 },
		{ 1.6 },
	},
	attack = { -- занёс обе руки над собой и обрушил далеко вперёд
		{ 0 },
		{ 0.2, y = 0.1, z = 0.5, pitch = 3, neck = 3, head = 8, l = V(-2.2, 1.6, -5), r = V(2, 1, -5), al = 1, ar = 1 },
		{ 0.42, y = 1.1, z = 1.8, pitch = 21, neck = 10, head = 30, l = V(-4, 6.2, -4.2), r = V(2.4, 5, -4.4), al = 1, ar = 1, flare = 1 },
		{ 0.6, y = 1.2, z = 2, pitch = 23, neck = 12, head = 34, l = V(-4.2, 6.8, -4), r = V(2.4, 5.6, -4.2), al = 1, ar = 1, flare = 1 },
		{ 0.67, y = -0.4, z = -0.8, pitch = 2, neck = 4, head = 8, l = V(-3.4, 5.4, -8), r = V(1.5, 1.4, -10), al = 1, ar = 1, flare = 1, snap = true },
		{ 0.74, y = -2.6, z = -2.6, pitch = -13, neck = -6, head = -30, l = V(-1.5, 0.1, -12.2), r = V(1, 0.1, -12), al = 1, ar = 1, flare = 1, snap = true },
		{ 1.05, y = -2.3, z = -2.4, pitch = -11, neck = -5, head = -27, l = V(-1.5, 0.1, -12.2), r = V(1, 0.1, -12), al = 1, ar = 1, flare = 0.6 },
		{ 1.28, y = -0.9, z = -0.9, pitch = -4, neck = -2, head = -12, l = V(-1.8, 0.1, -9.4), r = V(1.6, 0.1, -9.4), al = 1, ar = 1, flare = 0.2 },
		{ 1.55 },
	},
	light = { -- свет в глаза: отпрянул, закрылся руками, съёжился
		{ 0 },
		{ 0.18, y = 0.9, z = 0.8, pitch = 14, neck = 8, head = 30, l = V(-2.6, 2.6, -5.6), r = V(2, 1.8, -5.6), al = 1, ar = 1, flare = 0.8 },
		{ 0.38, y = -1.1, z = 1.6, pitch = -9, yaw = 12, roll = 6, neck = -3, head = -52, look = 18, l = V(0.6, 1.6, -5), r = V(-0.9, 2.2, -4.6), al = 1, ar = 1, curl = 0.16, snap = true },
		{ 0.62, y = -1.3, z = 1.8, pitch = -11, yaw = 14, roll = 7, neck = -4, head = -58, look = 22, l = V(0.7, 1.7, -4.9), r = V(-1, 2.3, -4.5), al = 1, ar = 1, curl = 0.18 },
		{ 1.25, y = -1.2, z = 1.7, pitch = -10, yaw = 13, roll = 6, neck = -4, head = -54, look = 16, l = V(0.6, 1.7, -5), r = V(-0.9, 2.3, -4.6), al = 1, ar = 1, curl = 0.18 },
		{ 1.5, y = -0.3, z = 0.5, pitch = -2, yaw = 4, roll = 2, neck = -1, head = -14, l = V(-1.6, 0.4, -6), r = V(1.5, 0.3, -6), al = 1, ar = 1, curl = 0.05 },
		{ 1.8 },
	},
	hit = { -- ранен: вздёрнулся, поджал под себя все ноги, потом встал
		{ 0 },
		{ 0.12, y = 0.7, z = 0.8, pitch = 11, neck = 10, head = 26, l = V(-1.9, 0.8, -6), r = V(1.9, 0.8, -6), al = 1, ar = 1, curl = 0.25, flare = 1, snap = true },
		{ 0.34, y = -2.1, z = 0.4, pitch = -7, roll = -5, neck = 2, head = -14, l = V(0.4, 0.2, -4.4), r = V(-0.8, 0.2, -4.2), al = 1, ar = 1, curl = 0.72, flare = 0.4 },
		{ 0.5, y = -2.5, z = 0.4, pitch = -9, roll = -6, neck = 0, head = -28, l = V(1, 0.1, -3.2), r = V(-0.6, 0.1, -4.2), al = 1, ar = 1, curl = 0.8 },
		{ 0.95, y = -2.4, z = 0.4, pitch = -8, roll = -5, neck = 0, head = -25, l = V(1, 0.1, -3.2), r = V(-0.6, 0.1, -4.2), al = 1, ar = 1, curl = 0.78 },
		{ 1.2, y = -0.8, z = 0.1, pitch = 2, neck = 2, head = -4, l = V(-1, 0.3, -5.4), r = V(1, 0.1, -5.8), al = 1, ar = 1, curl = 0.25 },
		{ 1.5 },
	},
	idle = { -- стоит: ощупывает воздух то левой рукой, то правой, водит шипом, пробует щипцы
		{ 0 },
		{ 0.7, y = 0.35, pitch = 4, neck = 2, head = 5, l = V(-2.8, 4, -6.4), r = V(1.9, 2.6, -6.2), al = 1, ar = 1, look = -8 },
		{ 1.5, y = 0.45, pitch = 5, yaw = -3, roll = -2, neck = 3, head = 7, l = V(-4, 4.8, -6.4), r = V(1.6, 2.2, -5.8), al = 1, ar = 1, look = -20, flare = 0.3 },
		{ 2.4, y = 0.3, pitch = 3, yaw = -6, roll = -3, neck = 1, head = 2, l = V(-4.9, 4.2, -7), r = V(1.2, 2.6, -6.4), al = 1, ar = 1, look = -26, flare = 0.15, open = 0.5 },
		{ 2.8, y = 0.2, pitch = 2, yaw = -4, roll = -1, l = V(-4.2, 3.4, -7.2), r = V(1.6, 3, -6.6), al = 1, ar = 1, look = -14, flare = 0.4 },
		{ 3.4, y = -0.1, yaw = 2, roll = 2, head = -2, l = V(-3, 2.6, -7), r = V(2.6, 3.9, -6.8), al = 1, ar = 1, look = 6, open = 0.6 },
		{ 4.3, y = -0.2, pitch = -2, yaw = 7, roll = 4, head = 3, l = V(-2, 2.4, -6.4), r = V(3.9, 4.4, -6.6), al = 1, ar = 1, look = 24, flare = 0.35 },
		{ 5.2, y = 0, yaw = 4, roll = 1, head = -1, l = V(-2.3, 2.8, -6.6), r = V(3, 3.4, -7), al = 1, ar = 1, look = 12 },
		{ 6.2 },
	},
	stab = { -- шип: отвёл руку назад и пронзил цель
		{ 0 },
		{ 0.3, y = 0.3, z = 0.9, pitch = 8, w = V(0, 5.6, 2.6), d = V(0, 0.1, -1), flare = 0.7, l = V(-3, 4, -5.6), r = V(3, 4, -5.6), al = 1, ar = 1 },
		{ 0.4, y = 0.35, z = 1, pitch = 9, w = V(0, 5.7, 2.8), d = V(0, 0.05, -1), flare = 0.8, l = V(-3, 4, -5.6), r = V(3, 4, -5.6), al = 1, ar = 1 },
		{ 0.5, y = -0.5, z = -1.2, pitch = -6, w = V(0, 1.5, -7), d = V(0, -0.5, -1), aim = 1, flare = 1, l = V(-3.2, 3, -7), r = V(3.2, 3, -7), al = 1, ar = 1, snap = true },
		{ 0.72, y = -0.5, z = -1.1, pitch = -6, w = V(0, 1.5, -7), d = V(0, -0.5, -1), aim = 1, flare = 0.6, l = V(-3.2, 3, -7), r = V(3.2, 3, -7), al = 1, ar = 1 },
		{ 1.15 },
	},
	grab = { -- раскрыл щипцы, потянулся, сомкнул
		{ 0 },
		{ 0.26, y = 0.3, z = 0.7, pitch = 6, w = V(0, 5.6, 1.4), d = V(0, 0.1, -1), open = 1, flare = 0.5 },
		{ 0.48, y = -0.4, z = -1, pitch = -5, w = V(0, 1.5, -7), d = V(0, -0.5, -1), aim = 1, open = 1, flare = 0.8, snap = true },
		{ 0.58, y = -0.4, z = -1, pitch = -5, w = V(0, 1.5, -7), d = V(0, -0.5, -1), aim = 1, open = 0.4, flare = 0.6, snap = true },
		{ 0.68, y = -0.3, z = -0.8, pitch = -4, w = V(0, 1.5, -7), d = V(0, -0.5, -1), aim = 1, open = 0.4, flare = 0.3 },
		{ 1.2, open = 0.2 },
	},
	bite = { -- бросок пастью: челюсти врозь и захлопнулись
		{ 0 },
		{ 0.26, y = 0.6, z = 1.3, pitch = 12, neck = 8, flare = 1, l = V(-3.6, 3.6, -5), r = V(3.6, 3.6, -5), al = 1, ar = 1 },
		{ 0.4, y = -2.9, z = -2.6, pitch = -9, neck = 4, flare = 1, l = V(-2.6, 2, -8.4), r = V(2.6, 2, -8.4), al = 1, ar = 1, snap = true },
		{ 0.46, y = -3, z = -2.9, pitch = -10, neck = 4, flare = -0.25, l = V(-1.4, 2.4, -8.2), r = V(1.4, 2.4, -8.2), al = 1, ar = 1, snap = true },
		{ 0.66, y = -2.7, z = -2.4, pitch = -6, roll = 7, yaw = 6, neck = 3, flare = -0.2, l = V(-1.6, 2.4, -8), r = V(1.6, 2.4, -8), al = 1, ar = 1 },
		{ 1.1 },
	},
	eat = { -- подносит схваченного к пасти и кусает
		{ 0, w = V(0, 4.4, -5), d = V(0, -0.6, -0.8), open = 0.4 },
		{ 0.3, y = 0.3, pitch = 5, flare = 1, w = V(0, 3.4, -4.2), d = V(0, -0.7, -0.7), open = 0.4, l = V(-1.6, 6.6, -6.6), r = V(1.6, 6.6, -6.6), al = 1, ar = 1 },
		{ 0.42, z = -0.3, pitch = 1, flare = 1, w = V(0, 2.3, -3.3), d = V(0, -0.72, -0.7), open = 0.4, l = V(-1.3, 7, -6.2), r = V(1.3, 7, -6.2), al = 1, ar = 1 },
		{ 0.5, z = -0.8, pitch = -4, flare = -0.1, w = V(0, 2.3, -3.1), d = V(0, -0.72, -0.7), open = 0.4, l = V(-1.3, 7, -6.2), r = V(1.3, 7, -6.2), al = 1, ar = 1, snap = true },
		{ 0.66, z = -0.4, pitch = 2, roll = 6, flare = 0.5, w = V(0, 2.4, -3.3), d = V(0, -0.72, -0.7), open = 0.4, l = V(-1.3, 7, -6.2), r = V(1.3, 7, -6.2), al = 1, ar = 1 },
		{ 0.76, z = -0.7, pitch = -3, roll = -5, flare = -0.1, w = V(0, 2.3, -3.1), d = V(0, -0.72, -0.7), open = 0.4, l = V(-1.3, 7, -6.2), r = V(1.3, 7, -6.2), al = 1, ar = 1, snap = true },
		{ 1.3, w = V(0, 4.4, -5), d = V(0, -0.6, -0.8), open = 0.4 },
	},
	throw = { -- размахнулся и швырнул
		{ 0, w = V(0, 4.4, -5), d = V(0, -0.6, -0.8), open = 0.4 },
		{ 0.28, y = 0.4, z = 1, pitch = 9, w = V(0, 5.8, 1.2), d = V(0, 0.9, -0.5), open = 0.4, flare = 0.6 },
		{ 0.42, y = -0.3, z = -1.2, pitch = -7, w = V(0, 3.6, -6.6), d = V(0, 0, -1), open = 0.45, flare = 1, snap = true },
		{ 0.48, y = -0.4, z = -1.3, pitch = -8, w = V(0, 2.8, -7), d = V(0, -0.3, -1), open = 1, flare = 1 },
		{ 1 },
	},
}
Spider.CLIPS = CLIPS
local NUMBERS = { "y", "z", "pitch", "yaw", "roll", "neck", "head", "look", "al", "ar", "curl", "flare", "open", "aim" }
local REST = { l = Spider.LIMBS[5].rest, r = Spider.LIMBS[6].rest, w = V(0, 5.4, -1.8), d = V(0, -0.25, -1) }
Spider.HOLD = { w = V(0, 4.4, -5), d = V(0, -0.6, -0.8), open = 0.4 } -- верхняя рука держит добычу
function Spider.length(name: string): number
	local keys = CLIPS[name]
	return keys[#keys][1]
end
-- Поза движения name в миг t
function Spider.clip(name: string, t: number): { [string]: any }
	local keys, index = CLIPS[name], 1
	while index < #keys - 1 and keys[index + 1][1] <= t do
		index += 1
	end
	local a: any, b: any = keys[index], keys[index + 1]
	local share = math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1)
	share = if b.snap then share * share else smooth(share)
	local result: { [string]: any } = {}
	for _, key in NUMBERS do
		local from = a[key] or 0
		result[key] = from + ((b[key] or 0) - from) * share
	end
	-- У крайних ключей руки шагают сами: место кисти берём у соседнего
	result.l = (a.l or b.l or REST.l):Lerp(b.l or a.l or REST.l, share)
	result.r = (a.r or b.r or REST.r):Lerp(b.r or a.r or REST.r, share)
	result.w, result.d = (a.w or REST.w):Lerp(b.w or REST.w, share), (a.d or REST.d):Lerp(b.d or REST.d, share)
	return result
end
-- Смешать две позы
function Spider.blend(a: { [string]: any }, b: { [string]: any }, share: number): { [string]: any }
	local result: { [string]: any } = {}
	for _, key in NUMBERS do
		result[key] = a[key] + (b[key] - a[key]) * share
	end
	result.w, result.d = a.w:Lerp(b.w, share), a.d:Lerp(b.d, share)
	for hand, weight in { l = "al", r = "ar" } do -- если в одной позе рука шагает, её место берём из другой
		local wa, wb = a[weight] * (1 - share), b[weight] * share
		result[hand] = if wa + wb > 1e-3 then a[hand]:Lerp(b[hand], wb / (wa + wb)) else b[hand]
	end
	return result
end

-- Шаг: phase - доля круга, duty - какую долю круга нога стоит. Второе значение: насколько прошёл перенос, 0 - стоит
function Spider.swing(index: number, phase: number, run: number): number
	local info = Spider.LIMBS[index]
	local turn = (phase + info.walk + (info.run - info.walk) * (if run > 0.5 then 1 else 0)) % 1
	local duty = 0.74 - 0.18 * run
	return if turn < duty then 0 else (turn - duty) / (1 - duty)
end

-- Две палки от from до goal, колено в сторону pole
local function bend(from: Vector3, goal: Vector3, a: number, b: number, pole: Vector3): (Vector3, Vector3)
	local way = goal - from
	local far = math.clamp(way.Magnitude, math.abs(a - b) + 0.05, a + b - 0.05)
	local along = if way.Magnitude > 1e-4 then way.Unit else -Vector3.yAxis
	local side = pole - along * pole:Dot(along)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.yAxis
	local near = (a * a - b * b + far * far) / (2 * far)
	return from + along * near + side * math.sqrt(math.max(a * a - near * near, 0)), from + along * far
end

-- Колено, которое не заходит в стену: если прямо нельзя, конечность выгибается в другую сторону. bow - память поворота
local TURNS = { 0, 22, -22, 45, -45, 70, -70, 100, -100, 135, -135, 180 }
local function joint(pose: { [string]: any }, key: any, from: Vector3, goal: Vector3, a: number, b: number, pole: Vector3): (Vector3, Vector3)
	local clear = pose.clear
	if not clear then
		return bend(from, goal, a, b, pole)
	end
	local axis = goal - from
	axis = if axis.Magnitude > 0.01 then axis.Unit else Vector3.yAxis
	local function try(angle: number): (boolean, Vector3, Vector3)
		local knee, tip = bend(from, goal, a, b, CFrame.fromAxisAngle(axis, rad(angle)) * pole)
		return clear(from, knee + (knee - from).Unit * 0.5) and clear(knee, knee:Lerp(tip, 0.94)), knee, tip
	end
	local bow = pose.bow[key] or 0
	local want, found = bow, false
	for _ = 1, 3 do
		for _, angle in TURNS do
			if try(angle) then
				want, found = angle, true
				break
			end
		end
		if found or type(key) == "number" and key <= 4 then
			break
		end
		goal = from:Lerp(goal, 0.6) -- рука нигде не проходит: поджимает её
	end
	local near = bow + (want - bow) * 0.3
	local good, knee, tip = try(near)
	if not good then
		near = want
		good, knee, tip = try(near)
	end
	pose.bow[key] = near
	return knee, tip
end

-- Где сейчас все палки. base - опора под монстром, лицом вперёд, верх от опоры; pose.target - куда тянется верхняя рука;
-- pose.block и pose.clear - проверки стен, pose.lag - отставание от рывков тела; feet - шесть мест концов ног и рук в мире; pose - поза; clock - время
function Spider.solve(base: CFrame, feet: { Vector3 }, pose: { [string]: any }, clock: number): ({ [string]: CFrame }, { Vector3 })
	local out: { [string]: CFrame }, ends = {}, {}
	local breath = math.sin(clock * 1.9) * 0.07
	local body = base * C(0, Spider.BODY + pose.y + breath, pose.z) * A(0, rad(pose.yaw), 0) * A(rad(pose.pitch), 0, rad(pose.roll))
	local block, lag = pose.block, pose.lag or Vector3.zero
	body += lag * 0.22
	if block then -- пасть не входит в стену
		local front = body * V(0, 0, -5.4)
		body += block(body.Position, front, 0.2) - front
	end
	-- Тело тянется за ногами: ни одна не отрывается от опоры оттого, что не достаёт
	for _ = 1, 3 do
		for index = 1, 4 do
			local info = Spider.LIMBS[index]
			local way = feet[index] - (body * (info.hip + info.out * 0.8))
			local lack = way.Magnitude - (info.a + info.b - 0.3)
			if lack > 0 and pose.curl < 0.05 then
				body += way.Unit * math.min(lack, 2)
			end
		end
	end
	out.Chest = body * C(0, 0.05, -1.75) * A(rad(-6), 0, 0)
	out.Spine = body * C(0, 0.25, 0.1)
	out.Hips = body * C(0, 0.1, 1.9) * A(rad(7), 0, 0)
	-- Верхняя рука: плечо, локоть сзади-сверху, шип вперёд
	local S = Spider.SHOULDER
	local shoulder = body * S
	local frame = body * C(S) * A(rad(pose.neck + pose.head * 0.2 - pose.pitch * 0.4 + math.sin(clock * 1.3)), rad(pose.look * 0.6), rad(-pose.roll * 0.6)) * C(-S)
	local wrist, way = frame * pose.w, (frame.Rotation * A(rad(pose.head * 0.5), rad(pose.look * 0.4), 0) * pose.d).Unit
	if pose.aim > 0.001 then
		local target = pose.target or base * V(0, 3, -10.5)
		local straight = target - shoulder
		straight = if straight.Magnitude > 0.1 then straight.Unit else way
		wrist = wrist:Lerp(target - straight * (PRONG - 0.9 * (1 - pose.open) - 0.8 * pose.open), pose.aim)
		way = way:Lerp(straight, pose.aim).Unit
	end
	wrist += lag * (1 - pose.aim)
	if block then -- ни запястье, ни остриё не входят в стену
		wrist = block(shoulder, wrist, 0.7)
		local tip = wrist + way * (PRONG + 0.6)
		wrist += (block(wrist, tip, 0.1) - tip) * (1 - pose.aim)
	end
	local elbow
	elbow, wrist = joint(pose, "top", shoulder, wrist, UPPER, FORE, body.Rotation * V(0, 0.7, 1))
	out.Shoulder, out.Elbow = CFrame.new(shoulder), CFrame.new(elbow)
	out.Upper, out.Fore = rod(shoulder, elbow), rod(elbow, wrist)
	out.Wrist = CFrame.new(wrist)
	local side = body.RightVector
	side = (side - way * side:Dot(way)).Unit
	local tall = side:Cross(way)
	for index = 1, 3 do -- сомкнуты - один конус, раскрыты - щипцы: каждая доля отгибается у основания целиком
		local angle = (index - 1) / 3 * math.pi * 2 + math.pi / 2
		local outward = side * math.cos(angle) + tall * math.sin(angle)
		local wide = rad(40 * pose.open)
		out["Prong" .. index] = CFrame.fromMatrix(wrist + way * 0.3, outward * math.cos(wide) - way * math.sin(wide), way * math.cos(wide) + outward * math.sin(wide))
	end
	local grip = wrist + way * 2.7 -- середина добычи в щипцах, лицом к пасти
	out.Grip = base.Rotation * A(0, math.pi, 0) + grip
	-- Пасть: четыре челюсти крест-накрест
	local maw = body * C(0, 0.05, -2.75)
	out.Maw = maw
	for index = 1, 4 do
		local angle = (index - 0.5) * math.pi / 2
		local outward = V(math.cos(angle), math.sin(angle), 0)
		local gape = rad(20 + 46 * pose.flare + math.sin(clock * 2.3 + index * 1.7) * 4)
		local from = outward * 0.75 + V(0, 0, -0.2)
		local joint = from + (V(0, 0, -math.cos(gape)) + outward * math.sin(gape)) * 1.7
		local curl = gape - rad(62)
		out["Jaw" .. index] = maw * rod(from, joint)
		out["Fang" .. index] = maw * rod(joint, joint + (V(0, 0, -math.cos(curl)) + outward * math.sin(curl)) * 1.7)
	end
	for index, info in Spider.LIMBS do
		local foot = feet[index]
		if index > 4 then
			local hand, weight = if index == 5 then pose.l else pose.r, if index == 5 then pose.al else pose.ar
			foot = foot:Lerp(base * hand, weight) + lag * 0.6
			if block then
				foot = block(body.Position, foot, 0.9)
			end
		elseif pose.curl > 0 then -- поджать под себя
			foot = foot:Lerp(base * (info.rest * V(0.34, 0, 0.3) + V(0, Spider.ANKLE, 0)), pose.curl)
			if block then
				foot = block(body.Position, foot, 0.1)
			end
		end
		local hip = body * info.hip
		-- Первая палка немного поворачивается за концом ноги
		local usual, now = (body.Rotation * info.out).Unit, (foot - hip)
		now = if now.Magnitude > 1e-3 then now.Unit else usual
		local knuckle = hip + usual:Lerp(now, 0.28).Unit * info.out.Magnitude
		local knee, tip = joint(pose, index, knuckle, foot, info.a, info.b, body.Rotation * info.pole)
		out["Coxa" .. index], out["Femur" .. index], out["Tibia" .. index] = rod(hip, knuckle), rod(knuckle, knee), rod(knee, tip)
		out["Knuckle" .. index], out["Knee" .. index], out["Toe" .. index] = CFrame.new(knuckle), CFrame.new(knee), CFrame.new(tip)
		ends[index] = tip
		for finger = 1, if index > 4 then 0 else 3 do -- палец к точке, за которую держится
			local claws = pose.claws and pose.claws[index]
			local turn = A(0, rad((finger - 2) * 75 + (if info.rest.X > 0 then -60 else 60)), 0)
			local toward = if claws then claws[finger] else base.Rotation * (turn * V(0, -0.55, -0.84))
			out[`Finger{index}{finger}`] = rod(tip, tip + toward * Spider.TOE)
		end
		for finger = 1, if index > 4 then 3 else 0 do
			local along = (base.Rotation * A(0, rad((finger - 2) * -38), 0)).LookVector
			local lifted = math.clamp(base:PointToObjectSpace(tip).Y / 2, 0, 1) -- поднятая кисть свисает
			out[`Finger{index}{finger}`] = rod(tip, tip + (along + base.UpVector * (0.12 - lifted * 0.9)).Unit * 0.9)
		end
	end
	return out, ends
end
return Spider
