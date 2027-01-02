-- Скелет монстра «Паук» из палок: четыре длинные ноги по бокам, две руки спереди, пасть с четырьмя челюстями, сверху рука с шипом,
-- который раскрывается на три части, как щипцы. Здесь только счёт: какая поза в каждый миг каждого движения. Детали собирает
-- live/spider.luau, двигает src/client/Spider. Оси: опора (пол, стена, потолок) - ноль высоты, вперёд -Z, вправо +X.
local Spider = {}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad

Spider.BODY = 7.4 -- высота тела над полом
Spider.STAND = 3 -- высота корня персонажа над опорой
-- Через сколько секунд после начала движения удар: руки схватили, шип проткнул, наколол, челюсти, руками к пасти, шипом к пасти,
-- разорвал руками, разорвал шипом, бросил, стряхнул
Spider.HIT = { seize = 0.5, stab = 0.5, impale = 0.5, bite = 0.44, chew = 0.5, eat = 0.5, rip = 0.6, split = 0.48, toss = 0.42, shed = 0.4 }
local UPPER, FORE, PRONG = 5.4, 6, 6 -- верхняя рука: плечо, предплечье, шип
Spider.ANKLE, Spider.TOE, Spider.FINGER = 0.75, 1.35, 1.1 -- щиколотка над опорой, длина пальца ноги и руки
Spider.DEEP = PRONG * 0.72 -- на каком расстоянии от запястья сидит наколотый
Spider.PRONG, Spider.CONE = PRONG, 0.66 -- радиус шипа у запястья
Spider.SHOULDER = V(0, 0.8, 0.3) -- от середины тела
Spider.REACH = UPPER + FORE + PRONG -- докуда достаёт шип
-- Конечности: 1-4 ноги (перёд лево, перёд право, зад лево, зад право), 5-6 руки - пока не заняты, шагают вместе с ногами. hip - откуда растёт, out - куда торчит первая
-- палка, long - длины двух остальных, rest - где стоит, turn - когда шагает, lift - как высоко поднимает
local function limb(hip, out, a, b, rest, walk, run, lift, pole)
	return { hip = hip, out = out, a = a, b = b, rest = rest, walk = walk, run = run, lift = lift, pole = pole }
end
Spider.LIMBS = {
	limb(V(-0.9, 0, -1.7), V(-1.5, -2.1, -0.5), 4.1, 6.9, V(-8, 0, -6), 0.5, 0.5, 2.2, V(-0.5, 1, -0.3)),
	limb(V(0.9, 0, -1.7), V(1.5, -2.1, -0.5), 4.1, 6.9, V(8, 0, -6), 0, 0, 2.2, V(0.5, 1, -0.3)),
	limb(V(-0.8, 0.1, 2), V(-1.4, -2, 0.7), 4.1, 6.9, V(-7.8, 0, 6.4), 0.27, 0.08, 2, V(-0.5, 1, 0.3)),
	limb(V(0.8, 0.1, 2), V(1.4, -2, 0.7), 4.1, 6.9, V(7.8, 0, 6.4), 0.77, 0.58, 2, V(0.5, 1, 0.3)),
	limb(V(-0.8, -0.4, -2.2), V(-0.35, -1.3, -0.3), 3, 5.4, V(-2.9, 0, -7), 0.66, 0.3, 1.5, V(-0.5, 1, 0.2)),
	limb(V(0.8, -0.4, -2.2), V(0.35, -1.3, -0.3), 3, 5.4, V(2.9, 0, -7), 0.16, 0.8, 1.5, V(0.5, 1, 0.2)),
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
		table.insert(Spider.STICKS, { `Finger{index}{finger}`, if arm then V(0.15, Spider.FINGER, 0.15) else V(0.24, Spider.TOE, 0.24), DARK })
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
-- раскрыты, aim - насколько верхняя рука тянется к цели, reach - насколько обе кисти; h - где перед телом схваченный руками, lay - повёрнут
-- поперёк, tear - половины разведены. snap - рывок вместо плавного перехода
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
	idle = { -- стоит: стоит на всех шести, водит шипом, пробует щипцы
		{ 0 },
		{ 0.7, y = 0.35, pitch = 4, neck = 2, head = 5, look = -8 },
		{ 1.5, y = 0.45, pitch = 5, roll = -2, neck = 3, head = 7, look = -20, flare = 0.3 },
		{ 2.4, y = 0.3, pitch = 3, roll = -3, neck = 1, head = 2, look = -26, flare = 0.15, open = 0.5 },
		{ 2.8, y = 0.2, pitch = 2, roll = -1, look = -14, flare = 0.4 },
		{ 3.4, y = -0.1, roll = 2, head = -2, look = 6, open = 0.6 },
		{ 4.3, y = -0.2, pitch = -2, roll = 4, head = 3, look = 24, flare = 0.35 },
		{ 5.2, y = 0, roll = 1, head = -1, look = 12 },
		{ 6.2 },
	},
	stab = { -- шип: отвёл руку назад, пронзил насквозь и выдернул
		{ 0 },
		{ 0.3, y = 0.3, z = 1, pitch = 8, w = V(0, 6.6, 4), d = V(0, 0.15, -1), flare = 0.7 },
		{ 0.4, y = 0.35, z = 1.2, pitch = 9, w = V(0, 6.6, 4.4), d = V(0, 0.1, -1), flare = 0.8 },
		{ 0.5, y = -0.5, z = -1.2, pitch = -6, w = V(0, 1.5, -8), d = V(0, -0.5, -1), aim = 1, flare = 1, snap = true },
		{ 0.64, y = -0.5, z = -1.1, pitch = -6, w = V(0, 1.5, -8), d = V(0, -0.5, -1), aim = 1, flare = 0.6 },
		{ 0.78, y = 0.3, z = 0.8, pitch = 6, w = V(0, 7, 2.4), d = V(0, 0.05, -1), flare = 0.3, snap = true },
		{ 1.2 },
	},
	impale = { -- то же, но не выдёргивает, а поднимает наколотого над собой
		{ 0 },
		{ 0.3, y = 0.3, z = 1, pitch = 8, w = V(0, 6.6, 4), d = V(0, 0.15, -1), flare = 0.7 },
		{ 0.4, y = 0.35, z = 1.2, pitch = 9, w = V(0, 6.6, 4.4), d = V(0, 0.1, -1), flare = 0.8 },
		{ 0.5, y = -0.5, z = -1.2, pitch = -6, w = V(0, 1.5, -8), d = V(0, -0.5, -1), aim = 1, flare = 1, snap = true },
		{ 0.68, y = -0.7, z = -1.3, pitch = -7, w = V(0, 1.5, -8), d = V(0, -0.5, -1), aim = 1, flare = 0.8 },
		{ 1.1, y = 0.3, z = 0.5, pitch = 5, w = V(0, 5.8, -2.6), d = V(0, -0.1, -1), flare = 0.9 },
		{ 1.5, w = V(0, 6, -3), d = V(0, -0.25, -1) },
	},
	split = { -- раскрывает шип внутри наколотого
		{ 0, w = V(0, 6, -3), d = V(0, -0.25, -1) },
		{ 0.28, y = 0.2, z = 0.6, pitch = 5, w = V(0, 5.6, -2.8), d = V(0, -0.2, -1), flare = 0.6 },
		{ 0.36, y = 0.1, z = 0.5, pitch = 4, roll = 2, w = V(0.25, 5.5, -2.9), d = V(0.06, -0.22, -1), open = 0.1, flare = 0.7 },
		{ 0.44, y = 0.2, z = 0.6, pitch = 5, roll = -2, w = V(-0.25, 5.6, -2.8), d = V(-0.06, -0.2, -1), open = 0.16, flare = 0.8 },
		{ 0.54, y = -0.2, z = -0.5, pitch = -3, w = V(0, 4.8, -3.8), d = V(0, -0.35, -1), open = 1.5, flare = 1, snap = true },
		{ 0.9, y = -0.1, z = -0.4, pitch = -2, w = V(0, 4.8, -3.6), d = V(0, -0.35, -1), open = 1.6, flare = 1 },
		{ 1.5 },
	},
	shed = { -- стряхивает наколотого
		{ 0, w = V(0, 6, -3), d = V(0, -0.25, -1) },
		{ 0.26, y = 0.4, z = 0.8, pitch = 9, w = V(0, 5.6, 0.2), d = V(0, 0.15, -1), flare = 0.5 },
		{ 0.4, y = -0.5, z = -0.9, pitch = -7, w = V(0, 4, -6), d = V(0, -0.7, -0.8), flare = 0.8, snap = true },
		{ 0.55, y = -0.5, z = -0.8, pitch = -6, w = V(0, 4.4, -4.6), d = V(0, -0.7, -0.8), open = 0.3, flare = 0.4 },
		{ 1 },
	},
	eat = { -- подносит наколотого к пасти, перекусывает и треплет
		{ 0, w = V(0, 6, -3), d = V(0, -0.25, -1) },
		{ 0.3, y = 0.3, z = 0.5, pitch = 6, flare = 1, w = V(0, 4.8, -2.9), d = V(0, -0.55, -0.85) },
		{ 0.43, pitch = 1, flare = 1.1, w = V(0, 3.4, -2.3), d = V(0, -0.75, -0.66) },
		{ 0.5, z = -0.8, pitch = -4, flare = -0.15, w = V(0, 3.3, -2.1), d = V(0, -0.75, -0.66), snap = true },
		{ 0.66, z = -0.4, pitch = 3, roll = 7, flare = 0.4, w = V(0.2, 3.5, -2.3), d = V(0, -0.75, -0.66) },
		{ 0.76, z = -0.7, pitch = -3, roll = -7, flare = -0.15, w = V(-0.2, 3.3, -2.1), d = V(0, -0.75, -0.66), snap = true },
		{ 1, z = 0.4, pitch = 8, roll = 3, flare = -0.1, w = V(0, 3.5, -2.3), d = V(0, -0.72, -0.7) },
		{ 1.5 },
	},
	seize = { -- обе руки врозь и сомкнулись на добыче
		{ 0 },
		{ 0.26, y = 0.5, z = 0.9, pitch = 9, l = V(-4, 5.6, -6.2), r = V(4, 5.6, -6.2), al = 1, ar = 1, flare = 0.7 },
		{ 0.36, y = 0.5, z = 1, pitch = 10, l = V(-4.2, 5.8, -6), r = V(4.2, 5.8, -6), al = 1, ar = 1, flare = 0.9 },
		{ 0.5, y = -0.8, z = -1.4, pitch = -7, l = V(-1.3, 5, -8.4), r = V(1.3, 5, -8.4), al = 1, ar = 1, reach = 1, flare = 1, snap = true },
		{ 0.62, y = -0.8, z = -1.3, pitch = -7, l = V(-1.3, 5, -8.4), r = V(1.3, 5, -8.4), al = 1, ar = 1, reach = 1, flare = 0.6 },
		{ 1.05 },
	},
	rip = { -- поворачивает схваченного поперёк, тянет и разрывает пополам
		{ 0 },
		{ 0.28, y = 0.5, z = 0.6, pitch = 7, h = V(0, 0.4, -7), lay = 1, flare = 0.7 },
		{ 0.38, y = 0.4, z = 0.5, pitch = 6, roll = 3, h = V(0.15, 0.4, -7), lay = 1, tear = 0.08, flare = 0.9 },
		{ 0.47, y = 0.5, z = 0.6, pitch = 8, roll = -3, h = V(-0.15, 0.5, -7), lay = 1, tear = 0.12, flare = 0.9 },
		{ 0.57, y = 0.6, z = 0.7, pitch = 9, roll = 2, h = V(0, 0.5, -7), lay = 1, tear = 0.17, flare = 1 },
		{ 0.67, y = 0.8, z = 0.5, pitch = 12, h = V(0, 0.7, -6.6), lay = 1, tear = 1, flare = 1, l = V(-3.6, 8.6, -6), r = V(3.6, 8.6, -6), al = 1, ar = 1, snap = true },
		{ 1, y = 0.7, z = 0.5, pitch = 11, h = V(0, 0.6, -6.6), lay = 1, tear = 1.1, flare = 1, l = V(-3.8, 8.4, -6), r = V(3.8, 8.4, -6), al = 1, ar = 1 },
		{ 1.5 },
	},
	chew = { -- руками подтягивает к пасти, перекусывает и треплет
		{ 0 },
		{ 0.3, y = 0.3, z = 0.6, pitch = 7, flare = 1, h = V(0, -0.3, -7) },
		{ 0.43, pitch = 2, flare = 1.1, h = V(0, -1.1, -5.9) },
		{ 0.5, z = -0.8, pitch = -4, flare = -0.15, h = V(0, -1.2, -5.3), snap = true },
		{ 0.66, z = -0.4, pitch = 3, roll = 7, flare = 0.4, h = V(0, -1.1, -5.6) },
		{ 0.76, z = -0.7, pitch = -3, roll = -7, flare = -0.15, h = V(0, -1.2, -5.3), snap = true },
		{ 1, z = 0.4, pitch = 8, roll = 3, flare = -0.1, h = V(0, -1.1, -5.9), l = V(-2, 6.4, -6), r = V(2, 6.4, -6), al = 1, ar = 1 },
		{ 1.5 },
	},
	toss = { -- размахнулся обеими руками и швырнул
		{ 0 },
		{ 0.27, y = 0.5, z = 1.4, pitch = 14, h = V(0, 1.6, -5.4), flare = 0.6 },
		{ 0.42, y = -0.4, z = -1.3, pitch = -9, h = V(0, 0.6, -8.6), flare = 1, l = V(-1.4, 7, -9.4), r = V(1.4, 7, -9.4), al = 1, ar = 1, snap = true },
		{ 0.55, y = -0.5, z = -1.4, pitch = -9, l = V(-2.4, 6, -9.2), r = V(2.4, 6, -9.2), al = 1, ar = 1, flare = 0.8 },
		{ 1 },
	},
	bite = { -- бросок пастью: челюсти врозь и захлопнулись
		{ 0 },
		{ 0.26, y = 0.6, z = 1.3, pitch = 12, neck = 8, flare = 1, l = V(-3.6, 3.6, -5), r = V(3.6, 3.6, -5), al = 1, ar = 1 },
		{ 0.4, y = -2.9, z = -2.6, pitch = -9, neck = 4, flare = 1, l = V(-2.6, 2, -8.4), r = V(2.6, 2, -8.4), al = 1, ar = 1, snap = true },
		{ 0.46, y = -3, z = -2.9, pitch = -10, neck = 4, flare = -0.25, l = V(-1.4, 2.4, -8.2), r = V(1.4, 2.4, -8.2), al = 1, ar = 1, snap = true },
		{ 0.66, y = -2.7, z = -2.4, pitch = -6, roll = 7, yaw = 6, neck = 3, flare = -0.2, l = V(-1.6, 2.4, -8), r = V(1.6, 2.4, -8), al = 1, ar = 1 },
		{ 1.1 },
	},
}
Spider.CLIPS = CLIPS
local NUMBERS = { "y", "z", "pitch", "yaw", "roll", "neck", "head", "look", "al", "ar", "curl", "flare", "open", "aim", "reach", "lay", "tear" }
local REST = { l = V(-2.5, 3.2, -6.6), r = V(2.5, 3.2, -6.6), w = V(0, 6.6, -1.6), d = V(0, -0.3, -1), h = V(0, -0.2, -7.5) }
Spider.HOLD = { w = V(0, 6, -3), d = V(0, -0.25, -1) } -- верхняя рука держит наколотого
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
	result.h = (a.h or REST.h):Lerp(b.h or REST.h, share)
	return result
end
-- Смешать две позы
function Spider.blend(a: { [string]: any }, b: { [string]: any }, share: number): { [string]: any }
	local result: { [string]: any } = {}
	for _, key in NUMBERS do
		result[key] = a[key] + (b[key] - a[key]) * share
	end
	result.w, result.d = a.w:Lerp(b.w, share), a.d:Lerp(b.d, share)
	result.h = a.h:Lerp(b.h, share)
	for hand, weight in { l = "al", r = "ar" } do -- если в одной позе рука шагает, её место берём из другой
		local wa, wb = a[weight] * (1 - share), b[weight] * share
		result[hand] = if wa + wb > 1e-3 then a[hand]:Lerp(b[hand], wb / (wa + wb)) else b[hand]
	end
	return result
end

-- Звуки: записи пауков и шумов Pro Sound Effects из каталога Roblox, из каждого набора - случайная
local SOUNDS = {
	growl = { 9125475729, 9125476001, 9125475724, 9125476000 },
	squawk = { 9113991080, 9113991277, 9113991185, 9113990479 },
	screech = { 9113987655, 9113987787, 9113987788 },
	exhale = { 9113989919, 9113991846 },
	chew = { 9113991859, 9113991849, 9113991622 },
	mutter = { 9113983544, 9113983438, 9113983449, 9113983330 },
	swing = { 9120972321, 9120972444, 9120972323, 9120972724, 9120972689 },
	stab = { 9114487171, 9114486900, 9114486901, 9114486948, 9114487427 },
	crack = { 9113542694, 9113542645, 9113542856, 9113544629, 9113542363 },
	squish = { 9119560180 },
	rip = { 9119607416 },
	splat = { 9119229504, 88105098975797, 82260638071101 },
	drip = { 9113464190, 9113464198, 9113463758, 9113463629 },
	fall = { 9113470397, 9113470419, 9113470178 },
}
Spider.STEPS = "rbxassetid://9113971159" -- щёлканье лап на ходу, по кругу
-- Что слышно в каждом движении: время, звук, громкость, высота. Голос идёт из пасти, свист - от запястья. То, что зависит от
-- попадания, играет live/spider.luau
Spider.CUES = {
	alert = { { 0.05, "screech", 2 } },
	light = { { 0, "squawk", 1.3 }, { 0.4, "exhale", 0.9 } },
	hit = { { 0, "squawk", 1.6, 1.1 } },
	stab = { { 0.05, "growl", 0.9 }, { 0.38, "swing", 1.3, 0.85 }, { 0.66, "swing", 0.7 } },
	impale = { { 0.05, "growl", 1.1 }, { 0.38, "swing", 1.3, 0.8 } },
	seize = { { 0.05, "growl", 1, 1.1 }, { 0.36, "swing", 1, 0.9 } },
	bite = { { 0, "squawk", 1.3, 0.9 }, { 0.3, "swing", 1, 0.75 }, { 0.43, "crack", 0.6, 1.3 } },
	chew = { { 0, "exhale", 1 } },
	eat = { { 0, "exhale", 1 } },
	rip = { { 0.05, "growl", 1.4, 0.85 }, { 0.3, "crack", 0.5 } },
	split = { { 0.05, "growl", 1.4, 0.85 }, { 0.3, "crack", 0.5 } },
	toss = { { 0.05, "growl", 1 }, { 0.3, "swing", 1.3, 0.75 } },
	shed = { { 0.28, "swing", 1.2, 0.8 } },
}
function Spider.hear(from: Instance, kind: string, volume: number, pitch: number?)
	local list = (SOUNDS :: any)[kind]
	local sound = Instance.new("Sound")
	sound.Name, sound.SoundId, sound.Volume = "SpiderSound", "rbxassetid://" .. list[math.random(#list)], volume
	sound.PlaybackSpeed = (pitch or 1) * (0.93 + math.random() * 0.14) -- каждый раз чуть другой
	sound.RollOffMode, sound.RollOffMinDistance, sound.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 14, 180
	sound.Parent = from
	sound:Play()
	game:GetService("Debris"):AddItem(sound, 7)
	return sound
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

-- Где сейчас все палки. base - опора под монстром, лицом вперёд, верх от опоры; pose.target - куда тянутся шип и кисти;
-- pose.mode - чем держит добычу (arms или spike), pose.from и pose.held - откуда её подхватил и насколько уже подтянул к себе;
-- pose.block и pose.clear - проверки стен, pose.lag - отставание от рывков тела; feet - шесть мест концов ног и рук в мире; pose - поза; clock - время
function Spider.solve(base: CFrame, feet: { Vector3 }, pose: { [string]: any }, clock: number): ({ [string]: CFrame }, { Vector3 })
	local out: { [string]: CFrame }, ends = {}, {}
	local breath = math.sin(clock * 1.9) * 0.07
	local body = base * C(0, Spider.BODY + pose.y + breath, pose.z) * A(0, rad(pose.yaw), 0) * A(rad(pose.pitch), 0, rad(pose.roll))
	local block, lag = pose.block, pose.lag or Vector3.zero
	body += lag * 0.22
	local mode, target = pose.mode, pose.target or base * V(0, 5, -9)
	if pose.reach > 0 then -- тянется за добычей всем телом
		local way = target - body * V(0, -1.6, -2.5)
		body += way.Unit * math.clamp(way.Magnitude - 7.4, 0, 3.5) * pose.reach
	end
	if block then -- ни пасть, ни добыча перед ней не входят в стену
		local front = body * V(0, 0, if mode then -8.4 else -5.4)
		body += block(body.Position, front, 0.2) - front
	end
	-- Тело тянется за ногами: ни одна не отрывается от опоры оттого, что не достаёт
	for _ = 1, 3 do
		for index, info in Spider.LIMBS do
			local way = feet[index] - (body * (info.hip + info.out * 0.8))
			local lack = way.Magnitude - (info.a + info.b - 0.3)
			if lack > 0 and pose.curl < 0.05 and (index < 5 or not mode and pose.al + pose.ar + pose.reach < 0.05) then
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
	local viewing, spun = pose.viewing or 0, 0 -- от первого лица вся верхняя рука поворачивается за взглядом, тело стоит: pose.view, pose.spun
	if viewing > 0.001 then
		spun = pose.spun * viewing
		local joint = body * C(S)
		frame = joint * A(0, spun, 0) * joint:Inverse() * frame
	end
	local wrist, way = frame * pose.w, (frame.Rotation * A(rad(pose.head * 0.5), rad(pose.look * 0.4), 0) * pose.d).Unit
	if viewing > 0.001 then
		way = way:Lerp(pose.view, viewing).Unit
	end
	if pose.aim > 0.001 then
		local straight = target - shoulder
		straight = if straight.Magnitude > 0.1 then straight.Unit else way
		wrist = wrist:Lerp(target - straight * Spider.DEEP, pose.aim)
		way = way:Lerp(straight, pose.aim).Unit
	end
	wrist += lag * (1 - pose.aim)
	if block then -- ни запястье, ни остриё не входят в стену
		wrist = block(shoulder, wrist, 0.7)
		local tip = wrist + way * (PRONG + 0.6)
		wrist += (block(wrist, tip, 0.1) - tip) * (1 - pose.aim)
	end
	local elbow
	elbow, wrist = joint(pose, "top", shoulder, wrist, UPPER, FORE, body.Rotation * A(0, spun, 0) * V(0, 0.7, 1))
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
	-- Добыча: на шипе насквозь или в руках, лицом к пасти. Кисти ставятся от неё, поэтому держат крепко
	local grip = if mode == "arms" then body * C(pose.h) * A(0, 0, rad(90 * pose.lay)) * A(0, math.pi, 0) else CFrame.lookAt(wrist + way * Spider.DEEP, wrist, body.UpVector)
	if pose.from then
		grip = pose.from:Lerp(grip, pose.held)
	end
	out.Grip = grip
	if mode == "arms" then -- половины: верхняя у левой кисти, нижняя у правой
		local apart = body.RightVector * (2.4 * pose.tear)
		out.HalfA, out.HalfB = grip - apart, grip + apart
	else -- половины расходятся вместе с долями шипа
		local pivot = C(wrist + way * 0.3)
		out.HalfA = pivot * CFrame.fromAxisAngle(way:Cross(tall), rad(40 * pose.open)) * pivot:Inverse() * grip
		out.HalfB = pivot * CFrame.fromAxisAngle(way:Cross(tall), rad(-34 * pose.open)) * pivot:Inverse() * grip
	end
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
		local weight, holding, half = 0, index > 4 and mode == "arms", if index == 5 then out.HalfA else out.HalfB
		local sign = if index == 5 then 1 else -1
		if holding then
			weight = 1
			foot = half * V(1.35 * sign, 0.35, -0.2):Lerp(V(0, if index == 5 then 1.1 else -1.2, -0.75), pose.lay)
		elseif index > 4 then
			local busy = if index == 5 then pose.al else pose.ar
			weight = math.max(busy, pose.reach)
			foot = foot:Lerp(base * (if index == 5 then pose.l else pose.r), busy):Lerp(target - body.RightVector * (1.35 * sign), pose.reach) + lag * (0.6 * busy * (1 - pose.reach))
			if block and weight > 0 then
				foot = block(body.Position, foot, 0.9 * weight)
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
		local knee, tip
		if holding then
			knee, tip = bend(knuckle, foot, info.a, info.b, body.Rotation * info.pole)
		else
			knee, tip = joint(pose, index, knuckle, foot, info.a, info.b, body.Rotation * info.pole)
		end
		out["Coxa" .. index], out["Femur" .. index], out["Tibia" .. index] = rod(hip, knuckle), rod(knuckle, knee), rod(knee, tip)
		out["Knuckle" .. index], out["Knee" .. index], out["Toe" .. index] = CFrame.new(knuckle), CFrame.new(knee), CFrame.new(tip)
		ends[index] = tip
		for finger = 1, 3 do -- палец к точке, за которую держится: врозь, во все стороны
			local claws = pose.claws and pose.claws[index]
			local toward = if claws then claws[finger] else base.Rotation * (A(0, rad((finger - 2) * 120 + (if info.rest.X > 0 then -60 else 60)), 0) * V(0, -0.55, -0.84))
			if holding then -- обхватывают добычу
				local y = (half:PointToObjectSpace(tip)).Y
				toward = (half * V(-0.5 * sign * (1 - pose.lay), y + (finger - 2) * 0.5, 0.3) - tip).Unit
			elseif weight > 0 then -- кисть в воздухе: раскрыта вперёд
				local open = (base.Rotation * A(0, rad((finger - 2) * -42), 0)).LookVector - base.UpVector * 0.25
				toward = toward:Lerp(open, weight).Unit
			end
			out[`Finger{index}{finger}`] = rod(tip, tip + toward * (if index > 4 then Spider.FINGER else Spider.TOE))
		end
	end
	return out, ends
end
-- Повороты костей для кожи. Палкам не важно, как они закручены вокруг своей оси, а шарики суставов вовсе не поворачиваются, и
-- кожа от этого скручивалась бы. Поэтому поворот идёт по цепочке от тела: каждая кость только наклоняется вслед за своей палкой,
-- а сустав берёт середину между соседями. Меняет parts
local function tilt(turn: CFrame, from: Vector3, to: Vector3): CFrame -- довернуть turn так, чтобы from смотрел вдоль to
	local now = turn * from
	local axis, along = now:Cross(to), now:Dot(to)
	if axis.Magnitude < 1e-5 then
		return turn
	end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, along)) * turn
end
local function tip(parts: { [string]: CFrame }): (CFrame, Vector3) -- шип целиком
	local way = (parts.Prong1.YVector + parts.Prong2.YVector + parts.Prong3.YVector).Unit
	local x = parts.Prong1.XVector
	x = (x - way * x:Dot(way)).Unit
	return CFrame.fromMatrix(Vector3.zero, x, way, x:Cross(way)), way
end
function Spider.flesh(parts: { [string]: CFrame }, bind: { [string]: CFrame })
	local function turnOf(name: string): CFrame -- насколько палка повёрнута от позы сшивания
		return parts[name].Rotation * bind[name].Rotation:Inverse()
	end
	local function put(name: string, turn: CFrame)
		parts[name] = CFrame.new(parts[name].Position) * turn * bind[name].Rotation
	end
	local function follow(turn: CFrame, name: string): CFrame
		local result = tilt(turn, bind[name].YVector, parts[name].YVector)
		put(name, result)
		return result
	end
	local chest = turnOf("Chest")
	local upper = follow(turnOf("Spine"), "Upper")
	put("Shoulder", turnOf("Spine"):Lerp(upper, 0.5))
	local fore = follow(upper, "Fore")
	put("Elbow", upper:Lerp(fore, 0.5))
	-- Шип крутится вокруг себя вместе с предплечьем: доли одинаковые, на вид это незаметно
	local now, way = tip(parts)
	local sewn, before = tip(bind)
	local spike = tilt(fore, before, way)
	put("Wrist", fore:Lerp(spike, 0.5))
	local roll, wrist = spike * (now * sewn:Inverse()):Inverse(), parts.Wrist.Position
	for index = 1, 3 do
		local prong = parts["Prong" .. index]
		parts["Prong" .. index] = CFrame.new(wrist) * roll * CFrame.new(-wrist) * prong
	end
	for index = 1, 4 do
		follow(follow(turnOf("Maw"), "Jaw" .. index), "Fang" .. index)
	end
	for index = 1, 6 do
		local coxa = follow(if index == 3 or index == 4 then turnOf("Hips") else chest, "Coxa" .. index)
		local femur = follow(coxa, "Femur" .. index)
		put("Knuckle" .. index, coxa:Lerp(femur, 0.5))
		local tibia = follow(femur, "Tibia" .. index)
		put("Knee" .. index, femur:Lerp(tibia, 0.5))
		local a, b, c = "Finger" .. index .. 1, "Finger" .. index .. 2, "Finger" .. index .. 3
		local foot = tilt(tibia, (bind[a].YVector + bind[b].YVector + bind[c].YVector).Unit, (parts[a].YVector + parts[b].YVector + parts[c].YVector).Unit)
		put("Toe" .. index, tibia:Lerp(foot, 0.5))
		for _, name in { a, b, c } do
			follow(foot, name)
		end
	end
end

-- Кожа: одна сетка, кости которой стоят на палках. place - место сетки относительно точки на полу; по bones двигают кости:
-- bone.Transform = before * место палки относительно корня * after
function Spider.skin(mesh: BasePart, bind: { [string]: CFrame }): (CFrame, { [string]: { bone: Bone, before: CFrame, after: CFrame } }, number)
	local rests: { [string]: { bone: Bone, rest: CFrame } } = {}
	for _, item in mesh:GetDescendants() do
		if item:IsA("Bone") and bind[item.Name] then
			local rest, above = item.CFrame, item.Parent
			while above and above:IsA("Bone") do
				rest, above = above.CFrame * rest, above.Parent
			end
			rests[item.Name] = { bone = item, rest = rest }
		end
	end
	if not (rests.Hips and rests.Tibia1 and rests.Tibia2) then
		return CFrame.identity, {}, 0
	end
	local function frame(a: Vector3, b: Vector3, c: Vector3): CFrame
		return CFrame.lookAt(a, b, (c - a).Unit)
	end
	local place = frame(bind.Hips.Position, bind.Tibia1.Position, bind.Tibia2.Position) * frame(rests.Hips.rest.Position, rests.Tibia1.rest.Position, rests.Tibia2.rest.Position):Inverse()
	local bones, count = {}, 0
	for name, item in rests do
		local seat = place * item.rest
		bones[name] = { bone = item.bone, before = (CFrame.new(0, -Spider.STAND, 0) * seat):Inverse(), after = bind[name]:Inverse() * seat }
		count += 1
	end
	return place, bones, count
end

return Spider
