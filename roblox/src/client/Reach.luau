--!nonstrict
-- Длинные острые конечности и наведение иглы для тел с меткой Rig (Locust).
--   Long на модели: JSON { arm, leg = во сколько раз длиннее кости, needle, foot = насколько длиннее острия, tip = длина иглы }
--   AimR, AimL: JSON { part = "body" | "head", on = 0..1, over = насколько остриё выходит за цель, seconds };
--   AimTarget (ObjectValue): кого колоть. Игла входит горизонтально, то есть под прямым углом к стоящему телу.
local HttpService = game:GetService("HttpService")
local Reach = {}
local DARK, STEEL = Color3.fromRGB(20, 17, 18), Color3.fromRGB(38, 32, 33)
local LONGER = { ["LowerArm.L"] = "arm", ["LowerArm.R"] = "arm", ["Needle.L"] = "arm", ["Needle.R"] = "arm", ["LowerLeg.L"] = "leg", ["LowerLeg.R"] = "leg" }

function Reach.read(text)
	local ok, data = pcall(HttpService.JSONDecode, HttpService, text or "")
	return if ok and type(data) == "table" then data else nil
end

-- Насколько сдвинуть кость от родителя
function Reach.stretch(long, name)
	return if long and LONGER[name] then long[LONGER[name]] or 1 else 1
end

function Reach.between(from, to)
	local axis = from:Cross(to)
	if axis.Magnitude < 1e-5 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(from:Dot(to), -1, 1)))
end

-- Плечо, цель, длины -> локоть, запястье, направление иглы. want - куда смотрит игла, over - насколько прошла насквозь
function Reach.solve(shoulder, target, upper, lower, needle, over, side)
	local flat = (target - shoulder) * Vector3.new(1, 0, 1)
	local way = if flat.Magnitude > 0.5 then flat.Unit else -Vector3.zAxis
	local wrist = target - way * (needle - over)
	local line = wrist - shoulder
	local long, short = upper + lower - 0.05, math.abs(upper - lower) + 0.3
	local far = math.clamp(line.Magnitude, short, long)
	line = if line.Magnitude > 1e-3 then line.Unit else way
	if far ~= (wrist - shoulder).Magnitude then -- не дотянуться ровно: игла смотрит в цель с того места, куда рука достала
		wrist = shoulder + line * far
		local rest = target - wrist
		way = if rest.Magnitude > 0.5 then rest.Unit else way
	end
	local along = (upper * upper - lower * lower + far * far) / (2 * far)
	local bend = math.sqrt(math.max(upper * upper - along * along, 0))
	local pole = Vector3.new(side * 0.8, 0.25, 0.9) -- локоть наружу и назад
	pole -= line * pole:Dot(line)
	return shoulder + line * along + pole.Unit * bend, wrist, way
end

local function part(rig, model, root, name, color, build)
	local item = Instance.new("Part")
	item.Name, item.Color, item.Material, item.Size = name, color, Enum.Material.SmoothPlastic, Vector3.one * 0.2
	item.CanCollide, item.CanQuery, item.CanTouch, item.Massless, item.CastShadow = false, false, false, true, false
	build(item)
	local joint = Instance.new("Motor6D")
	joint.Part0, joint.Part1 = root, item
	item.CFrame = root.CFrame
	joint.Parent = item
	item.Parent = model
	return joint
end
-- Конус смотрит остриём вдоль +Y, начало координат в середине
local function cone(radius, length)
	return function(item)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType, mesh.MeshId = Enum.MeshType.FileMesh, "rbxassetid://1033714"
		mesh.Scale = Vector3.new(radius, length / 0.75, radius)
		mesh.Parent = item
	end
end
local function rod(width, length)
	return function(item)
		item.Shape, item.Size = Enum.PartType.Cylinder, Vector3.new(length, width, width)
	end
end
local LAY = CFrame.Angles(0, 0, math.pi / 2) -- ось цилиндра X кладём вдоль Y

-- Шипы и стержни видны только на устройстве, сервер о них не знает
function Reach.dress(rig, model, root)
	local long = rig.long
	rig.extra = {}
	local function add(bone, name, color, shape, at)
		if rig.names[bone] then
			table.insert(rig.extra, { entry = rig.names[bone], joint = part(rig, model, root, name, color, shape), at = at })
		end
	end
	for _, side in { "L", "R" } do
		local tip = long.tip + long.needle
		add("Needle." .. side, "Spike", DARK, cone(0.3, tip * 0.62), CFrame.new(0, tip * 0.69, 0))
		local shin = rig.names["LowerLeg." .. side]
		if shin then
			add("LowerLeg." .. side, "Spike", DARK, cone(0.55, long.foot + 4), CFrame.new(0, shin.tip - (long.foot + 4) / 2, 0))
		end
		local upper, lower, thigh = rig.names["LowerArm." .. side], rig.names["Needle." .. side], shin
		add("UpperArm." .. side, "Rod", STEEL, rod(0.42, upper.reach), CFrame.new(0, upper.reach / 2, 0) * LAY)
		add("LowerArm." .. side, "Rod", STEEL, rod(0.34, lower.reach), CFrame.new(0, lower.reach / 2, 0) * LAY)
		add("UpperLeg." .. side, "Rod", STEEL, rod(0.55, thigh.reach), CFrame.new(0, thigh.reach / 2, 0) * LAY)
		-- Острые локти и колени: { кость, куда смотрит в осях монстра }
		rig.blades = rig.blades or {}
		for _, info in { { "LowerArm." .. side, Vector3.new(0, 0.35, 1), 0.26, 2.6 }, { "LowerLeg." .. side, Vector3.new(0, 0.3, -1), 0.3, 1.9 } } do
			local entry = rig.names[info[1]]
			local way = entry.straight:Inverse() * info[2].Unit
			local turn = Reach.between(Vector3.yAxis, way)
			add(info[1], "Spike", DARK, cone(info[3], info[4]), turn * CFrame.new(0, info[4] / 2, 0))
		end
	end
end

function Reach.follow(rig, up)
	for _, item in rig.extra or {} do
		item.joint.Transform = CFrame.new(0, up, 0) * item.entry.now * item.at
	end
end

-- Сила и глубина наведения каждой руки сейчас; last - где цель в осях root
function Reach.update(rig, model, root)
	local holder = model:FindFirstChild("AimTarget")
	local target = holder and holder.Value
	rig.aims = rig.aims or { R = { on = 0, over = 0 }, L = { on = 0, over = 0 } }
	for side, aim in rig.aims do
		local text = model:GetAttribute("Aim" .. side)
		if text ~= aim.text then
			local data = Reach.read(text) or { on = 0, over = aim.over, seconds = 0.25, part = aim.part }
			if aim.on < 0.02 then
				aim.over = data.over or 0
			end
			aim.text, aim.data, aim.fromOn, aim.fromOver, aim.start = text, data, aim.on, aim.over, os.clock()
		end
		local data = aim.data
		if data then
			local share = math.clamp((os.clock() - aim.start) / math.max(data.seconds or 0.2, 0.01), 0, 1)
			share = if data.fast then share * share else share * share * (3 - 2 * share)
			aim.on = aim.fromOn + ((data.on or 0) - aim.fromOn) * share
			aim.over = aim.fromOver + ((data.over or 0) - aim.fromOver) * share
		end
		local victim = target and target:FindFirstChild(if data and data.part == "head" then "Head" else "HumanoidRootPart")
		if victim then
			aim.last = root.CFrame:PointToObjectSpace(victim.Position)
		end
	end
	return rig.aims
end

-- Строка для отчёта: промах мимо оси иглы, наклон к горизонту, насколько остриё за целью
function Reach.report(side, on, needle, length, goal)
	local along = needle.YVector
	local far = (goal - needle.Position):Dot(along)
	local miss = (goal - needle.Position) - along * far
	return ` {side} сила {on // 0.01 / 100} мимо {miss.Magnitude // 0.1 / 10} наклон {math.round(math.deg(math.asin(math.clamp(along.Y, -1, 1))))} за целью {(length - far) // 0.1 / 10}`
end

-- Навести руки тела Rig. Меняет now и turn костей руки; up - насколько поднято всё тело
function Reach.aim(rig, model, root, up)
	for side, aim in Reach.update(rig, model, root) do
		local upper, lower, needle = rig.names["UpperArm." .. side], rig.names["LowerArm." .. side], rig.names["Needle." .. side]
		if aim.on > 0.001 and aim.last and upper and lower and needle then
			local shoulder = upper.now.Position
			local elbow, wrist, way = Reach.solve(
				shoulder, aim.last - Vector3.new(0, up, 0), lower.reach, needle.reach, rig.long.tip + rig.long.needle, aim.over, if side == "R" then 1 else -1
			)
			local ways = { { upper, (elbow - shoulder).Unit }, { lower, (wrist - elbow).Unit }, { needle, way } }
			for _, item in ways do
				local entry = item[1]
				local above = rig.bones[entry.parent].now
				local at = above * entry.rest
				local old = (at * entry.turn)
				local goal = Reach.between(old.YVector, item[2]) * old.Rotation
				entry.turn = at.Rotation:Inverse() * old.Rotation:Lerp(goal, aim.on) + entry.turn.Position * (1 - aim.on)
				entry.now = at * entry.turn
			end
			rig.aimInfo = (rig.aimInfo or "") .. Reach.report(side, aim.on, needle.now, rig.long.tip + rig.long.needle, aim.last - Vector3.new(0, up, 0))
		end
	end
end

Reach.part, Reach.cone, Reach.DARK = part, cone, DARK
return Reach
