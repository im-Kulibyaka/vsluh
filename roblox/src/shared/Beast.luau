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
function Beast.step(leg: number, phase: number, half: Vector3, run: number): Vector3
	local info = LEGS[leg]
	local turn = (phase + info.trot + (info.gallop - info.trot) * run) % 1
	if turn < 0.4 then
		return half * (1 - turn * 5)
	end
	local air = (turn - 0.4) / 0.6
	local smooth = air * air * (3 - 2 * air)
	return half * (smooth * 2 - 1) + Vector3.new(0, math.sin(air * math.pi) * math.min(half.Magnitude * 0.55, 1.9), 0)
end
-- В прыжке: на взлёте вытянут, к земле тянет передние лапы вниз. rise 1 - взлёт .. -1 - падение
function Beast.leap(leg: number, rise: number): Vector3
	local side = if leg % 2 == 1 then 1 else -1
	if leg <= 2 then
		return Vector3.new(side * 1.3, -3.1 - math.max(-rise, 0) * 1.5, -5.6 + math.max(-rise, 0) * 0.8)
	end
	return Vector3.new(side * 1.2, -2.9, 5.9 - math.max(-rise, 0) * 3.2)
end
-- Бедро, голень, ступня и колено до пальцев foot; body - как сейчас повёрнута половина тела
function Beast.leg(leg: number, foot: Vector3, body: CFrame): (CFrame, CFrame, CFrame, CFrame)
	local info = LEGS[leg]
	local hip, ankle = body * info.hip, foot + info.ankle
	local way = ankle - hip
	local reach = math.clamp(way.Magnitude, 0.9, Beast.THIGH + Beast.SHIN - 0.05)
	local along = way.Unit
	ankle = hip + along * reach
	local near = (Beast.THIGH ^ 2 - Beast.SHIN ^ 2 + reach ^ 2) / (2 * reach)
	local lift = (info.pole - along * info.pole:Dot(along)).Unit
	local knee = hip + along * near + lift * math.sqrt(math.max(Beast.THIGH ^ 2 - near ^ 2, 0))
	return Beast.rod(hip, knee), Beast.rod(knee, ankle), Beast.rod(ankle, ankle - info.ankle), CFrame.new(knee)
end
-- Поворот вокруг точки
function Beast.around(point: Vector3, turn: CFrame): CFrame
	return CFrame.new(point) * turn * CFrame.new(-point)
end

-- Скорость по ползунку 0..100: от 20 до 10000, каждый шаг во столько же раз
Beast.SLOW, Beast.TOP = 20, 10000
function Beast.speed(slider: number): number
	return math.round(Beast.SLOW * (Beast.TOP / Beast.SLOW) ^ (math.clamp(slider, 0, 100) / 100))
end

return Beast
