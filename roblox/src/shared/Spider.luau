-- Скелет монстра «Паук» из палок: четыре длинные ноги, две руки спереди, шея с головой, щупальца у пасти. Здесь только счёт:
-- где стоят концы ног и какая поза в каждый миг каждого движения. Детали собирает live/spider.luau, двигает src/client/Spider.
-- Оси: пол - ноль высоты, вперёд -Z, вправо +X.
local Spider = {}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad

Spider.BODY = 7.4 -- высота тела над полом
Spider.HIT = 0.74 -- через сколько секунд после начала атаки руки бьют
-- Конечности: 1-4 ноги (перёд лево, перёд право, зад лево, зад право), 5-6 руки. hip - откуда растёт, out - куда торчит первая
-- палка, long - длины двух остальных, rest - где стоит, turn - когда шагает, lift - как высоко поднимает
local function limb(hip, out, a, b, rest, walk, run, lift, pole)
	return { hip = hip, out = out, a = a, b = b, rest = rest, walk = walk, run = run, lift = lift, pole = pole }
end
Spider.LIMBS = {
	limb(V(-1.3, 0, -1.7), V(-1.5, -2.1, -0.5), 4.1, 6.9, V(-8, 0, -6), 0.5, 0.5, 2.2, V(-0.5, 1, -0.3)),
	limb(V(1.3, 0, -1.7), V(1.5, -2.1, -0.5), 4.1, 6.9, V(8, 0, -6), 0, 0, 2.2, V(0.5, 1, -0.3)),
	limb(V(-1.2, 0.1, 2.3), V(-1.4, -2, 0.7), 4.1, 6.9, V(-7.8, 0, 6.4), 0.27, 0.08, 2, V(-0.5, 1, 0.3)),
	limb(V(1.2, 0.1, 2.3), V(1.4, -2, 0.7), 4.1, 6.9, V(7.8, 0, 6.4), 0.77, 0.58, 2, V(0.5, 1, 0.3)),
	limb(V(-0.9, -0.5, -2.5), V(-0.35, -1.3, -0.3), 3, 5.4, V(-1.9, 0, -7), 0.66, 0.3, 1.5, V(-0.5, 1, 0.2)),
	limb(V(0.9, -0.5, -2.5), V(0.35, -1.3, -0.3), 3, 5.4, V(1.9, 0, -7), 0.16, 0.8, 1.5, V(0.5, 1, 0.2)),
}
Spider.FEELERS = 9
-- Палки: имя, толщина, длина, цвет. Ось палки - Y
local GREY, YELLOW, GREEN, DARK = Color3.fromRGB(150, 148, 150), Color3.fromRGB(190, 186, 104), Color3.fromRGB(96, 196, 128), Color3.fromRGB(104, 102, 106)
Spider.STICKS = {
	{ "Hips", V(1.9, 1.7, 1.5), GREEN }, { "Spine", V(1.6, 1.9, 1.5), GREEN }, { "Chest", V(2.3, 2, 1.8), GREEN },
	{ "Neck", V(0.95, 2.6, 0.95), GREEN }, { "Nape", V(0.7, 1.1, 0.7), GREEN }, { "Head", V(0.85, 2.7, 0.6), GREEN },
}
for index, info in Spider.LIMBS do
	local arm = index > 4
	local wide = if arm then 0.5 else 0.62
	for _, piece in {
		{ "Coxa", if arm then 0.62 else 0.85, info.out.Magnitude, GREY }, { "Femur", wide, info.a, if arm then YELLOW else GREY }, { "Tibia", wide * 0.8, info.b, if arm then GREEN else YELLOW },
	} do
		table.insert(Spider.STICKS, { piece[1] .. index, V(piece[2], piece[3], piece[2]), piece[4] })
	end
	for finger = 1, if arm then 3 else 0 do
		table.insert(Spider.STICKS, { `Finger{index}{finger}`, V(0.14, 0.9, 0.14), DARK })
	end
end
for index = 1, Spider.FEELERS do
	table.insert(Spider.STICKS, { "Feeler" .. index, V(0.4, 0.8, 0.4), GREY })
	table.insert(Spider.STICKS, { "Tip" .. index, V(0.24, 0.8, 0.24), DARK })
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

-- Движения по видео. Ключ: время и то, что изменилось: y, z - сдвиг тела, pitch - нос вверх, yaw, roll, neck и head - наклоны назад-вверх,
-- look - поворот головы; l и r - где левая и правая кисть (от пола под телом), al и ar - насколько рука слушается движения, а не
-- шагает; curl - ноги поджаты, flare - щупальца врозь. snap - рывок вместо плавного перехода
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
	idle = { -- стоит: ощупывает воздух то левой рукой, то правой, осматривается
		{ 0 },
		{ 0.7, y = 0.35, pitch = 4, neck = 2, head = 5, l = V(-2.8, 2.6, -5.8), r = V(1.6, 0, -6.6), al = 1, ar = 0.6, look = -8 },
		{ 1.5, y = 0.45, pitch = 5, yaw = -3, roll = -2, neck = 3, head = 7, l = V(-4, 3.4, -5.8), r = V(1, 0, -6.2), al = 1, ar = 1, look = -20, flare = 0.3 },
		{ 2.4, y = 0.3, pitch = 3, yaw = -6, roll = -3, neck = 1, head = 2, l = V(-4.9, 2.9, -6.8), r = V(0, 0.3, -7), al = 1, ar = 1, look = -26, flare = 0.2 },
		{ 3.2, y = -0.1, yaw = 2, roll = 2, head = -2, l = V(-3.4, 1, -7), r = V(-1.6, 0.9, -6.6), al = 1, ar = 1, look = 6 },
		{ 4.1, y = -0.2, pitch = -2, yaw = 7, roll = 4, head = 3, l = V(-1.8, 0, -7), r = V(-2.4, 1.1, -6.4), al = 1, ar = 1, look = 24, flare = 0.3 },
		{ 5, y = 0, yaw = 4, roll = 1, head = -1, l = V(-1.9, 0, -7), r = V(0.8, 0.8, -7), al = 1, ar = 1, look = 12 },
		{ 6.2 },
	},
}
Spider.CLIPS = CLIPS
local NUMBERS = { "y", "z", "pitch", "yaw", "roll", "neck", "head", "look", "al", "ar", "curl", "flare" }
local REST = { l = Spider.LIMBS[5].rest, r = Spider.LIMBS[6].rest }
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
	return result
end
-- Смешать две позы
function Spider.blend(a: { [string]: any }, b: { [string]: any }, share: number): { [string]: any }
	local result: { [string]: any } = {}
	for _, key in NUMBERS do
		result[key] = a[key] + (b[key] - a[key]) * share
	end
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

-- Где сейчас все палки. base - пол под монстром, лицом вперёд; feet - шесть мест концов ног и рук в мире; pose - поза; clock - время
function Spider.solve(base: CFrame, feet: { Vector3 }, pose: { [string]: any }, clock: number): ({ [string]: CFrame }, { Vector3 })
	local out: { [string]: CFrame }, ends = {}, {}
	local breath = math.sin(clock * 1.9) * 0.07
	local body = base * C(0, Spider.BODY + pose.y + breath, pose.z) * A(0, rad(pose.yaw), 0) * A(rad(pose.pitch), 0, rad(pose.roll))
	out.Chest = body * C(0, 0.05, -1.75) * A(rad(-6), 0, 0)
	out.Spine = body * C(0, 0.25, 0.1)
	out.Hips = body * C(0, 0.1, 1.9) * A(rad(7), 0, 0)
	-- Шея почти прямо вверх, голова от её верха вперёд
	local neck = body * C(0, 1.15, 0.2) * A(rad(pose.neck + 8 - pose.pitch * 0.35), rad(pose.look * 0.35), rad(-pose.roll * 0.6))
	out.Neck = neck * C(0, 1.3, 0)
	out.Nape = neck * C(0, 3, 0.05)
	out.Head = neck * C(0, 3.5, 0.1) * A(0, rad(pose.look * 0.65), 0) * A(rad(-70 + pose.head + math.sin(clock * 1.3) * 1.5), 0, 0) * C(0, 1.25, 0)
	-- Щупальца у пасти: шевелятся каждое по-своему, flare - врозь
	for index = 1, Spider.FEELERS do
		local angle = (index - 1) / Spider.FEELERS * math.pi * 2
		local wide = if index % 2 == 0 then 0.95 else 0.55
		local wave = math.sin(clock * (2.1 + index * 0.23) + index * 1.9)
		local open = 12 + 38 * pose.flare
		local from = body * C(math.cos(angle) * wide, 0.5 + math.sin(angle) * wide * 0.8, -2.6)
			* A(rad(-90 + math.sin(angle) * open + wave * 9), 0, rad(-math.cos(angle) * open + math.cos(clock * 1.7 + index) * 9))
		out["Feeler" .. index] = from * C(0, 0.4, 0)
		out["Tip" .. index] = from * C(0, 0.8, 0) * A(rad(-wave * 22 * (1 - pose.flare * 0.5) + 14), 0, rad(wave * 14)) * C(0, 0.38, 0)
	end
	for index, info in Spider.LIMBS do
		local foot = feet[index]
		if index > 4 then
			local hand, weight = if index == 5 then pose.l else pose.r, if index == 5 then pose.al else pose.ar
			foot = foot:Lerp(base * hand, weight)
		elseif pose.curl > 0 then -- поджать под себя
			foot = foot:Lerp(base * (info.rest * V(0.34, 0, 0.3)), pose.curl)
		end
		local hip = body * info.hip
		-- Первая палка немного поворачивается за концом ноги
		local usual, now = (body.Rotation * info.out).Unit, (foot - hip)
		now = if now.Magnitude > 1e-3 then now.Unit else usual
		local knuckle = hip + usual:Lerp(now, 0.28).Unit * info.out.Magnitude
		local knee, tip = bend(knuckle, foot, info.a, info.b, body.Rotation * info.pole)
		out["Coxa" .. index], out["Femur" .. index], out["Tibia" .. index] = rod(hip, knuckle), rod(knuckle, knee), rod(knee, tip)
		ends[index] = tip
		for finger = 1, if index > 4 then 3 else 0 do
			local way = (base.Rotation * A(0, rad((finger - 2) * -38), 0)).LookVector
			local lifted = math.clamp((tip.Y - base.Y) / 2, 0, 1) -- поднятая кисть свисает
			out[`Finger{index}{finger}`] = rod(tip, tip + (way + V(0, 0.12 - lifted * 1.4, 0)).Unit * 0.9)
		end
	end
	return out, ends
end
return Spider
