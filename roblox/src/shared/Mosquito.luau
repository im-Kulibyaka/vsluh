--!strict
-- Поза комара (монстр «Жало»): где лапы, крылья, брюшко и усики в этот миг. Считается относительно середины тела, вперёд -Z.
-- Детали собирает live/stinger.luau, двигает src/client/Stinger.
local Mosquito = {}

Mosquito.STAND = 1.6 -- высота тела над землёй, когда стоит
Mosquito.THIGH, Mosquito.SHIN, Mosquito.CLAW = 1.55, 1.5, 1.05 -- длины частей лапы; голень и коготь - одна прямая
local LOWER = Mosquito.SHIN + Mosquito.CLAW

local ROWS = { -- передняя, средняя и задняя пара: где стоят и как висят в полёте
	{ hip = -0.45, stand = Vector3.new(1.7, 0, -1.9), hang = Vector3.new(0.9, -1.3, -1.3) },
	{ hip = -0.02, stand = Vector3.new(2.3, 0, 0.1), hang = Vector3.new(1.3, -1.8, 0.8) },
	{ hip = 0.4, stand = Vector3.new(1.9, 0, 2.1), hang = Vector3.new(1, -1.4, 2.6) },
}
local function row(leg: number)
	return ROWS[(leg + 1) // 2], if leg % 2 == 1 then 1 else -1
end

-- Палочка от a до b: ось Y вдоль неё, острым концом к b
function Mosquito.rod(a: Vector3, b: Vector3): CFrame
	local up = (b - a).Unit
	local right = if math.abs(up.Z) < 0.95 then up:Cross(Vector3.zAxis).Unit else up:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix((a + b) / 2, right, up)
end
-- Где стопа, если стоит на ровной земле, и где в полёте
function Mosquito.stand(leg: number): Vector3
	local info, side = row(leg)
	return Vector3.new(info.stand.X * side, -Mosquito.STAND, info.stand.Z)
end
function Mosquito.hang(leg: number, clock: number): Vector3
	local info, side = row(leg)
	return Vector3.new(info.hang.X * side, info.hang.Y + math.sin(clock * 3 + leg) * 0.12, info.hang.Z + math.sin(clock * 2.2 + leg * 1.7) * 0.15)
end
-- Шаг: лапы ходят тройками. phase - круги, stride - размах вдоль хода
function Mosquito.step(leg: number, phase: number, stride: Vector3): Vector3
	local turn = (phase + (if ((leg + 1) // 2 + leg) % 2 == 0 then 0.5 else 0)) % 1
	if turn < 0.5 then -- стоит на земле и уходит назад
		return stride * (1 - turn * 4)
	end
	local air = turn * 2 - 1
	return stride * (air * 2 - 1) + Vector3.new(0, math.sin(air * math.pi) * math.min(stride.Magnitude, 1) * 0.7, 0)
end
-- Лапа до стопы: бедро, голень и коготь, сустав коленом вверх
function Mosquito.leg(leg: number, foot: Vector3): (CFrame, CFrame, CFrame, CFrame)
	local info, side = row(leg)
	local hip = Vector3.new(side * 0.33, -0.22, info.hip)
	local way = foot - hip
	local reach = math.clamp(way.Magnitude, LOWER - Mosquito.THIGH + 0.05, LOWER + Mosquito.THIGH - 0.05)
	local along = way.Unit
	foot = hip + along * reach
	local near = (Mosquito.THIGH ^ 2 - LOWER ^ 2 + reach ^ 2) / (2 * reach)
	local pole = Vector3.new(side * 0.5, 1, 0)
	local lift = (pole - along * pole:Dot(along)).Unit
	local knee = hip + along * near + lift * math.sqrt(math.max(Mosquito.THIGH ^ 2 - near ^ 2, 0))
	local ankle = knee + (foot - knee).Unit * Mosquito.SHIN
	return Mosquito.rod(hip, knee), Mosquito.rod(knee, ankle), Mosquito.rod(ankle, foot), CFrame.new(knee)
end
-- Крыло: air 1 - машет, 0 - сложено на спине. Начало у спины, вперёд (-Z) вдоль крыла
function Mosquito.wing(side: number, hind: boolean, clock: number, air: number): CFrame
	local beat = clock * 50 - (if hind then 0.7 else 0)
	local lift = 0.3 + math.sin(beat) * 0.95
	local open = Vector3.new(side * math.cos(lift), math.sin(lift), if hind then 0.75 else 0.1).Unit
	local flick = math.max(math.sin(clock * 1.7) - 0.9, 0) * math.sin(clock * 40) * 1.5 -- сложив, изредка вздрагивает
	local fold = Vector3.new(side * (if hind then 0.42 else 0.24), 0.1 + flick, 1).Unit
	local way = fold:Lerp(open, air).Unit
	local top = Vector3.new(-side * math.sin(lift), math.cos(lift), math.cos(beat) * 0.5)
	top = Vector3.yAxis:Lerp(top, air)
	return CFrame.lookAlong(Vector3.new(side * 0.2, if hind then 0.4 else 0.5, if hind then 0.3 else -0.05), way, top)
end
-- Изгиб брюшка: членик order от 1, turn - поворот тела
function Mosquito.tail(order: number, clock: number, air: number, turn: number): CFrame
	local bend = 0.03 + math.sin(clock * 4 - order * 0.6) * (0.01 + air * 0.012)
	return CFrame.new(math.sin(clock * 2.5 - order * 0.5) * 0.012 * order + turn * 0.02 * order ^ 1.5, -bend * order ^ 1.4 * (0.4 + air * 0.35), 0)
end

return Mosquito
