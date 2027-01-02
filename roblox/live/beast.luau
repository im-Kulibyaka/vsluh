-- Монстр «Гончая»: большой зверь на четырёх лапах. Превращает monster.luau (вид "beast"), бег до 10000, прыжки и таран
-- считает устройство (src/client/Beast, поза в src/shared/Beast); здесь тело, кнопки УДАР, ХВОСТ и НАВОДКА, урон и ползунок скорости.
local api = ...
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Beast = require(ReplicatedStorage:WaitForChild("Beast", 10))
local DAMAGE, STRIKE, LASH = 15, 30, 45 -- таран, удар лапой и хвостом стоя; растёт со скоростью, быстрее 150 - насмерть (Beast.harm)
local SWEEP = 17 -- достаёт хвост

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local old = remotes:FindFirstChild("Beast")
if old then
	old:Destroy()
end
local remote = Instance.new("RemoteEvent")
remote.Name = "Beast"
api.add(remote, remotes)

-- Тело. Двигаются только невидимые кости (Role, Leg, Order: src/client/Beast), остальные детали приварены к ним
local shape = Instance.new("Model")
shape.Name = "Hound"
do
	local V, C, A, rod = Vector3.new, CFrame.new, CFrame.Angles, Beast.rod
	local SKIN, MUSCLE, DARK = Color3.fromRGB(35, 33, 36), Color3.fromRGB(54, 45, 47), Color3.fromRGB(17, 16, 19)
	local BONE, OLD, FLESH, RED = Color3.fromRGB(208, 198, 174), Color3.fromRGB(150, 136, 112), Color3.fromRGB(122, 28, 26), Color3.fromRGB(255, 38, 20)
	local dice, bones = Random.new(4), {}
	local function plain(size)
		local part = Instance.new("Part")
		part.Size, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = size, false, false, false, true
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		return part
	end
	local function bone(role, leg, order)
		local key = role .. (leg or "") .. (order or "")
		if not bones[key] then
			local part = plain(V(0.2, 0.2, 0.2))
			part.Name, part.Transparency, part.CastShadow = "Bone" .. key, 1, false
			part:SetAttribute("Role", role)
			part:SetAttribute("Leg", leg)
			part:SetAttribute("Order", order)
			part:SetAttribute("At", CFrame.identity)
			part.Parent = shape
			bones[key] = part
		end
		return bones[key]
	end
	local function put(home, kind, size, at, color)
		local part, mesh = plain(size), Instance.new("SpecialMesh")
		part.Name, part.Color = kind, color
		part.Material = if color == RED then Enum.Material.Neon elseif color == BONE or color == OLD then Enum.Material.SmoothPlastic else Enum.Material.Slate
		part.CastShadow = size.X * size.Y * size.Z > 1.5
		if kind == "Cone" then -- ось Y, остриё вверх; у сетки свой размер: высота 0.75
			mesh.MeshType, mesh.MeshId, mesh.Scale = Enum.MeshType.FileMesh, "rbxassetid://1033714", V(size.X, size.Y / 0.75, size.Z)
		else
			mesh.MeshType = Enum.MeshType.Sphere
		end
		mesh.Parent = part
		part:SetAttribute("At", at)
		part.CFrame = at
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0, weld.Parent = home, part, at, part
		part.Parent = shape
		return part
	end
	local function ball(home, size, at, color)
		return put(home, "Ball", size, at, color)
	end
	local function spike(home, a, b, wide, color)
		return put(home, "Cone", V(wide, (b - a).Magnitude, wide), rod(a, b), color)
	end
	local function line(home, points, wide, color) -- гнутая кость из кусков
		for index = 2, #points do
			local a, b = points[index - 1], points[index]
			ball(home, V(wide, (b - a).Magnitude + wide * 0.9, wide), rod(a, b), color)
		end
	end
	local front, middle, back, head, jaw = bone("Front"), bone("Middle"), bone("Back"), bone("Head"), bone("Jaw")

	-- Грудь и плечи, подтянутый живот, таз
	ball(front, V(2.8, 3.7, 4.3), C(0, 0.1, -2), SKIN)
	ball(front, V(1.7, 1.5, 3.6), C(0, 1.45, -2) * A(0.12, 0, 0), DARK)
	ball(front, V(1.9, 2.1, 1.9), C(0, -0.5, -3.3), MUSCLE)
	ball(middle, V(2, 2.3, 4.4), C(0, 0.35, 0.6) * A(-0.08, 0, 0), SKIN)
	ball(middle, V(1.2, 1, 3.4), C(0, -0.4, 0.5) * A(-0.18, 0, 0), DARK)
	ball(back, V(2.1, 2.3, 2.9), C(0, 0.4, 2.8), SKIN)
	for side = -1, 1, 2 do
		ball(front, V(1.35, 3, 2.1), C(side * 1, 0.5, -2.7) * A(0.35, 0, side * 0.12), MUSCLE)
		ball(front, V(0.9, 1.5, 2.6), C(side * 0.75, 1.25, -2.3) * A(0.2, 0, side * 0.5), SKIN)
		ball(front, V(1, 2, 2.6), C(side * 0.95, 0.45, -0.9) * A(-0.15, 0, 0), SKIN)
		ball(middle, V(0.7, 1.5, 3), C(side * 0.72, 0.5, 0.8) * A(-0.1, 0, 0), MUSCLE)
		ball(back, V(1.25, 2.6, 2.3), C(side * 0.8, 0.1, 2.9) * A(-0.25, 0, 0), MUSCLE)
		ball(back, V(0.7, 1, 2.2), C(side * 0.6, 1.05, 2.4), SKIN)
		-- Рёбра наружу, между ними светятся трещины
		for rib = 0, 4 do
			local z, tuck = -1.35 + rib * 0.5, 1 - rib * 0.07
			local points = { V(side * 0.55, 1.5 * tuck, z - 0.1), V(side * 1.38 * tuck, 0.85, z), V(side * 1.5 * tuck, -0.1, z + 0.14), V(side * 1.15 * tuck, -0.95 * tuck, z + 0.34) }
			line(front, points, 0.19, BONE)
			if rib < 4 then
				local glow = {}
				for index = 2, 4 do
					glow[index - 1] = points[index] * V(0.94, 1, 1) + V(0, 0.1, 0.25)
				end
				line(front, glow, 0.09, RED)
			end
		end
	end
	-- Хребет: позвонки с шипами, выше всего над лопатками
	for index = 0, 13 do
		local z = -3.5 + index * 0.55
		local home = if index <= 5 then front elseif index <= 9 then middle else back
		local high = if index <= 5 then 2.2 - math.abs(index - 2.5) * 0.09 elseif index <= 9 then 1.95 - (index - 5) * 0.13 else 1.45 + math.sin((index - 9) / 5 * math.pi) * 0.12
		local long = 1.75 - math.abs(index - 3) * 0.12
		ball(home, V(0.42, 0.42, 0.6), C(0, high, z), OLD)
		spike(home, V(0, high, z), V(0, high + long * 0.85, z + long * 0.75), 0.34, BONE)
	end
	-- Грива: тёмные иглы на шее и холке
	for index = 1, 26 do
		local side, along = if index % 2 == 0 then 1 else -1, (index - 1) / 25
		local neck = along < 0.5
		local z = -5 + along * 4
		local spread = dice:NextNumber(0.25, 1)
		local from = V(side * (0.25 + spread * 0.55), (if neck then 1.9 else 2) - spread * 0.55, z)
		local long = dice:NextNumber(1.1, 1.9)
		spike(if neck then head else front, from, from + V(side * spread * 0.55, 0.45, 1).Unit * long, 0.26, if index % 5 == 0 then OLD else DARK)
	end
	-- Шея и череп
	ball(head, V(1.75, 2.2, 2.7), C(0, 0.75, -3.9) * A(-0.3, 0, 0), SKIN)
	ball(head, V(1.3, 1.6, 2.2), C(0, 1.15, -5) * A(-0.2, 0, 0), MUSCLE)
	ball(head, V(1.45, 1.2, 1.8), C(0, 1.5, -5.9), BONE)
	ball(head, V(1, 0.72, 2.7), C(0, 1.28, -7.15) * A(0.06, 0, 0), BONE)
	ball(head, V(0.36, 0.36, 2.4), C(0, 1.58, -7) * A(0.1, 0, 0), OLD)
	ball(head, V(0.62, 0.4, 0.6), C(0, 1.22, -8.25), OLD)
	for side = -1, 1, 2 do
		ball(head, V(0.5, 0.28, 1.15), C(side * 0.48, 1.86, -6.35) * A(0.12, side * 0.25, side * -0.35), BONE) -- бровь
		ball(head, V(0.28, 0.36, 1.7), C(side * 0.6, 1.12, -6.25) * A(0, side * 0.12, 0), BONE) -- скула
		ball(head, V(0.45, 0.42, 0.62), C(side * 0.52, 1.52, -6.55), DARK)
		local eye = ball(head, V(0.24, 0.22, 0.32), C(side * 0.67, 1.54, -6.66), RED)
		eye.Name = "Eye"
		ball(head, V(0.13, 0.16, 0.24), C(side * 0.2, 1.4, -8.42), DARK)
		local horn = { V(side * 0.5, 1.9, -5.7), V(side * 0.95, 2.45, -5.3), V(side * 1.3, 2.65, -4.5), V(side * 1.35, 2.55, -3.7) }
		line(head, horn, 0.36, OLD)
		spike(head, horn[4], V(side * 1.1, 2.95, -2.4), 0.36, BONE)
		spike(head, V(side * 0.6, 1, -5.6), V(side * 1.25, 0.9, -4.6), 0.28, BONE)
		for index = 0, 6 do -- верхние зубы, второй - клык
			local z, wide = -8.35 + index * 0.33, 0.17 + math.min(index, 3) * 0.09
			local long = if index == 1 then 0.95 elseif index == 0 then 0.5 else 0.5 - index * 0.035
			spike(head, V(side * wide, 1.05, z), V(side * wide * 1.05, 1.05 - long, z + 0.06), if index == 1 then 0.2 else 0.14, BONE)
			if index < 6 then
				local low = if index == 1 then 0.75 else 0.4
				spike(jaw, V(side * (wide - 0.05), 0.6, z + 0.2), V(side * (wide - 0.03), 0.6 + low, z + 0.2), if index == 1 then 0.17 else 0.12, BONE)
			end
		end
		ball(jaw, V(0.24, 0.55, 1.6), C(side * 0.52, 0.8, -6.2) * A(-0.2, side * 0.1, 0), BONE)
		ball(jaw, V(0.28, 0.32, 2.3), C(side * 0.27, 0.55, -7.2) * A(0, side * -0.12, 0), BONE)
	end
	ball(jaw, V(0.7, 0.25, 2.2), C(0, 0.5, -7), FLESH)
	ball(jaw, V(0.34, 0.13, 2), C(0, 0.68, -7.2) * A(0.06, 0, 0), Color3.fromRGB(168, 46, 44))
	spike(jaw, V(0, 0.5, -8), V(0, -0.15, -8.35), 0.3, BONE)
	-- Хвост: членики, шипы сверху, на конце лезвия
	for index = 1, 10 do
		local home, wide, z = bone("Tail", nil, index), 1.05 - index * 0.075, 4.2 + (index - 1) * 0.85
		ball(home, V(wide, wide * 1.05, 1.35), C(0, 0.4, z), if index % 2 == 0 then DARK else SKIN)
		ball(home, V(wide * 0.5, wide * 0.4, 0.7), C(0, 0.4 + wide * 0.42, z), OLD)
		spike(home, V(0, 0.4 + wide * 0.45, z), V(0, 0.4 + wide * 0.45 + 0.75 - index * 0.03, z + 0.6), 0.22, BONE)
	end
	local tip = bone("Tail", nil, 10)
	spike(tip, V(0, 0.4, 12.1), V(0, 0.55, 15.2), 0.5, BONE)
	for side = -1, 1, 2 do
		spike(tip, V(side * 0.1, 0.4, 12), V(side * 1.15, 0.5, 13.9), 0.36, BONE)
		spike(tip, V(side * 0.1, 0.4, 11.5), V(side * 1, 0.4, 12.5), 0.28, OLD)
	end
	-- Лапы: ось Y вдоль кости, к концу; ступня считается от обратного поворота кости
	for leg = 1, 4 do
		local hind, side = leg > 2, if leg % 2 == 1 then 1 else -1
		local thigh, shin, knee, foot = bone("Thigh", leg), bone("Shin", leg), bone("Knee", leg), bone("Foot", leg)
		ball(thigh, V(if hind then 1.1 else 0.95, Beast.THIGH + 0.7, if hind then 1.45 else 1.15), CFrame.identity, SKIN)
		ball(thigh, V(if hind then 1.35 else 1.15, 2.1, if hind then 1.9 else 1.5), C(side * 0.08, -0.55, 0), MUSCLE)
		ball(thigh, V(0.5, 1.9, 0.6), C(side * 0.35, 0.35, 0.2), MUSCLE)
		ball(shin, V(0.58, Beast.SHIN + 0.35, 0.66), CFrame.identity, DARK)
		ball(shin, V(0.78, 1.6, 0.95), C(0, -0.55, if hind then -0.1 else 0.1), MUSCLE)
		ball(shin, V(0.17, 2.2, 0.2), C(side * 0.26, 0.15, 0), BONE)
		local out = if hind then -1 else 1
		ball(knee, V(0.72, 0.78, 0.72), CFrame.identity, OLD)
		spike(knee, V(0, 0, out * 0.2), V(side * 0.15, 0.2, out * 1.25), 0.36, BONE)
		local ankle = Beast.LEGS[leg].ankle
		ball(foot, V(0.46, ankle.Magnitude + 0.4, 0.52), CFrame.identity, DARK)
		ball(foot, V(0.2, ankle.Magnitude, 0.2), C(side * 0.2, 0, 0), OLD)
		local toe = rod(ankle, Vector3.zero):Inverse()
		ball(foot, V(1.05, 0.55, 1.15), toe * C(0, 0.24, -0.15), SKIN)
		for index = 1, 4 do
			local x = (index - 2.5) * 0.3
			local reach = if index == 2 or index == 3 then 0.2 else 0
			ball(foot, V(0.28, 0.34, 0.85), toe * C(x, 0.2, -0.6 - reach) * A(0, -x * 0.4, 0), MUSCLE)
			local from = V(x * 1.15, 0.24, -0.9 - reach)
			put(foot, "Cone", V(0.19, 0.85, 0.19), toe * rod(from, from + V(x * 0.25, -0.24, -0.8)), BONE)
		end
	end
	-- Второй слой: волокна мышц, жилы, костяные пластины, трещины, клочья шерсти
	local SINEW = Color3.fromRGB(92, 58, 54)
	local function tuft(home, at, way, count, long, color)
		for _ = 1, count do
			local off = V(dice:NextNumber(-0.3, 0.3), dice:NextNumber(-0.2, 0.2), dice:NextNumber(-0.35, 0.35))
			local from = at + off
			spike(home, from, from + (way + off * 0.9).Unit * long * dice:NextNumber(0.7, 1.2), 0.2, color)
		end
	end
	for side = -1, 1, 2 do
		for index = 0, 4 do -- плечо и бедро: волокна веером
			local part = index / 4
			local tone = if index % 2 == 0 then SKIN else MUSCLE
			ball(front, V(0.3, 2.5 - math.abs(part - 0.5), 0.42), rod(V(side * 1.3, 1.75, -2.1 - part * 0.5), V(side * 1.62, -0.75, -3.35 + part * 1.3)), tone)
			ball(back, V(0.3, 2.4 - math.abs(part - 0.5), 0.46), rod(V(side * 1.05, 1.35, 2.3 + part * 0.7), V(side * 1.42, -0.95, 1.95 + part * 1.75)), tone)
		end
		for index = 0, 3 do -- косые мышцы живота
			ball(middle, V(0.2, 1.7, 0.36), rod(V(side * 0.95, 1.15, 0.1 + index * 0.5), V(side * 0.85, -0.55, 0.55 + index * 0.5)), if index % 2 == 0 then MUSCLE else SKIN)
		end
		-- Лопатка: пластины внахлёст
		for index = 0, 2 do
			ball(front, V(0.3, 1.25 - index * 0.2, 1 - index * 0.12), C(side * (1.18 + index * 0.2), 1.75 - index * 0.5, -2.75 + index * 0.12) * A(0.25, 0, side * (0.75 - index * 0.25)), if index == 1 then OLD else BONE)
			spike(front, V(side * (1.25 + index * 0.18), 1.9 - index * 0.5, -2.6 + index * 0.1), V(side * (1.75 + index * 0.16), 2.45 - index * 0.5, -1.5 + index * 0.15), 0.34, BONE)
		end
		ball(back, V(0.28, 1.1, 1.3), C(side * 0.95, 1.2, 2.5) * A(-0.2, 0, side * 0.7), OLD) -- таз
		spike(back, V(side * 1.05, 1.3, 2.7), V(side * 1.55, 1.75, 3.7), 0.32, BONE)
		-- Трещины, как между рёбрами
		line(front, { V(side * 1.72, 0.55, -3.1), V(side * 1.78, 0.1, -2.8), V(side * 1.74, -0.25, -2.95), V(side * 1.62, -0.7, -2.6) }, 0.09, RED)
		line(back, { V(side * 1.4, 0.75, 2.9), V(side * 1.5, 0.3, 3.15), V(side * 1.52, -0.1, 2.85), V(side * 1.44, -0.6, 3.1) }, 0.09, RED)
		-- Шея: жилы от челюсти к груди, жевательная мышца
		for index = 0, 2 do
			ball(head, V(0.26, 2.9, 0.34), rod(V(side * (0.62 - index * 0.12), 1.5 - index * 0.5, -5.3), V(side * (0.95 - index * 0.2), 0.7 - index * 0.6, -2.9)), if index == 1 then SINEW else MUSCLE)
		end
		ball(jaw, V(0.34, 0.8, 1), C(side * 0.6, 0.95, -5.75) * A(-0.3, 0, 0), SINEW)
		-- Рваные уши, шипы на скуле и ряд рожек на черепе
		spike(head, V(side * 0.6, 1.75, -5.45), V(side * 1.5, 2.15, -4.5), 0.5, DARK)
		spike(head, V(side * 0.55, 1.6, -5.35), V(side * 1.35, 1.6, -4.3), 0.34, SKIN)
		for index = 0, 3 do
			local z = -7.6 + index * 0.45
			spike(head, V(side * (0.25 + index * 0.05), 1.55 + index * 0.06, z), V(side * (0.4 + index * 0.09), 1.95 + index * 0.13, z + 0.45), 0.16, OLD)
		end
		ball(head, V(0.34, 0.3, 0.44), C(side * 0.6, 1.54, -6.6), RED).Transparency = 0.6 -- свечение глазницы
		-- Шерсть
		tuft(front, V(side * 1.1, -0.9, -1.9), V(side * 0.3, -0.9, 0.7), 5, 1, DARK)
		tuft(back, V(side * 1, -0.5, 3.9), V(side * 0.2, -0.6, 1), 6, 1.1, DARK)
		tuft(back, V(side * 0.4, 0.9, 4), V(side * 0.4, 0.5, 1), 4, 1, DARK)
		tuft(middle, V(side * 0.35, -0.75, 0.4), V(side * 0.15, -1, 0.5), 5, 0.7, DARK)
		tuft(head, V(side * 0.75, 0.3, -4.4), V(side * 0.5, -0.7, 0.9), 5, 1, DARK)
	end
	line(front, { V(0, -0.9, -4.3), V(0, -1.45, -3.6), V(0, -1.75, -2.6), V(0, -1.65, -1.5) }, 0.3, OLD) -- грудина
	for index = 0, 3 do
		for side = -1, 1, 2 do
			line(front, { V(0, -1.2 - index * 0.16, -4 + index * 0.55), V(side * 0.75, -0.95 - index * 0.14, -3.85 + index * 0.55), V(side * 1.15, -0.45, -3.7 + index * 0.55) }, 0.16, BONE)
		end
	end
	for index = 0, 3 do -- гортань
		ball(head, V(0.62, 0.34, 0.3), C(0, 0.25 - index * 0.2, -5.1 + index * 0.45), if index % 2 == 0 then SINEW else DARK)
	end
	ball(head, V(0.6, 0.5, 0.9), C(0, 0.95, -5.75), RED).Transparency = 0.25 -- жар в глотке
	for leg = 1, 4 do
		local hind, side = leg > 2, if leg % 2 == 1 then 1 else -1
		local thigh, shin, foot = bone("Thigh", leg), bone("Shin", leg), bone("Foot", leg)
		for index = -1, 1 do
			ball(thigh, V(0.3, 2.5, 0.42), C(side * 0.5, 0, index * 0.36) * A(index * 0.1, 0, side * 0.06), if index == 0 then SKIN else MUSCLE)
		end
		ball(shin, V(0.2, 2.5, 0.24), C(0, 0.1, if hind then 0.34 else 0.32), SINEW) -- жила
		ball(shin, V(0.3, 1.1, 0.4), C(side * -0.22, -0.7, 0), SKIN)
		tuft(shin, V(0, -0.9, 0.35), V(side * 0.15, 0.3, 1), 3, 0.7, DARK)
		local toe = rod(Beast.LEGS[leg].ankle, Vector3.zero):Inverse()
		for index = 1, 4 do -- костяшки
			local x = (index - 2.5) * 0.3
			ball(foot, V(0.24, 0.22, 0.34), toe * C(x, 0.42, -0.5), OLD)
		end
		local from = V(side * -0.5, 0.45, 0.1)
		put(foot, "Cone", V(0.17, 0.7, 0.17), toe * rod(from, from + V(side * -0.25, -0.25, -0.6)), BONE)
	end
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Parent = RED, 13, 1.1, head
	for _, side in { "L", "R" } do -- следы глаз на скорости: включает устройство
		local eyes = {}
		for _, part in shape:GetChildren() do
			if part.Name == "Eye" and (part:GetAttribute("At").X > 0) == (side == "R") then
				table.insert(eyes, part)
			end
		end
		local eye = eyes[1]
		local high, low = Instance.new("Attachment"), Instance.new("Attachment")
		high.Position, low.Position = V(0, 0.16, 0), V(0, -0.16, 0)
		high.Parent, low.Parent = eye, eye
		local trail = Instance.new("Trail")
		trail.Name, trail.Attachment0, trail.Attachment1, trail.Enabled = "EyeTrail", high, low, false
		trail.Color, trail.LightEmission, trail.LightInfluence = ColorSequence.new(RED, Color3.fromRGB(120, 0, 0)), 1, 0
		trail.Transparency, trail.WidthScale = NumberSequence.new(0.1, 1), NumberSequence.new(1, 0.2)
		trail.Lifetime, trail.MaxLength, trail.FaceCamera = 0.45, 90, true
		trail.Parent = eye
	end
end

local now -- { player, character, model, extras, gui, struck, side }
local speed = 30 -- ползунок
local function fx()
	return shared.MonsterFx
end
local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function tune()
	workspace:SetAttribute("BeastSpeed", speed)
	if now then
		now.extras[2]:SetAttribute("Speed", Beast.speed(speed))
	end
end
local function finish()
	local session = now
	now = nil
	if not session then
		return
	end
	for _, item in session.extras do
		item:Destroy()
	end
	session.model:Destroy()
	session.gui:Destroy()
	local root = session.character:FindFirstChild("HumanoidRootPart")
	if root then
		root.AssemblyLinearVelocity = Vector3.zero -- человеком на такой скорости не летит
	end
	local humanoid = session.character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end
local function panel(player)
	local gui = make("ScreenGui", nil, { Name = "BeastPanel", ResetOnSpawn = false })
	for _, info in { { "BeastStrike", "УДАР", 110, 36, 76 }, { "BeastTail", "ХВОСТ", 194, 36, 66 }, { "BeastHunt", "НАВОДКА", 110, 120, 76 } } do
		local button = make("TextButton", gui, {
			Name = info[1], Text = info[2], Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromHex("#F0F1F4"),
			BackgroundColor3 = Color3.fromHex("#6B6E75"), BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -info[3], 1, -info[4]), Size = UDim2.fromOffset(info[5], info[5]),
		})
		button:SetAttribute("Live", true)
		make("UICorner", button, { CornerRadius = UDim.new(1, 0) })
		make("UIStroke", button, { Color = Color3.fromHex("#C9CBD1"), Transparency = 0.5, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	end
	return api.add(gui, player:WaitForChild("PlayerGui"))
end
local function start(player)
	finish()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	humanoid.PlatformStand = true
	character:PivotTo(character:GetPivot() + Vector3.new(0, 4, 0))
	local grip = make("Attachment", root, { Name = "BeastGrip" })
	local extras = {
		grip,
		make("LinearVelocity", root, { Name = "BeastRun", Attachment0 = grip, MaxForce = math.huge, VectorVelocity = Vector3.zero, RelativeTo = Enum.ActuatorRelativeTo.World }),
		make("AlignOrientation", root, { Name = "BeastTurn", Attachment0 = grip, Mode = Enum.OrientationAlignmentMode.OneAttachment, MaxTorque = math.huge, Responsiveness = 60, CFrame = root.CFrame.Rotation }),
	}
	local model = shape:Clone()
	model:SetAttribute("MonsterPart", true) -- monster.luau уберёт вместе с превращением
	for _, part in model:GetChildren() do
		part.CFrame = root.CFrame * part:GetAttribute("At")
		if part:GetAttribute("Role") then
			make("Motor6D", part, { Name = "Hold", Part0 = root, Part1 = part })
		end
	end
	model.Parent = character
	now = { player = player, character = character, model = model, extras = extras, gui = panel(player), struck = 0, side = 1 }
	tune()
	local session = now
	task.spawn(function() -- снято превращение или вышел из игры
		while now == session and model:IsDescendantOf(workspace) do
			task.wait(0.4)
		end
		if now == session then
			finish()
		end
	end)
end

-- Сбить: чем быстрее, тем дальше улетает
local function throw(model, way, pace, amount)
	local humanoid, root = model:FindFirstChildOfClass("Humanoid"), model:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or root.AssemblyRootPart ~= root or model:FindFirstChildOfClass("ForceField") or model:GetAttribute("Pinned") then
		return false
	end
	local force = math.clamp(pace * 0.9, 80, 340)
	fx().sound(root, "rbxassetid://365001429", 1)
	if amount == math.huge then
		fx().bleed(root, 40)
	end
	fx().knock(model, humanoid, root, way, math.min(amount, humanoid.MaxHealth * 100), force)
	local victim = Players:GetPlayerFromCharacter(model)
	if victim then
		api.camera(victim, { Shake = 2 })
	end
	api.camera(now.player, { Shake = 0.9 })
	return true
end
api.connect(remote.OnServerEvent, function(player, what, model, pace, way)
	local session = now
	local mine = session and session.character:FindFirstChild("HumanoidRootPart")
	if not session or player ~= session.player or not mine then
		return
	elseif what == "jump" then
		session.model:SetAttribute("Flying", true)
		fx().sound(mine, fx().roar(), 1.2)
		return
	elseif what == "land" then
		session.model:SetAttribute("Flying", nil)
		fx().dust(mine)
		fx().sound(mine, "rbxassetid://365001429", 1.3)
		api.camera(player, { Shake = 1.5 })
		return
	end
	if typeof(model) ~= "Instance" or not model:IsA("Model") or type(pace) ~= "number" or pace ~= pace then
		return
	end
	pace = math.clamp(pace, 0, Beast.TOP * 1.5)
	if (model:GetPivot().Position - mine.Position).Magnitude > 60 + pace * 1.5 then
		return
	elseif what == "break" and shared.Barriers then
		local run = mine.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		if shared.Barriers.smash(model, if run.Magnitude > 1 then run.Unit else mine.CFrame.LookVector, pace) then
			api.camera(player, { Shake = 1 })
		end
	elseif what == "ram" and model ~= session.character and typeof(way) == "Vector3" and way.Magnitude > 0.5 and way.Magnitude < 2 then
		throw(model, way.Unit, pace, Beast.harm(pace, DAMAGE))
	end
end)
-- Удар лапой: всех перед мордой, стоя на месте тоже
local function strike(player)
	local session = now
	local root = session and session.player == player and session.character:FindFirstChild("HumanoidRootPart")
	if not root or os.clock() - session.struck < 0.7 then
		return
	end
	session.struck = os.clock()
	session.side = -session.side -- лапы по очереди
	session.model:SetAttribute("Side", session.side)
	session.model:SetAttribute("Bite", workspace:GetServerTimeNow())
	fx().sound(root, fx().roar(), 1)
	task.wait(0.28) -- урон, когда лапа опускается
	if now ~= session or not root.Parent then
		return
	end
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = { session.character }
	local seen = {}
	local look = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	for _, part in workspace:GetPartBoundsInBox(CFrame.lookAlong(root.Position + look * 9, look), Vector3.new(11, 13, 13), params) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and not seen[model] and model:FindFirstChildOfClass("Humanoid") then
			seen[model] = true
			throw(model, look, 110, Beast.harm((root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude, STRIKE))
		end
	end
end
-- Удар хвостом: оборот на месте, отбрасывает всех вокруг и ломает барьеры
local function lash(player)
	local session = now
	local root = session and session.player == player and session.character:FindFirstChild("HumanoidRootPart")
	if not root or os.clock() - session.struck < 1 then
		return
	end
	session.struck = os.clock()
	session.model:SetAttribute("Whip", workspace:GetServerTimeNow())
	fx().sound(root, fx().roar(), 1.3)
	local seen = {}
	for _ = 1, 4 do -- пока хвост идёт по кругу
		task.wait(0.11)
		if now ~= session or not root.Parent then
			return
		end
		local pace = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		for _, model in workspace:GetChildren() do
			local body = model ~= session.character and not seen[model] and model:FindFirstChildOfClass("Humanoid") and model:FindFirstChild("HumanoidRootPart")
			local gap = body and body.Position - root.Position
			if gap and math.abs(gap.Y) < 10 and (gap * Vector3.new(1, 0, 1)).Magnitude < SWEEP then
				seen[model] = true
				local out = gap * Vector3.new(1, 0, 1)
				out = if out.Magnitude > 0.5 then out.Unit else root.CFrame.LookVector
				throw(model, (out + out:Cross(Vector3.yAxis) * 0.6).Unit, 170, Beast.harm(pace, LASH)) -- вбок, куда идёт хвост
			end
		end
		local walls = shared.Barriers and workspace:FindFirstChild("Barriers")
		for _, model in if walls then walls:GetChildren() else {} do
			local gap = (model:GetPivot().Position - root.Position) * Vector3.new(1, 0, 1)
			if gap.Magnitude < SWEEP + 2 and gap.Magnitude > 0.1 then
				shared.Barriers.smash(model, gap.Unit, 150)
			end
		end
	end
end
api.onInput(function(player, kind, value)
	if kind ~= "button" then
		return
	elseif value == "BeastStrike" then
		strike(player)
	elseif value == "BeastTail" then
		lash(player)
	elseif value == "BeastHunt" and now and now.player == player then
		remote:FireClient(player, "hunt") -- цель выбирает устройство: src/client/Beast
	end
end)

-- Ползунок скорости: помнится между серверами
local store = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local touched, unsaved = false, false
api.onInput(function(player, kind, value)
	local amount = player.UserId == game.CreatorId and kind == "button" and tonumber(value:match("^BeastSpeed=(%d+)$"))
	if amount then
		speed, touched, unsaved = math.clamp(amount, 0, 100), true, true
		tune()
	end
end)
tune()
api.spawn(function()
	local ok, last = pcall(store.GetAsync, store, "beastSpeed")
	if ok and type(last) == "number" and not touched then
		speed = math.clamp(last, 0, 100)
		tune()
	end
	while true do
		task.wait(7)
		if unsaved then
			unsaved = false -- до записи: она долгая, и за это время ползунок могут сдвинуть снова
			unsaved = not pcall(store.SetAsync, store, "beastSpeed", speed) or unsaved
		end
	end
end)

api.eachPlayer(function(player)
	local function check()
		if player:GetAttribute("MonsterKind") == "beast" then
			if not now or now.character ~= player.Character then
				start(player)
			end
		elseif now and now.player == player then
			finish()
		end
	end
	api.connect(player:GetAttributeChangedSignal("MonsterKind"), check)
	check()
end)
api.connect(Players.PlayerRemoving, function(player)
	if now and now.player == player then
		finish()
	end
end)
api.onStop(finish)
return "Гончая готова"
