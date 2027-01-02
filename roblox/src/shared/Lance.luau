-- Дальняя атака Harken, сцена из видео владельца: первая игла с неба опрокидывает цель на спину, она тянет руки вверх; затем залпом
-- падают остальные, и тело повисает на них. Здесь только счёт по времени. Двигает src/client/Lance, начинает live/harken.luau.
-- Оси сцены: ноль - земля под целью, -Z - куда она смотрела (туда лягут ноги, голова к +Z), Y вверх.
local Lance = {}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad

Lance.LENGTH = 32 -- длина иглы
Lance.FALL = 0.4 -- сколько летит игла
Lance.SALVO, Lance.DEATH, Lance.LONG = 2.3, 2.75, 4.8 -- залп, смерть, когда всё застыло
-- Иглы: когда попадает, где входит в тело (вбок, вдоль к голове), наклон вбок и вдоль в градусах, насколько остриё под землёй
Lance.SPEARS = {
	{ 0.4, V(0, 0, 1.25), 2, 4, 3.2 }, { 0.95, V(0.3, 0, 2.75), -3, -9, 3.8 },
	{ 2.3, V(-0.35, 0, -0.9), 3, 11, 4.4 }, { 2.34, V(0.45, 0, -0.2), -4, 8, 6.6 }, { 2.39, V(0, 0, 0.35), 5, 9, 2.6 }, { 2.43, V(-0.6, 0, 0.9), 7, 3, 7.2 },
	{ 2.48, V(0.6, 0, 1.0), -6, 1, 6.8 }, { 2.52, V(-0.15, 0, 1.6), 2, -6, 1.6 }, { 2.57, V(0.5, 0, 1.75), -7, -3, 5.4 }, { 2.63, V(-0.5, 0, 1.45), 4, -8, 4.6 }, { 2.69, V(0.55, 0, -2.1), -3, 7, 5.2 },
}
-- Поза цели: время, высота таза (1 - стоя), запрокинута (градусы), сдвиг таза к голове, суставы { x, z }: x > 0 - вперёд, у лежащего - к небу
local KEYS: { any } = {
	{ 0, 1, 0, 0, Neck = { 30, 0 }, LeftShoulder = { 0, -6 }, RightShoulder = { 0, 6 } }, -- поднял голову к небу
	{ 0.4, 1, 2, 0, Neck = { 38, 0 }, LeftShoulder = { 30, -14 }, RightShoulder = { 34, 14 }, LeftElbow = { 40, 0 }, RightElbow = { 46, 0 }, LeftKnee = { -8, 0 }, RightKnee = { -8, 0 }, LeftHip = { 6, 0 }, RightHip = { 6, 0 } },
	{ 0.66, 0.62, 62, 0.4, Neck = { 46, 0 }, Waist = { 26, 0 }, LeftShoulder = { 96, -30 }, RightShoulder = { 110, 26 }, LeftElbow = { 10, 0 }, RightElbow = { 16, 0 }, LeftHip = { 4, -6 }, RightHip = { 22, 6 }, LeftKnee = { -58, 0 }, RightKnee = { -84, 0 } },
	{ 0.95, 0.66, 74, 0.3, Neck = { 30, 0 }, Waist = { 20, 0 }, LeftShoulder = { 84, -12 }, RightShoulder = { 100, 10 }, LeftElbow = { 24, 0 }, RightElbow = { 10, 0 }, LeftHip = { -2, -8 }, RightHip = { 20, 8 }, LeftKnee = { -30, 0 }, RightKnee = { -88, 0 } },
	{ 1.08, 0.66, 77, 0.3, Neck = { 52, 0 }, Waist = { 30, 0 }, LeftShoulder = { 62, -26 }, RightShoulder = { 78, 20 }, LeftElbow = { 60, 0 }, RightElbow = { 44, 0 }, LeftHip = { 6, -8 }, RightHip = { 30, 8 }, LeftKnee = { -44, 0 }, RightKnee = { -96, 0 } },
	{ 1.7, 0.68, 78, 0.3, Neck = { 40, 0 }, Waist = { 22, 0 }, LeftShoulder = { 88, -10 }, RightShoulder = { 104, 6 }, LeftElbow = { 14, 0 }, RightElbow = { 4, 0 }, LeftWrist = { -20, 0 }, RightWrist = { -34, 0 }, LeftHip = { -4, -8 }, RightHip = { 20, 8 }, LeftKnee = { -26, 0 }, RightKnee = { -84, 0 } },
	{ 2.3, 0.67, 79, 0.3, Neck = { 46, 0 }, Waist = { 24, 0 }, LeftShoulder = { 92, -6 }, RightShoulder = { 110, 4 }, LeftElbow = { 8, 0 }, RightElbow = { 0, 0 }, LeftWrist = { -30, 0 }, RightWrist = { -44, 0 }, LeftHip = { -6, -8 }, RightHip = { 18, 8 }, LeftKnee = { -24, 0 }, RightKnee = { -82, 0 } },
	{ 2.42, 0.82, 90, 0.2, Neck = { 16, 10 }, Waist = { 4, 0 }, LeftShoulder = { 40, -40 }, RightShoulder = { 134, 24 }, LeftElbow = { 70, 0 }, RightElbow = { 40, 0 }, LeftHip = { 24, -12 }, RightHip = { -16, 10 }, LeftKnee = { -10, 0 }, RightKnee = { -60, 0 } },
	{ 2.66, 1, 92, 0.15, Neck = { 58, -6 }, Waist = { 16, 0 }, LeftShoulder = { -52, -18 }, RightShoulder = { 168, 16 }, LeftElbow = { 20, 0 }, RightElbow = { 24, 0 }, RightWrist = { -40, 0 }, LeftHip = { 6, -8 }, RightHip = { -6, 9 }, LeftKnee = { -4, 0 }, RightKnee = { -66, 0 } },
	{ 3.1, 0.96, 91, 0.15, Neck = { 66, -8 }, Waist = { 14, 0 }, LeftShoulder = { -78, -10 }, RightShoulder = { 172, 14 }, LeftElbow = { 6, 0 }, RightElbow = { 12, 0 }, RightWrist = { -52, 0 }, LeftHip = { 2, -8 }, RightHip = { -12, 9 }, LeftKnee = { -4, 0 }, RightKnee = { -58, 0 } },
	{ 4.8, 0.9, 90, 0.15, Neck = { 72, -10 }, Waist = { 10, 0 }, LeftShoulder = { -84, -8 }, RightShoulder = { 184, 10 }, LeftElbow = { 2, 0 }, RightElbow = { 8, 0 }, RightWrist = { -24, 0 }, LeftHip = { -3, -8 }, RightHip = { -16, 9 }, LeftKnee = { -6, 0 }, RightKnee = { -56, 0 } },
}
local SHOCK = { [3] = true, [5] = true, [8] = true } -- к этим позам бросает рывком
local NONE = { 0, 0 }
-- Копьё номер index в миг t: остриё в начале, древко вдоль +Y
function Lance.spear(index: number, t: number): CFrame
	local info = Lance.SPEARS[index]
	local turn = A(0, 0, rad(info[3])) * A(rad(-info[4]), 0, 0) * A(0, index * 2.1, 0)
	local way = turn.YVector
	local place = V(info[2].X, 1.9, info[2].Z) - way * (info[5] + 1.9) -- прошло сквозь тело и ушло в землю
	local left = info[1] - t
	local up = if left > 0 then left / Lance.FALL * 150 else 1.1 * math.exp(left * 1.6) -- потом медленно оседает
	local shake = if left < 0 then math.exp(left * 9) * math.sin(left * 70) * 0.035 else 0
	return C(place + way * up) * turn * A(shake, 0, shake)
end
-- Суставы тела любого устройства: туловище первым, дальше от него к концам. Второе значение - корень персонажа
local ROLES = { ["Left Shoulder"] = "LeftShoulder", ["Right Shoulder"] = "RightShoulder", ["Left Hip"] = "LeftHip", ["Right Hip"] = "RightHip" }
function Lance.joints(model: Instance): ({ any }, BasePart?)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local trunk = model:FindFirstChild("LowerTorso") or model:FindFirstChild("Torso")
	local all = {}
	for _, item in model:GetDescendants() do
		if item:IsA("Motor6D") and item.Part0 and item.Part1 then
			table.insert(all, { item.Part1, item.Part0, item.C0, item.C1, ROLES[item.Name] or item.Name })
		elseif item:IsA("AnimationConstraint") and item.Attachment0 and item.Attachment1 then
			table.insert(all, { item.Attachment1.Parent, item.Attachment0.Parent, item.Attachment0.CFrame, item.Attachment1.CFrame, item.Name })
		end
	end
	local result: { any }, known = { { trunk } }, { [trunk :: any] = true }
	local index = 1
	while index <= #result do
		for _, item in all do
			if item[2] == result[index][1] and not known[item[1]] and item[1] ~= root then
				known[item[1]] = true
				table.insert(result, item)
			end
		end
		index += 1
	end
	return result, root
end
-- joints: { { child, parent, c0, c1, role } }, первым - корень { child }; tall - высота таза стоя. Возвращает часть -> место
function Lance.body(joints: { any }, tall: number, t: number): { [any]: CFrame }
	local index = 1
	while index < #KEYS - 1 and KEYS[index + 1][1] <= t do
		index += 1
	end
	local a, b = KEYS[index], KEYS[index + 1]
	local share = math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1)
	share = if SHOCK[index + 1] then 1 - (1 - share) ^ 3 else share * share * (3 - 2 * share)
	local function mix(x: number, y: number): number
		return x + (y - x) * share
	end
	local alive = if t < Lance.DEATH and t > 0.66 then 1 else 0
	local jolt = 0 -- вздрагивает от каждой иглы
	for _, info in Lance.SPEARS do
		local after = t - info[1]
		if after > 0 and after < 0.3 then
			jolt += math.exp(-after * 16) * 0.16
		end
	end
	local where: { [any]: CFrame } = {}
	where[joints[1][1]] = C(0, mix(a[2], b[2]) * tall - jolt, mix(a[4], b[4])) * A(rad(mix(a[3], b[3])), 0, 0)
	for number = 2, #joints do
		local item = joints[number]
		local one, two = a[item[5]] or NONE, b[item[5]] or NONE
		local x, z = mix(one[1], two[1]), mix(one[2], two[2])
		x += math.sin(t * 23 + number * 1.7) * 2.2 * alive -- дрожит, пока жив
		-- Оси сустава у разных тел повёрнуты по-разному, а углы - в осях тела
		where[item[1]] = where[item[2]] * item[3] * item[3].Rotation:Inverse() * A(rad(x), 0, rad(z)) * item[3].Rotation * item[4]:Inverse()
	end
	return where
end
return Lance
