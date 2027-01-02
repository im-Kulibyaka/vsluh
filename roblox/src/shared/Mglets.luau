-- Монстр «Мглец» из «Мглистого лога»: сгорбленный зверь из мокрой коры на четырёх длинных ногах, бледное лицо раскрывается вертикальным швом из зубов.
-- Здесь только счёт: где каждая кость. Ум и тело - live/valley.luau, движение - src/client/Mglets. Земля - ноль высоты, вперёд -Z, вправо +X.
local Mglets = {}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles

Mglets.STAND = 3 -- высота корня над землёй
Mglets.SIZE = 1.25 -- во сколько раз крупнее размеров ниже: в холке 11 студов
local BIND: { [string]: Vector3 }, DIR: { [string]: Vector3 } = {}, {}
Mglets.BIND, Mglets.DIR = BIND, DIR
BIND.Pelvis, BIND.Belly, BIND.Chest = V(0, 6.6, 2.5), V(0, 7.1, 1), V(0, 7.9, -0.9)
BIND.Neck, BIND.Throat, BIND.Head = V(0, 8.2, -2.1), V(0, 7.75, -3.55), V(0, 7.4, -4.9)
Mglets.EYE = V(0.285, 0.1, -0.97) -- глаз от оси своей половины лица, вбок от середины
BIND.JawL, BIND.JawR = V(-0.03, 7.4, -5.0), V(0.03, 7.4, -5.0)
-- Ноги: имя, откуда растёт, место, куда гнётся колено, длины двух костей, где стоит кисть (ступня), место в круге шага, пальцы:
-- куда смотрит (градусы от «вперёд», плюс - вправо), длины двух косточек. Пальцы длинные, передние как на руке - ими он хватает и лезет
local WRIST = 0.52 -- кисть приподнята над землёй: стоит на пальцах
local HAND = { { -17, 0.62, 1.02 }, { 8, 0.68, 1.12 }, { 34, 0.6, 1 }, { -122, 0.42, 0.8 } }
local PAW = { { -24, 0.5, 0.86 }, { 20, 0.5, 0.86 }, { 172, 0.34, 0.66 } }
local LEGS = {
	{ name = "FL", side = -1, from = "Chest", hip = V(-0.95, 7.9, -1.1), pole = V(-0.75, 0.25, 0.9), a = 4.5, b = 4.7, foot = V(-1.9, WRIST, -2.2), phase = 0, digits = HAND },
	{ name = "FR", side = 1, from = "Chest", hip = V(0.95, 7.9, -1.1), pole = V(0.75, 0.25, 0.9), a = 4.5, b = 4.7, foot = V(1.9, WRIST, -2.2), phase = 0.5, digits = HAND },
	{ name = "BL", side = -1, from = "Pelvis", hip = V(-0.7, 6.5, 2.5), pole = V(-0.5, 0.1, -1), a = 3.8, b = 4.1, foot = V(-1.5, WRIST, 3.4), phase = 0.55, digits = PAW },
	{ name = "BR", side = 1, from = "Pelvis", hip = V(0.7, 6.5, 2.5), pole = V(0.5, 0.1, -1), a = 3.8, b = 4.1, foot = V(1.5, WRIST, 3.4), phase = 0.05, digits = PAW },
}
Mglets.LEGS, Mglets.WRIST = LEGS, WRIST
local function bend(from: Vector3, goal: Vector3, a: number, b: number, pole: Vector3): (Vector3, Vector3)
	local way = goal - from
	local along = if way.Magnitude > 1e-4 then way.Unit else -Vector3.yAxis
	local far = math.clamp(way.Magnitude, math.abs(a - b) + 0.4, a + b - 0.03)
	local side = pole - along * pole:Dot(along)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.zAxis
	local near = (a * a - b * b + far * far) / (2 * far)
	return from + along * near + side * math.sqrt(math.max(a * a - near * near, 0)), from + along * far
end
-- Палец: way - куда смотрит, axis - вокруг чего сгибается, up и down - наклоны косточек, когда кисть стоит
local RAISE = 0.28
for _, leg in LEGS do
	local knee, foot = bend(leg.hip, leg.foot, leg.a, leg.b, leg.pole)
	BIND["Thigh" .. leg.name], BIND["Shin" .. leg.name], BIND["Foot" .. leg.name] = leg.hip, knee, foot
	DIR["Thigh" .. leg.name], DIR["Shin" .. leg.name] = (knee - leg.hip).Unit, (foot - knee).Unit
	leg.fingers = {}
	for index, digit in leg.digits do
		local yaw = math.rad(digit[1]) * (if leg.side < 0 then -1 else 1) -- левая кисть - зеркало правой
		local way = V(math.sin(yaw), 0, -math.cos(yaw))
		local axis = way:Cross(Vector3.yAxis) -- поворот в плюс поднимает палец
		local down = math.asin(math.min((WRIST - 0.08 + digit[2] * math.sin(RAISE)) / digit[3], 0.98))
		local root, first = way * 0.14, way * math.cos(RAISE) + Vector3.yAxis * math.sin(RAISE)
		local second = way * math.cos(down) - Vector3.yAxis * math.sin(down)
		local name = leg.name .. index
		BIND["Claw" .. name], BIND["Nail" .. name] = foot + root, foot + root + first * digit[2]
		DIR["Claw" .. name], DIR["Nail" .. name] = first, second
		leg.fingers[index] = { name = name, root = root, axis = axis, bone = first * digit[2], long = digit[3] }
	end
end
local function tilt(from: Vector3, to: Vector3): CFrame
	local axis = from:Cross(to)
	return if axis.Magnitude < 1e-5 then CFrame.identity else CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, from:Dot(to)))
end
-- Ступня по кругу шага, когда никто не сказал, где ей стоять (снимки модели)
local function stepped(leg, index: number, now): CFrame
	local stand = 0.66 - 0.24 * now.pace
	local part = (now.phase + leg.phase) % 1
	local along, high
	if part < stand then
		along, high = 0.5 - part / stand, 0
	else
		local fly = (part - stand) / (1 - stand)
		along, high = -0.5 + fly * fly * (3 - 2 * fly), math.sin(fly * math.pi)
	end
	return C(leg.foot + V(0, high * (1.1 + 0.9 * now.pace) * now.moving, -along * now.stride * now.moving))
end

-- Где все кости. base - земля под монстром лицом вперёд. Длины в студах без SIZE. now:
-- feet[i] - где кисть или ступня (в осях base), curl[i] - согнуты ли пальцы (0 стоят, 1 сжаты, меньше нуля растопырены);
-- phase, pace 0..1 (шаг .. галоп), moving - ход; drop - присел, pitch, roll - наклон тела; rear 0..1 - на дыбах, mouth 0..1,
-- look { вверх, вбок }, twist - наклон головы вбок, biting 0..1 - голова тянется к точке bite (в осях base), breath - как часто дышит
function Mglets.solve(base: CFrame, now: { [string]: any }, clock: number): { [string]: CFrame }
	local size = Mglets.SIZE
	local out: { [string]: CFrame } = {}
	local pace, rear = now.pace, now.rear
	local turn = now.phase * 2 * math.pi
	local breath = math.sin(now.breath or clock * 1.7)
	local bob = math.sin(turn * 2) * (0.08 + 0.3 * pace) * now.moving
	local rock = now.pitch + math.sin(turn + 0.6) * 0.17 * pace * now.moving + rear * 0.62
	local sink = now.drop + rear * 1.1
	local pelvis = C(BIND.Pelvis + V(math.sin(turn) * 0.14 * now.moving, bob - sink, 0)) * A(rock, math.cos(turn) * 0.07 * now.moving, now.roll + math.sin(turn) * 0.06 * now.moving)
	local belly = pelvis * C(BIND.Belly - BIND.Pelvis) * A(-rock * 0.3 + rear * 0.25, -math.cos(turn) * 0.08 * now.moving, 0)
	local chest = belly * C((BIND.Chest - BIND.Belly) + V(0, breath * 0.05, 0)) * A(-rock * 0.3 + rear * 0.25 + breath * 0.025, -math.cos(turn) * 0.08 * now.moving, math.sin(clock * 0.9) * 0.02)
	local up, side = now.look[1], now.look[2]
	local sway = math.sin(clock * 1.1) * 0.05
	local neck = chest * C(BIND.Neck - BIND.Chest) * A(up * 0.35 - rear * 0.5 - rock * 0.3, side * 0.35 + sway, 0)
	local throat = neck * C(BIND.Throat - BIND.Neck) * A(up * 0.35 - rear * 0.3, side * 0.35, sway + now.twist * 0.3)
	local head = throat * C(BIND.Head - BIND.Throat) * A(up * 0.3, side * 0.3, now.twist * 0.7 + math.sin(clock * 0.7) * 0.1)
	if now.biting > 0 and now.bite then -- шея вытягивается, пасть накрывает цель
		local from = neck.Position
		local way = now.bite - from
		local goal = now.bite - (if way.Magnitude > 0.1 then way.Unit else -Vector3.zAxis) * 1.25
		local long = math.clamp((goal - from).Magnitude / 2.9, 1, 1.45)
		local middle, tip = bend(from, goal, 1.55 * long, 1.4 * long, V(0, 1, 0.2))
		local function face(a, b)
			local to = b - a
			return CFrame.lookAt(a, b, if math.abs(to.Unit.Y) > 0.97 then Vector3.zAxis else Vector3.yAxis)
		end
		neck = neck:Lerp(face(from, middle), now.biting)
		throat = throat:Lerp(face(middle, tip), now.biting)
		head = head:Lerp(face(tip, now.bite) * A(0, 0, now.twist), now.biting)
	end
	out.Pelvis, out.Belly, out.Chest, out.Neck, out.Throat, out.Head = pelvis, belly, chest, neck, throat, head
	local open = math.max(breath, 0) * 0.025 + now.mouth * 0.95
	out.JawL, out.JawR = head * C(BIND.JawL - BIND.Head) * A(now.mouth * 0.12, open, 0), head * C(BIND.JawR - BIND.Head) * A(now.mouth * 0.12, -open, 0)
	local body = { Chest = chest, Pelvis = pelvis }
	for index, leg in LEGS do
		local foot = if now.feet then now.feet[index] else stepped(leg, index, now)
		if leg.from == "Chest" and rear > 0 and not now.feet then -- передние в воздухе
			foot = foot:Lerp(C(chest * (leg.hip - BIND.Chest) + V(leg.pole.X * 2, -3.2, -4.4)) * A(0.9, 0, 0), rear)
		end
		local hip = body[leg.from] * (leg.hip - BIND[leg.from])
		local knee, toe = bend(hip, foot.Position, leg.a, leg.b, leg.pole)
		out["Thigh" .. leg.name] = C(hip) * tilt(DIR["Thigh" .. leg.name], (knee - hip).Unit)
		out["Shin" .. leg.name] = C(knee) * tilt(DIR["Shin" .. leg.name], (toe - knee).Unit)
		local hand = C(toe) * foot.Rotation
		out["Foot" .. leg.name] = hand
		local curl = if now.curl then now.curl[index] else 0
		for number, finger in leg.fingers do
			local flex = curl + math.sin(clock * 2.3 + number * 1.7 + index) * 0.03
			local first = hand * C(finger.root) * CFrame.fromAxisAngle(finger.axis, -flex * 0.75)
			out["Claw" .. finger.name] = first
			out["Nail" .. finger.name] = first * C(finger.bone) * CFrame.fromAxisAngle(finger.axis, -flex * 0.85)
		end
	end
	for name, place in out do
		out[name] = base * (C(place.Position * size) * place.Rotation)
	end
	return out
end

-- Расправа и удары по кадрам: одинаково считают сервер (урон) и устройства (движение). t - секунд от начала, lift - на сколько земля под
-- жертвой выше, чем под монстром (без SIZE). Возвращает, что поверх обычной позы: позу, кисти, куда кусает, где жертва:
-- prey = { kind = "lie" (прижата к земле), "hold" (поднята в руках лицом к нему, at - место в осях base) или "carry" (в пасти), into 0..1 }
Mglets.BITES, Mglets.FEED = { 0.55, 1, 1.6 }, 3.6 -- укусы лежащего; последний убивает
Mglets.LIE = V(0, 1, -7.4) -- где середина лежащего тела, студы
Mglets.SHAKES = { 0.3, 0.6, 0.9, 1.2 }
Mglets.FACE = { grab = 0.16, scream = 0.95, bite = 1.42, throw = 2.5, last = 3.3 } -- поднял к лицу, смотрит, раскрылся, сомкнулся
Mglets.RAM, Mglets.KNOCKS = 0.26, { 0.3, 0.62, 0.94 } -- когда удар приходится в дверь
local HOLD = V(0, 4.9, -5.7) -- где середина поднятой жертвы (без SIZE)
local function ease(value: number): number
	value = math.clamp(value, 0, 1)
	return value * value * (3 - 2 * value)
end
local function grips(at: Vector3, weight: number): { { any } } -- кисти сжимают бока того, кто в точке at
	local hands = {}
	for index, side in { -1, 1 } do
		hands[index] = { C(at + V(0.72 * side, 0.1, 0.25)) * A(0, 0, -side * math.pi / 2) * A(0.1, 0, 0), weight }
	end
	return hands
end
function Mglets.clip(name: string, t: number, lift: number): { [string]: any }?
	if name == "face" then
		local cue = Mglets.FACE
		local raise = ease((t - 0.1) / 0.6)
		local scream = ease((t - cue.scream) / 0.1)
		local lunge = ease((t - cue.bite + 0.14) / 0.14)
		local tear = ease((t - cue.bite) / 0.1) * (1 - ease((t - cue.throw) / 0.15))
		local swing = math.sin((t - cue.bite) * 15) * tear
		local at = HOLD + V(swing * 0.55, (2.5 + lift - HOLD.Y) * (1 - raise) + math.abs(swing) * 0.15, 0)
		local head = at + V(0, 1.2, 0)
		local away = (V(0, 8.6, -1.4) - head).Unit
		local gone = ease((t - cue.throw) / 0.12)
		local now: { [string]: any } = {
			drop = 1.1, pitch = -0.02, rear = 0.34 + 0.12 * scream, roll = swing * 0.1,
			mouth = if t < cue.scream then 0.05 * math.max(math.sin(t * 40), 0) * ease((t - 0.6) / 0.2) elseif t < cue.bite then scream else 1 - 0.72 * ease((t - cue.bite) / 0.07) + gone * 0.5,
			biting = ease((t - 0.08) / 0.3) * (1 - gone), bite = head + away * (1.5 - 0.35 * scream) * (1 - lunge),
			-- сперва медленно наклоняет голову, разглядывая; крича, трясёт ею
			twist = if t < cue.scream then 0.95 * ease((t - 0.2) / 0.7) elseif t < cue.bite then 0.95 * (1 - scream) + math.sin(t * 61) * 0.16 else math.sin((t - cue.bite) * 30) * 0.4 * tear,
			look = { -0.5 + 1.2 * gone, swing * 0.8 },
			feet = grips(at, ease(t / cue.grab) * (1 - ease((t - cue.throw - 0.25) / 0.3))), grip = 0.75 - gone,
		}
		now.prey = { kind = "hold", into = ease(t / cue.grab), at = at, roll = swing * 0.5 }
		return now
	elseif name == "maul" then
		local now: { [string]: any } = { drop = 3 * ease(t / 0.25), pitch = -0.36 * ease(t / 0.25), mouth = 0.45, biting = 0, twist = 0, look = { -0.75, math.sin(t * 3) * 0.25 } }
		now.bite = V(0, 1.1 + lift, -7.1)
		local final = Mglets.BITES[#Mglets.BITES]
		for index, at in Mglets.BITES do
			local last = index == #Mglets.BITES
			local hold = if last then 0.55 else 0.14
			local pulse = ease((t - at + 0.16) / 0.16) * (1 - ease((t - at - hold) / 0.2))
			now.biting = math.max(now.biting, pulse)
			if t > at - 0.36 and t < at + hold + 0.2 then
				now.bite = V(if last then 0 elseif index % 2 == 0 then 0.35 else -0.35, 1.25 + lift, if last then -7.3 else -6.4)
				now.mouth = if t < at then 1 else 0.18
				now.twist = if t > at and t < at + hold + 0.1 then math.sin((t - at) * 34) * 0.42 else 0 -- рвёт из стороны в сторону
			end
		end
		local roar = ease((t - final - 0.9) / 0.3)
		if roar > 0 then -- поднимает окровавленную морду
			now.drop, now.pitch, now.mouth, now.look = 3 - 1.6 * roar, -0.36 + 0.5 * roar, 0.18 + 0.82 * roar, { -0.75 + 1.7 * roar, 0 }
		end
		local pin = ease(t / 0.2)
		now.feet = {}
		for index, side in { -1, 1 } do
			now.feet[index] = { C(0.85 * side, 2.1 + lift, -6.2) * A(-0.12, -0.2 * side, 0), pin }
		end
		now.grip, now.prey = 0.55, { kind = "lie", into = ease(t / 0.22) }
		return now
	elseif name == "carry" then
		return { drop = 0.5, pitch = 0.1, mouth = 0.34, twist = math.sin(t * 5) * 0.12, look = { 0.35, math.sin(t * 2.3) * 0.2 }, prey = { kind = "carry", into = ease(t / 0.25) } }
	elseif name == "shake" then
		local force = ease(t / 0.15) * (1 - ease((t - 1.3) / 0.25))
		return { drop = 1, pitch = 0.12, mouth = 0.3, twist = math.sin(t * 21) * 0.55 * force, look = { 0.3, math.sin(t * 10.5) * 1.25 * force }, prey = { kind = "carry", into = 1 } }
	elseif name == "ram" then -- обеими руками в дверь, за ними всё тело
		local up, hit = ease(t / 0.16), ease((t - 0.16) / 0.1)
		local weight = up * (1 - ease((t - 0.5) / 0.22))
		local hands = {}
		for index, side in { -1, 1 } do
			hands[index] = { (C(1.5 * side, 8.4, -2.9) * A(0.7, 0, 0)):Lerp(C(0.9 * side, 4.7, -5.1) * A(math.pi / 2 - 0.25, 0, 0), hit), weight }
		end
		return { drop = 1.6, rear = 0.5 * weight * (1 - hit * 0.55), pitch = -0.1 * hit, mouth = 0.5 * up, twist = 0.2, look = { -0.35, 0 }, feet = hands, curl = -0.1 }
	elseif name == "knock" then -- костяшкой, почти вежливо
		local near = 0
		for _, at in Mglets.KNOCKS do
			near = math.max(near, 1 - math.abs(t - at) / 0.13)
		end
		local weight = ease(t / 0.2) * (1 - ease((t - 1.2) / 0.35))
		return { drop = 1.8, mouth = 0, twist = 0.9 * ease(t / 0.5), look = { -0.3, 0 }, feet = { [2] = { C(0.5, 4.9, -4.2 - 0.75 * ease(near)) * A(math.pi / 2, 0, 0), weight } }, curl = 0.8 }
	end
	return nil
end
-- Где жертва: lying - место лежащего (в мире), lifted - поднятого в руках, carried - в пасти (head - голова монстра)
function Mglets.lying(base: CFrame, high: number): CFrame
	return base * C(Mglets.LIE + V(0, high, 0)) * CFrame.fromMatrix(Vector3.zero, -Vector3.xAxis, -Vector3.zAxis, -Vector3.yAxis)
end
function Mglets.lifted(base: CFrame, prey: { [string]: any }): CFrame
	return base * C(prey.at * Mglets.SIZE) * A(0, math.pi, prey.roll or 0)
end
function Mglets.carried(head: CFrame): CFrame -- поперёк туловища между половинами пасти, лицом к монстру
	local mouth = head * (V(0, -0.1, -1.55) * Mglets.SIZE)
	local up = (head.UpVector * 0.6 + Vector3.yAxis * 0.55).Unit
	local back = head.LookVector
	back = (back - up * back:Dot(up)).Unit
	return CFrame.fromMatrix(mouth - up * 0.35, up:Cross(back), up, back)
end

-- Кожа: bone.Transform = before * место кости относительно корня * after
function Mglets.skin(mesh: BasePart): (CFrame, { [string]: { bone: Bone, before: CFrame, after: CFrame } }, number)
	local size = Mglets.SIZE
	local rests: { [string]: { bone: Bone, rest: CFrame } } = {}
	for _, item in mesh:GetDescendants() do
		if item:IsA("Bone") and BIND[item.Name] then
			local rest, above = item.CFrame, item.Parent
			while above and above:IsA("Bone") do
				rest, above = above.CFrame * rest, above.Parent
			end
			rests[item.Name] = { bone = item, rest = rest }
		end
	end
	if not (rests.Pelvis and rests.JawL and rests.ShinFR) then
		return CFrame.identity, {}, 0
	end
	local function frame(a: Vector3, b: Vector3, c: Vector3): CFrame
		return CFrame.lookAt(a, b, (c - a).Unit)
	end
	local place = C(BIND.Pelvis * (size - 1)) * frame(BIND.Pelvis, BIND.ShinFR, BIND.JawL) * frame(rests.Pelvis.rest.Position, rests.ShinFR.rest.Position, rests.JawL.rest.Position):Inverse()
	local bones, count = {}, 0
	for name, item in rests do
		local seat = place * item.rest
		bones[name] = { bone = item.bone, before = (C(0, -Mglets.STAND, 0) * seat):Inverse(), after = C(-BIND[name] * size) * seat }
		count += 1
	end
	return place, bones, count
end
function Mglets.still(): { [string]: any }
	return { stride = 0, phase = 0, pace = 0, moving = 0, drop = 0, pitch = 0, roll = 0, rear = 0, mouth = 0, twist = 0, biting = 0, look = { 0, 0 } }
end

return Mglets
