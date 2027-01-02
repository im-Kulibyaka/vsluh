-- Монстр «Harken»: внешность по видео владельца, движения - как у Organator (углы суставов из src/client/Gait и позы ударов).
-- Здесь только счёт: из углов - где каждая кость. Тело ставит live/harken.luau, двигает src/client/Harken. Оси: земля - ноль высоты, вперёд -Z, вправо +X.
local Harken = {}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad

Harken.STAND = 3 -- высота корня персонажа над землёй
Harken.SIZE = 3 -- обычный размер, во сколько раз крупнее размеров ниже: во весь рост 46 студов, Organator - 31
-- Ползунок размера, 0..100: рост от Locust до пяти Organator
Harken.LOW, Harken.TOP, Harken.USUAL = 26, 155, 32
function Harken.sized(value: number): number
	return Harken.LOW * (Harken.TOP / Harken.LOW) ^ (value / 100) / 15.4
end
local THIGH, SHIN, UPPER, FORE, CLAW = 4.6, 4.6, 5, 5.2, 0.9
local PELVIS = 8.4
local PALM = 1.15 -- от запястья до середины ладони

-- Поза сшивания: кости стоят ровно по осям, у каждой только место. DIR - куда кость смотрит
local BIND: { [string]: Vector3 }, DIR: { [string]: Vector3 } = {}, {}
Harken.BIND = BIND
BIND.Pelvis, BIND.Belly, BIND.Chest = V(0, PELVIS, 0), V(0, 9.5, 0.15), V(0, 11.1, -0.1)
BIND.Neck, BIND.Head, BIND.Jaw = V(0, 12.5, -0.25), V(0, 13.8, -0.5), V(0, 13.95, -0.4)
DIR.Upper, DIR.Fore = V(0.3, -0.94, 0.12).Unit, V(0.1, -0.98, -0.12).Unit
DIR.Hand = DIR.Fore
BIND.Shoulder = V(1.05, 11.75, 0)
BIND.Upper = BIND.Shoulder
BIND.Elbow = BIND.Shoulder + DIR.Upper * UPPER
BIND.Fore = BIND.Elbow
BIND.Hand = BIND.Elbow + DIR.Fore * FORE
-- Пять когтей вокруг кисти, как у захвата: смыкаются к её оси
local function claw(along: Vector3, side: Vector3, index: number, first: number, second: number): (Vector3, Vector3)
	local other, turn = along:Cross(side), index / 5 * math.pi * 2
	local out = side * math.cos(turn) + other * math.sin(turn)
	return along * math.cos(first) + out * math.sin(first), along * math.cos(second) + out * math.sin(second)
end
local function across(way: Vector3): Vector3
	return (Vector3.xAxis - way * way.X).Unit
end
for index = 1, 5 do
	local a, b = claw(DIR.Hand, across(DIR.Hand), index, rad(20), rad(12))
	DIR["Claw" .. index], DIR["Talon" .. index] = a, b
	BIND["Claw" .. index] = BIND.Hand + DIR.Hand * 0.25
	BIND["Talon" .. index] = BIND["Claw" .. index] + a * CLAW
end
-- Две кости от from до goal, сустав в сторону pole
local function bend(from: Vector3, goal: Vector3, a: number, b: number, pole: Vector3): (Vector3, Vector3)
	local way = goal - from
	local along = if way.Magnitude > 1e-4 then way.Unit else -Vector3.yAxis
	local far = math.clamp(way.Magnitude, math.abs(a - b) + 0.4, a + b - 0.04)
	local side = pole - along * pole:Dot(along)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.zAxis
	local near = (a * a - b * b + far * far) / (2 * far)
	return from + along * near + side * math.sqrt(math.max(a * a - near * near, 0)), from + along * far
end
Harken.FEET = { V(-1.5, 0, 0.1), V(1.5, 0, -0.1) } -- левая, правая
for index, name in { "L", "R" } do
	local sign = index * 2 - 3
	local hip = V(0.4 * sign, PELVIS - 0.15, 0)
	local knee, foot = bend(hip, Harken.FEET[index], THIGH, SHIN, V(0.15 * sign, 0, -1))
	BIND["Thigh" .. name], BIND["Knee" .. name], BIND["Shin" .. name], BIND["Toe" .. name] = hip, knee, knee, foot
	DIR["Thigh" .. name], DIR["Shin" .. name] = (knee - hip).Unit, (foot - knee).Unit
end
Harken.DIR = DIR

local function tilt(turn: CFrame, from: Vector3, to: Vector3): CFrame -- довернуть turn так, чтобы from смотрел вдоль to
	local now = turn * from
	local axis = now:Cross(to)
	return if axis.Magnitude < 1e-5 then turn else CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, now:Dot(to))) * turn
end
local DOWN = -Vector3.yAxis
local LEGS = {} -- поворот кости, при котором прямая нога висит вниз: от него отсчитываются углы
for index, name in { "L", "R" } do
	local thigh = tilt(CFrame.identity, DIR["Thigh" .. name], DOWN)
	LEGS[index] = { name = name, role = if index == 1 then "Left" else "Right", hip = BIND["Thigh" .. name] - BIND.Pelvis, thigh = thigh, shin = tilt(thigh, DIR["Shin" .. name], DOWN) }
end
-- Где все кости. base - точка на земле под монстром, лицом вперёд; angles - роль -> { x, y, z } в градусах, ещё Mouth { раскрыта }
-- и Claw { сжаты, растопырены }; Reach { x, y, z, доля } - куда тянется ладонь (студы, от base); ground - насколько выше или ниже земля под левой, правой ногой и рукой; clock - время
function Harken.solve(base: CFrame, angles: { [string]: { number } }, ground: { number }, clock: number, scale: number?): { [string]: CFrame }
	local size = scale or Harken.SIZE
	local out: { [string]: CFrame } = {}
	local function turn(role: string, share: number): CFrame
		local angle = angles[role]
		return if angle then A(rad(angle[1] * share), rad(angle[2] * share), rad(angle[3] * share)) else CFrame.identity
	end
	local pelvis = turn("Root", 1)
	-- Таз стоит так, чтобы нижняя ступня касалась земли
	local legs, high = {}, -math.huge
	for index, leg in LEGS do
		local hip = pelvis * turn(leg.role .. "Hip", 1)
		local shin = hip * turn(leg.role .. "Knee", 1)
		local knee = pelvis * leg.hip + hip * DOWN * THIGH
		local toe = knee + shin * DOWN * SHIN
		legs[index] = { hip = hip, shin = shin, toe = toe }
		high = math.max(high, math.min(ground[index], 0) - toe.Y)
	end
	local heart = V(0, high, 0)
	out.Pelvis = C(heart) * pelvis
	for index, leg in LEGS do
		local name, item = leg.name, legs[index]
		local from = heart + pelvis * leg.hip
		local knee, toe = bend(from, heart + item.toe + V(0, math.max(ground[index] - math.min(ground[1], ground[2], 0), 0), 0), THIGH, SHIN, item.hip * V(0, 0, -1))
		local thigh = tilt(item.hip * leg.thigh, DIR["Thigh" .. name], (knee - from).Unit)
		local shin = tilt(item.shin * leg.shin, DIR["Shin" .. name], (toe - knee).Unit)
		out["Thigh" .. name], out["Shin" .. name] = C(from) * thigh, C(knee) * shin
		out["Knee" .. name], out["Toe" .. name] = C(knee) * thigh:Lerp(shin, 0.5), C(toe) * shin
	end
	local belly = out.Pelvis * C(BIND.Belly - BIND.Pelvis) * turn("Waist", 0.5)
	local chest = belly * C(BIND.Chest - BIND.Belly) * turn("Waist", 0.5)
	local neck = chest * C(BIND.Neck - BIND.Chest) * turn("Neck", 0.5)
	local head = neck * C(BIND.Head - BIND.Neck) * turn("Neck", 0.5)
	out.Belly, out.Chest, out.Neck, out.Head = belly, chest, neck, head
	local mouth, claws = angles.Mouth or { 0 }, angles.Claw or { 0, 0 }
	out.Jaw = head * C(BIND.Jaw - BIND.Head) * A(-rad(math.max(mouth[1] + math.sin(clock * 2.3) * 2, 0)), 0, 0)
	-- Длинная рука; под землю кисть не уходит
	local shoulder = chest * (BIND.Shoulder - BIND.Chest)
	local upper = chest.Rotation * turn("RightShoulder", 1)
	local fore = upper * turn("RightElbow", 1)
	local fist = fore * turn("RightWrist", 1)
	local elbow = shoulder + upper * DIR.Upper * UPPER
	local wrist = elbow + fore * DIR.Fore * FORE
	local aim = fist * DIR.Hand
	local reach = angles.Reach
	local share = if reach then reach[4] else 0
	if share > 0 then -- рука идёт точно к добыче, куда бы ни смотрело тело
		local goal = V(reach[1], reach[2], reach[3]) / size
		local way = (goal - shoulder).Unit
		local pole = elbow - shoulder:Lerp(wrist, 0.5)
		elbow, wrist = bend(shoulder, wrist:Lerp(goal - way * PALM, share), UPPER, FORE, if pole.Magnitude > 0.2 then pole else chest.Rotation * V(0.5, 0, 1))
		upper = tilt(upper, DIR.Upper, (elbow - shoulder).Unit)
		fore = tilt(fore, DIR.Fore, (wrist - elbow).Unit)
		fist = tilt(fist, DIR.Hand, aim:Lerp(way, share).Unit)
		aim = fist * DIR.Hand
	end
	local raise = if share > 0.3 then 0 else ground[3] + math.max(0.7 - wrist.Y, 0.2 - (wrist + aim * 2.4).Y)
	if raise > 0 then
		local pole = elbow - shoulder:Lerp(wrist, 0.5)
		elbow, wrist = bend(shoulder, wrist + V(0, raise, 0), UPPER, FORE, if pole.Magnitude > 0.2 then pole else chest.Rotation * V(0.5, 0, 1))
		upper = tilt(upper, DIR.Upper, (elbow - shoulder).Unit)
		fore = tilt(fore, DIR.Fore, (wrist - elbow).Unit)
	end
	out.Shoulder, out.Upper, out.Elbow = C(shoulder) * chest.Rotation:Lerp(upper, 0.5), C(shoulder) * upper, C(elbow) * upper:Lerp(fore, 0.5)
	out.Fore, out.Hand = C(elbow) * fore, C(wrist) * fist
	local side = fist * across(DIR.Hand)
	local first, second = rad(20 + 38 * claws[1] + 32 * claws[2]), rad(12 - 52 * claws[1] + 34 * claws[2])
	for index = 1, 5 do
		local twitch = math.sin(clock * 3.1 + index * 2.4) * 0.07 * (1 - claws[1])
		local a, b = claw(aim, side, index, first + twitch, second + twitch * 2)
		local root = wrist + aim * 0.25
		local near = tilt(fist, DIR["Claw" .. index], a)
		out["Claw" .. index], out["Talon" .. index] = C(root) * near, C(root + a * CLAW) * tilt(near, DIR["Talon" .. index], b)
	end
	for name, place in out do
		out[name] = base * (C(place.Position * size) * place.Rotation)
	end
	return out
end
-- Середина ладони между когтями: здесь держит добычу
function Harken.palm(parts: { [string]: CFrame }, scale: number?): Vector3
	return parts.Hand * (DIR.Hand * PALM * (scale or Harken.SIZE))
end
-- Кожа: bone.Transform = before * место кости относительно корня * after
function Harken.skin(mesh: BasePart, scale: number?): (CFrame, { [string]: { bone: Bone, before: CFrame, after: CFrame } }, number)
	local size = scale or Harken.SIZE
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
	if not (rests.Pelvis and rests.Head and rests.Hand) then
		return CFrame.identity, {}, 0
	end
	local function frame(a: Vector3, b: Vector3, c: Vector3): CFrame
		return CFrame.lookAt(a, b, (c - a).Unit)
	end
	local place = C(BIND.Pelvis * (size - 1)) * frame(BIND.Pelvis, BIND.Hand, BIND.Head) * frame(rests.Pelvis.rest.Position, rests.Hand.rest.Position, rests.Head.rest.Position):Inverse()
	local bones, count = {}, 0
	for name, item in rests do
		local seat = place * item.rest
		bones[name] = { bone = item.bone, before = (C(0, -Harken.STAND, 0) * seat):Inverse(), after = C(-BIND[name] * size) * seat }
		count += 1
	end
	return place, bones, count
end

return Harken
