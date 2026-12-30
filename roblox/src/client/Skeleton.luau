--!nonstrict
-- Скелет organator (модуль 2sweett4me): из поз по умолчанию (InitialPoses) и углов ролей считает кости.
-- Всё в осях корня модели, который стоит на земле: -Z вперёд, Y вверх.
local Skeleton = {}

local UNIT = 0.31905 -- единицы InitialPoses в студы при масштабе модели 1
-- Кость -> роль из Gait. У автора Arm.R стоит слева, поэтому стороны по месту, а не по имени.
Skeleton.ROLES = {
	Bone = "Root", ["Bone.002"] = "Waist", ["Bone.003"] = "Neck",
	["Arm.R.002"] = "LeftShoulder", ["Arm.R.003"] = "LeftElbow", ["Arm.R.004"] = "LeftWrist",
	["Arm.L.002"] = "RightShoulder", ["Arm.L.003"] = "RightElbow", ["Arm.L.004"] = "RightWrist",
	["Leg.L.001"] = "LeftHip", ["Leg.L.002"] = "LeftKnee", ["Leg.R.001"] = "RightHip", ["Leg.R.002"] = "RightKnee",
}
-- В исходной позе руки разведены в стороны; эти кости сперва опускаем вдоль тела: { следующая кость, куда смотрит }
local DOWN = {
	["Arm.R.002"] = { "Arm.R.003", Vector3.new(-0.2, -1, 0) }, ["Arm.R.003"] = { "Arm.R.004", Vector3.new(-0.1, -1, -0.12) },
	["Arm.L.002"] = { "Arm.L.003", Vector3.new(0.2, -1, 0) }, ["Arm.L.003"] = { "Arm.L.004", Vector3.new(0.1, -1, -0.12) },
}

local function between(from, to)
	from, to = from.Unit, to.Unit
	local axis = from:Cross(to)
	if axis.Magnitude < 1e-4 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(from:Dot(to), -1, 1)))
end

-- bones: список { name, parent (имя или nil), rest = CFrame из InitialPoses }
function Skeleton.build(bones, scale)
	local unit, rig = UNIT * scale, { order = {}, base = {}, offset = {}, parent = {}, feet = {} }
	local byName, rest = {}, {}
	for _, item in bones do
		byName[item.name] = item
	end
	local function place(name)
		if rest[name] then
			return rest[name]
		end
		local item = byName[name]
		local above = if item.parent then place(item.parent) else CFrame.Angles(0, math.pi, 0)
		local at = CFrame.new(item.rest.Position * unit) * item.rest.Rotation
		rest[name], rig.offset[name], rig.parent[name] = above * at, at.Position, item.parent
		table.insert(rig.order, name)
		return rest[name]
	end
	for name in byName do
		place(name)
	end
	local lowered = {}
	for _, name in rig.order do
		local down, parent = DOWN[name], rig.parent[name]
		lowered[name] = if down and rest[down[1]]
			then between(rest[down[1]].Position - rest[name].Position, down[2])
			else (parent and lowered[parent] or CFrame.identity)
		rig.base[name] = lowered[name] * rest[name].Rotation
	end
	for _, name in { "Leg.L.002", "Leg.R.002" } do
		local at = rest[name].Position
		rig.feet[name] = rig.base[name]:Inverse() * Vector3.new(0, -at.Y, 0)
	end
	return rig
end

-- angles: роль -> { x, y, z } в градусах. Возвращает кости и сдвиг, при котором нижняя ступня стоит на земле.
function Skeleton.solve(rig, angles)
	local delta, world, low = {}, {}, math.huge
	for _, name in rig.order do
		local parent = rig.parent[name]
		local turn = parent and delta[parent] or CFrame.identity
		local angle = angles[Skeleton.ROLES[name]]
		delta[name] = if angle then turn * CFrame.Angles(math.rad(angle[1]), math.rad(angle[2]), math.rad(angle[3])) else turn
		local from = if parent then world[parent] else CFrame.Angles(0, math.pi, 0)
		world[name] = (delta[name] * rig.base[name]) + from * rig.offset[name]
		if rig.feet[name] then
			low = math.min(low, (world[name] * rig.feet[name]).Y)
		end
	end
	return world, -low
end

return Skeleton
