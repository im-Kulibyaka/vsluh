--!strict
-- Поза четвероногого монстра «Гончая»: где лапы, хвост и шея в этот миг. Считается от середины тела, вперёд -Z.
-- Детали собирает live/beast.luau, двигает src/client/Beast.
local Beast = {}

Beast.STAND = 5.4 -- высота середины тела над землёй
Beast.THIGH, Beast.SHIN = 2.6, 2.7
-- 1, 2 - передние, 3, 4 - задние; нечётные правые. ankle - пятка относительно пальцев, trot и gallop - когда шагает (доля круга)
local LEGS = {
	{ hip = Vector3.new(1.15, -0.5, -2.7), stand = Vector3.new(1.55, 0, -3.1), ankle = Vector3.new(0, 1.15, 0.45), pole = Vector3.new(0.25, 0, 1), trot = 0, gallop = 0 },
	{ hip = Vector3.new(-1.15, -0.5, -2.7), stand = Vector3.new(-1.55, 0, -3.1), ankle = Vector3.new(0, 1.15, 0.45), pole = Vector3.new(-0.25, 0, 1), trot = 0.5, gallop = 0.12 },
	{ hip = Vector3.new(0.95, -0.25, 2.9), stand = Vector3.new(1.45, 0, 3.2), ankle = Vector3.new(0, 1.7, 1), pole = Vector3.new(0.3, 0, -1), trot = 0.5, gallop = 0.5 },
	{ hip = Vector3.new(-0.95, -0.25, 2.9), stand = Vector3.new(-1.45, 0, 3.2), ankle = Vector3.new(0, 1.7, 1), pole = Vector3.new(-0.3, 0, -1), trot = 1, gallop = 0.62 },
}
Beast.LEGS = LEGS

-- Палочка от a до b: ось Y вдоль неё, острым концом к b
function Beast.rod(a: Vector3, b: Vector3): CFrame
	local up = (b - a).Unit
	local right = if math.abs(up.Z) < 0.95 then up:Cross(Vector3.zAxis).Unit else up:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix((a + b) / 2, right, up)
end
function Beast.stand(leg: number): Vector3
	return LEGS[leg].stand - Vector3.new(0, Beast.STAND, 0)
end
-- Шаг: part - доля круга, на земле 0.4 круга. run 0 - рысь, 1 - галоп. half - половина размаха вдоль хода
function Beast.step(leg: number, phase: number, half: Vector3, run: number): (Vector3, number) -- второе: насколько лапа в воздухе
	local info = LEGS[leg]
	local turn = (phase + info.trot + (info.gallop - info.trot) * run) % 1
	if turn < 0.4 then
		return half * (1 - turn * 5), 0
	end
	local air = (turn - 0.4) / 0.6
	local smooth = air * air * (3 - 2 * air)
	return half * (smooth * 2 - 1) + Vector3.new(0, math.sin(air * math.pi) * math.min(half.Magnitude * 0.55, 1.9), 0), math.sin(air * math.pi) * math.min(half.Magnitude / 2, 1)
end
-- В прыжке: на взлёте вытянут, в высшей точке поджат, к земле тянет передние лапы вниз. rise 1 - взлёт .. -1 - падение
function Beast.leap(leg: number, rise: number): Vector3
	local side = if leg % 2 == 1 then 1 else -1
	local down, tuck = math.max(-rise, 0), 1 - math.abs(rise)
	if leg <= 2 then
		return Vector3.new(side * 1.3, -3 - down * 1.5 + tuck * 0.5, -5.8 + down * 0.8 + tuck * 1.8)
	end
	return Vector3.new(side * 1.2, -2.9 + tuck * 0.4, 6.2 - down * 3.2 - tuck * 2.4)
end
-- Бедро, голень, ступня и колено до пальцев foot; body - как сейчас повёрнута половина тела
function Beast.leg(leg: number, foot: Vector3, body: CFrame, curl: number?): (CFrame, CFrame, CFrame, CFrame)
	local info = LEGS[leg]
	local heel = CFrame.Angles(-(curl or 0), 0, 0) * info.ankle -- в воздухе ступня подгибается
	local hip, ankle = body * info.hip, foot + heel
	local way = ankle - hip
	local reach = math.clamp(way.Magnitude, 0.9, Beast.THIGH + Beast.SHIN - 0.05)
	local along = way.Unit
	ankle = hip + along * reach
	local near = (Beast.THIGH ^ 2 - Beast.SHIN ^ 2 + reach ^ 2) / (2 * reach)
	local lift = (info.pole - along * info.pole:Dot(along)).Unit
	local knee = hip + along * near + lift * math.sqrt(math.max(Beast.THIGH ^ 2 - near ^ 2, 0))
	return Beast.rod(hip, knee), Beast.rod(knee, ankle), Beast.rod(ankle, ankle - heel), CFrame.new(knee)
end
-- Поворот вокруг точки
function Beast.around(point: Vector3, turn: CFrame): CFrame
	return CFrame.new(point) * turn * CFrame.new(-point)
end

-- Вся поза сразу
export type State = {
	clock: number, phase: number, run: number, bound: number, half: { Vector3 }, ground: { number },
	calm: number, air: number, rise: number, dip: number, bank: number, turn: number, yaw: number, pitch: number, gape: number,
	strike: number?, side: number, whip: number?, -- удар лапой и хвостом: доля от начала до конца
}
local function smooth(value: number, from: number, to: number): number
	local part = math.clamp((value - from) / (to - from), 0, 1)
	return part * part * (3 - 2 * part)
end
local HAUNCH, CHEST, WAIST, NECK, JAW = Vector3.new(0, -0.3, 2.9), Vector3.new(0, 0, -0.6), Vector3.new(0, 0, 1), Vector3.new(0, 0.7, -3.3), Vector3.new(0, 0.55, -5.3)
-- Лапа при ударе: замах вверх и в сторону, потом вниз наискось перед мордой
local SWIPE: { { any } } = { { 0.3, Vector3.new(2.4, 1, -4.4) }, { 0.45, Vector3.new(0.9, -0.4, -7.4) }, { 0.6, Vector3.new(-1.6, -3.9, -6.6) } }
local function swipe(at: number, rest: Vector3, side: number): Vector3
	local last, since = rest, 0
	for _, key in SWIPE do
		local spot = key[2] * Vector3.new(side, 1, 1)
		if at <= key[1] then
			return last:Lerp(spot, smooth(at, since, key[1]))
		end
		last, since = spot, key[1]
	end
	return last:Lerp(rest, smooth(at, since, 1))
end
function Beast.pose(state: State)
	local run, bound, calm, land, clock = state.run, state.bound, state.calm, 1 - state.air, state.clock
	local wave = math.sin(state.phase * 2 * math.pi)
	local breath = math.sin(clock * 1.9)
	local spin, hop, curve = 0, 0, 0
	if state.whip then -- присел в другую сторону, крутанулся, хвост отстаёт дугой
		local at = state.whip
		spin = -0.5 * smooth(at, 0, 0.18) + (math.pi * 2 + 0.5) * smooth(at, 0.15, 0.72)
		hop = math.sin(math.clamp((at - 0.12) / 0.6, 0, 1) * math.pi)
		curve = math.sin(math.clamp((at - 0.1) / 0.8, 0, 1) * math.pi)
	end
	local rear = if state.strike then smooth(state.strike, 0, 0.32) * (1 - smooth(state.strike, 0.36, 0.62)) else 0
	local bob = wave * (0.3 * run + 0.25 * bound) * land
	local high = breath * 0.06 * calm + bob - (0.35 * run + 0.45 * bound) * land + state.dip + hop * 0.9 - rear * 0.2
	local lift = CFrame.new(0, high, 0) * CFrame.Angles(0, spin, 0) * CFrame.Angles(0, 0, state.bank)
		* Beast.around(HAUNCH, CFrame.Angles(wave * (0.05 * run + 0.06 * bound) * land + rear * 0.34, 0, 0))
	-- Позвоночник гнётся: в галопе складывается и вытягивается, в повороте изгибается вбок
	local flex = math.sin((state.phase + 0.06) * 2 * math.pi) * (0.13 * run + 0.15 * bound) * land - 0.1 * state.air * math.abs(state.rise) + 0.14 * state.air * (1 - math.abs(state.rise)) - state.dip * 0.08
	local sway = math.clamp(state.turn * 0.07, -0.22, 0.22) + math.sin(clock * 0.9) * 0.02 * calm
	local front = lift * Beast.around(CHEST, CFrame.Angles(flex + breath * 0.012 * calm, sway, 0))
	local back = lift * Beast.around(WAIST, CFrame.Angles(-flex, -sway, math.sin(clock * 0.9) * 0.025 * calm))
	local low = (0.1 * run + 0.1 * bound) * land -- на бегу шея вытянута вперёд и вниз
	local neck = front * Beast.around(NECK, CFrame.Angles(-flex * 1.25 - wave * 0.05 * run * land - low + state.pitch - rear * 0.25, state.yaw - sway * 0.5, state.yaw * -0.25))
	local legs: { { CFrame } } = {}
	local turned = CFrame.Angles(0, spin, 0)
	for leg = 1, 4 do
		local step, swing = Beast.step(leg, state.phase, state.half[leg], run)
		local foot = Beast.stand(leg) + step + Vector3.new(0, state.ground[leg], 0)
		foot = foot:Lerp(Beast.leap(leg, state.rise), state.air)
		local curl = swing * (0.5 + 0.4 * bound) * land + state.air * (if leg > 2 then 0.9 else 0.35)
		if state.strike and leg == (if state.side > 0 then 1 else 2) then
			foot = swipe(state.strike, foot, state.side)
			curl = rear * 0.8
		end
		if hop > 0 then
			foot = foot * Vector3.new(1 - hop * 0.15, 1, 1 - hop * 0.15) + Vector3.new(0, hop * 1.7, 0)
			curl += hop * 0.6
		end
		legs[leg] = { Beast.leg(leg, turned * foot, if leg <= 2 then front else back, curl) }
	end
	local tails: { CFrame } = {}
	local tail = back
	for index = 1, 10 do
		local joint = Vector3.new(0, 0.35, 3.9 + (index - 1) * 0.85)
		local part = index / 10
		local droop = (-0.075 + part * 0.13) * calm - (0.01 + wave * 0.05 * part) * run * land - math.clamp(state.rise, -1, 1) * state.air * 0.07 + 0.02 * curve
		local side = math.sin(clock * (1.6 + 3 * run) - index * 0.55) * (0.045 + 0.05 * part) * (1 - 0.5 * bound) - math.clamp(state.turn * 0.05, -0.16, 0.16) - curve * (0.07 + 0.06 * part)
		tail *= Beast.around(joint, CFrame.Angles(droop, side, 0))
		tails[index] = tail
	end
	return { front = front, middle = lift, back = back, head = neck, jaw = neck * Beast.around(JAW, CFrame.Angles(-state.gape, 0, 0)), legs = legs, tails = tails }
end

-- Урон от скорости: быстрее 150 - насмерть, медленнее - от base до 85
Beast.DEADLY = 150
function Beast.harm(pace: number, base: number): number
	return if pace >= Beast.DEADLY then math.huge else math.round(base + (85 - base) * math.clamp(pace / Beast.DEADLY, 0, 1) ^ 2)
end

-- Скорость по ползунку 0..100: от 20 до 10000, каждый шаг во столько же раз
Beast.SLOW, Beast.TOP = 20, 10000
function Beast.speed(slider: number): number
	return math.round(Beast.SLOW * (Beast.TOP / Beast.SLOW) ^ (math.clamp(slider, 0, 100) / 100))
end

return Beast
