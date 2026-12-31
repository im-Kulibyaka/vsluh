-- Расчёт движения большого монстра: чистая математика, углы суставов в градусах { x, y, z }.
-- x > 0: рука, бедро вперёд, голова и носок вверх; x < 0: корпус вперёд, колено сгибается.
-- phase: полный цикл 2*pi — два шага; левая нога касается земли при 0, правая при pi.
local Gait = {}

export type Angles = { [string]: { number } }

local function leg(phase: number, s: number, pelvis: number): (number, number, number)
	local hip = (13 + 25 * s) * math.cos(phase) + 6 + 8 * s
	local lift = math.max(0, -math.sin(phase + 0.45)) -- нога в воздухе, колено подтянуто
	local load = math.max(0, math.sin(phase * 1)) -- нога несёт вес
	local knee = -(10 + 14 * s * load + (20 + 72 * s) * lift ^ 1.2)
	local flat = -(hip + knee + pelvis) -- ступня параллельна земле
	local push = math.exp(-((phase % (2 * math.pi) - math.pi) / 0.55) ^ 2) -- толчок носком
	local planted = math.clamp(math.sin(phase + 0.25) * 2 + 0.5, 0, 1)
	return hip, knee, flat * planted + (12 - 0.35 * hip) * (1 - planted) - (10 + 18 * s) * push
end

-- s: 0 медленный шаг .. 1 полный бег; turn: -1..1, влево положительно
function Gait.run(phase: number, s: number, turn: number): Angles
	local c = math.cos(phase)
	local pelvis = -4 - 9 * s
	local lh, lk, la = leg(phase, s, pelvis)
	local rh, rk, ra = leg(phase + math.pi, s, pelvis)
	local nod = math.cos(2 * phase - 0.6)
	local swing = 20 + 26 * s
	return {
		Root = { pelvis, -9 * c, 3 * c + 6 * turn * s },
		LeftHip = { lh, 9 * c, 0 }, LeftKnee = { lk, 0, 0 }, LeftAnkle = { la, 0, 0 },
		RightHip = { rh, 9 * c, 0 }, RightKnee = { rk, 0, 0 }, RightAnkle = { ra, 0, 0 },
		Waist = { -6 - 14 * s - 3 * nod, 22 * c, -4 * c + 8 * turn * s },
		Neck = { 8 + 18 * s + 3 * nod, -13 * c + 24 * turn, 0 },
		LeftShoulder = { -swing * math.cos(phase - 0.25) + 14 * s, 0, -6 - 6 * s },
		RightShoulder = { swing * math.cos(phase - 0.25) + 14 * s, 0, 6 + 6 * s },
		-- Локоть и кисть чуть запаздывают за плечом: рука тянется как плеть
		LeftElbow = { 26 + 22 * s - 18 * math.cos(phase - 0.9), 0, 0 },
		RightElbow = { 26 + 22 * s + 18 * math.cos(phase - 0.9), 0, 0 },
		LeftWrist = { -10 + 16 * math.cos(phase - 1.5), 0, 0 },
		RightWrist = { -10 - 16 * math.cos(phase - 1.5), 0, 0 },
	}
end

-- rise: 1 взлетает .. -1 падает
function Gait.air(rise: number, time: number): Angles
	local up = math.clamp(rise, 0, 1)
	local down = math.clamp(-rise, 0, 1)
	local flail = math.sin(time * 9) * 8 * down
	return {
		Root = { -10 * up + 6 * down, 0, 0 },
		LeftHip = { 48 * up + 38 * down + 12, 0, 0 }, LeftKnee = { -75 * up - 34 * down - 12, 0, 0 }, LeftAnkle = { -18 * up + 8 * down, 0, 0 },
		RightHip = { 12 * up + 22 * down + 8, 0, 0 }, RightKnee = { -48 * up - 42 * down - 12, 0, 0 }, RightAnkle = { -28 * up + 8 * down, 0, 0 },
		Waist = { -16 * up - 14 * down, 0, 0 }, Neck = { 24 * up - 6 * down, 0, 0 },
		LeftShoulder = { -30 * up + 65 * down + flail, 0, -30 - 35 * down }, RightShoulder = { -30 * up + 65 * down - flail, 0, 30 + 35 * down },
		LeftElbow = { 30 + 15 * down, 0, 0 }, RightElbow = { 30 + 15 * down, 0, 0 },
		LeftWrist = { 15 * down, 0, 0 }, RightWrist = { 15 * down, 0, 0 },
	}
end

-- Высокий прыжок вендиго: взлетает вытянувшись, руки вперёд и вверх; наверху поджимает ноги и разводит лапы;
-- падает ногами вперёд, занеся когти над головой. rise: 1 взлетает, 0 вершина, -1 падает
function Gait.pounce(rise: number, time: number): Angles
	local up, down = math.clamp(rise, 0, 1), math.clamp(-rise, 0, 1)
	local top = 1 - up - down
	local shake = math.sin(time * 14) * 5 * down
	return {
		Root = { -24 * up - 8 * top + 12 * down, 0, 0 },
		LeftHip = { -14 * up + 88 * top + 46 * down, 0, -4 * top }, LeftKnee = { -14 * up - 112 * top - 26 * down, 0, 0 }, LeftAnkle = { -42 * up - 12 * top + 14 * down, 0, 0 },
		RightHip = { -34 * up + 66 * top + 20 * down, 0, 4 * top }, RightKnee = { -30 * up - 98 * top - 40 * down, 0, 0 }, RightAnkle = { -46 * up - 12 * top + 10 * down, 0, 0 },
		Waist = { 14 * up - 30 * top - 6 * down, 0, 0 }, Neck = { 30 * up + 16 * top - 22 * down, 0, 0 },
		LeftShoulder = { 140 * up + 78 * top + 158 * down + shake, 0, -8 * up - 58 * top - 24 * down }, RightShoulder = { 150 * up + 78 * top + 150 * down - shake, 0, 8 * up + 58 * top + 24 * down },
		LeftElbow = { 10 * up + 38 * top + 52 * down, 0, 0 }, RightElbow = { 6 * up + 38 * top + 60 * down, 0, 0 },
		LeftWrist = { -12 * up + 28 * top - 30 * down, 0, 0 }, RightWrist = { -12 * up + 28 * top - 30 * down, 0, 0 },
	}
end

-- Присед: 0..1 (приземление). Добавляется к остальному.
function Gait.crouch(k: number): Angles
	return {
		Root = { -12 * k, 0, 0 }, Waist = { -22 * k, 0, 0 }, Neck = { 24 * k, 0, 0 },
		LeftHip = { 62 * k, 0, 0 }, LeftKnee = { -100 * k, 0, 0 }, LeftAnkle = { 50 * k, 0, 0 },
		RightHip = { 62 * k, 0, 0 }, RightKnee = { -100 * k, 0, 0 }, RightAnkle = { 50 * k, 0, 0 },
		LeftShoulder = { 20 * k, 0, -28 * k }, RightShoulder = { 20 * k, 0, 28 * k },
	}
end

-- Стоит: дыхание и перенос веса с ноги на ногу
function Gait.idle(time: number): Angles
	local breath = math.sin(time * 1.6)
	local sway = math.sin(time * 0.55)
	return {
		Root = { 0, 2 * sway, 2.5 * sway },
		LeftHip = { 16, 0, -2.5 * sway - 5 }, LeftKnee = { -26, 0, 0 }, LeftAnkle = { 10, 0, 3 },
		RightHip = { 4, 0, -2.5 * sway + 5 }, RightKnee = { -18, 0, 0 }, RightAnkle = { 14, 0, -3 },
		Waist = { -15 + 3.5 * breath, 3 * sway, -2 * sway }, Neck = { 12 - 2.5 * breath, 5 * math.sin(time * 0.37), 0 },
		LeftShoulder = { 4 + 2 * sway, 0, -5 - 3.5 * breath }, RightShoulder = { 10 - 2 * sway, 0, 5 + 3.5 * breath },
		LeftElbow = { 8 + 4 * breath, 0, 0 }, RightElbow = { 14 + 4 * breath, 0, 0 },
		LeftWrist = { 5 + 6 * breath, 0, 0 }, RightWrist = { 5 + 6 * breath, 0, 0 },
	}
end

-- Смешать две позы: amount 0 — первая, 1 — вторая
function Gait.mix(a: Angles, b: Angles, amount: number): Angles
	local result: Angles = {}
	for name, one in a do
		local two = b[name] or { 0, 0, 0 }
		result[name] = {}
		for axis = 1, 3 do
			result[name][axis] = one[axis] + (two[axis] - one[axis]) * amount
		end
	end
	return result
end

function Gait.add(a: Angles, b: Angles)
	for name, extra in b do
		local base = a[name]
		if base then
			for axis = 1, 3 do
				base[axis] += extra[axis]
			end
		end
	end
end

Gait.info = "" -- последнее состояние, читает Report
return Gait
