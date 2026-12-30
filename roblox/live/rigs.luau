-- Готовые тела Locust из магазина Roblox. Складывает заготовки в ServerStorage.MonsterBodies, надевает их monster.luau.
-- Движения у всех из набора Locust Ai Kit: здесь они сжимаются в числа и раздаются игрокам (src/client/Rig).
-- Скрипты моделей не запускаются. Имена тел: locust - ржавое, white - белое из набора, flesh - на пробу.
local api = ...
local HttpService = game:GetService("HttpService")
local InsertService = game:GetService("InsertService")

local KIT = 136437715028793 -- Locust Ai Kit, hackbaunhaker
local CLIPS = { idle = 5, walk = 3, run = 1, jumpscare = 2, spawn = 3, crouchidle = 10, crouchwalk = 3 } -- каждый какой кадр оставлять
local STEPS = "126556827742991,99382135018729,87859961098263,73060285710092"
local HIP = 13.41 -- высота таза над землёй в наборе
local BODIES = {
	{ name = "locust", asset = 100181559149807, base = "Locust", scale = 1.15 }, -- Locust_MorphTemplate, sekyrra1
	{ name = "white", asset = KIT, base = "RootPart", scale = 0.85 },
	{
		name = "flesh", asset = 139430823082724, base = "HumanoidRootPart", scale = 1.15, plant = true, -- Locust_ModelV2, Redcowfive
		names = {
			spine = "LowerTorso", ["spine.001"] = "MiddleTorso", ["spine.003"] = "UpperTorso",
			["spine.004"] = "NeckHead", ["spine.005"] = "NeckTail", ["spine.006"] = "Head",
			["upper_arm.L"] = "UpperArm.L", ["forearm.L"] = "LowerArm.L", ["hand.L"] = "Needle.L",
			["upper_arm.R"] = "UpperArm.R", ["forearm.R"] = "LowerArm.R", ["hand.R"] = "Needle.R",
			["thigh.L"] = "UpperLeg.L", ["shin.L"] = "LowerLeg.L", ["thigh.R"] = "UpperLeg.R", ["shin.R"] = "LowerLeg.R",
		},
	},
}

-- Кости по порядку от корня: своё имя, имя в наборе, место в прямой стойке (в осях монстра, вперёд -Z)
local function chain(base, start, names)
	local list = {}
	local function walk(parent, name, world)
		for _, bone in parent:GetChildren() do
			if bone:IsA("Bone") then
				local rest = world * bone.CFrame
				table.insert(list, {
					bone = bone, name = bone.Name, parent = name, rest = bone.CFrame, world = rest,
					as = if names then names[bone.Name] else bone.Name,
				})
				walk(bone, bone.Name, rest)
			end
		end
	end
	walk(base, nil, start)
	return list
end

-- Поворот, который кладёт одно направление на другое
local function between(from, to)
	local axis, angle = from:Cross(to), math.acos(math.clamp(from:Dot(to), -1, 1))
	return if axis.Magnitude > 1e-4 then CFrame.fromAxisAngle(axis.Unit, angle) else CFrame.identity
end

-- Перенести кадр набора на другое тело: оси костей и исходная стойка (руки в стороны) у него свои
local function retarget(found, kit, body, kitBase, bodyBase)
	local a, b, result = {}, {}, {}
	for _, bone in kit do
		a[bone.name] = (if bone.parent then a[bone.parent] else kitBase) * bone.rest * (found[bone.name] or CFrame.identity)
	end
	for _, bone in body do
		local here = (if bone.parent then b[bone.parent] else bodyBase.Rotation) * bone.rest.Rotation
		local twin = bone.twin
		if twin then
			b[bone.name] = a[twin.name].Rotation * twin.world.Rotation:Inverse() * bone.straight
			local shift
			if bone.parent or not twin.parent then
				local above = if twin.parent then a[twin.parent] else kitBase
				shift = (above * twin.rest).Rotation * (found[twin.name] or CFrame.identity).Position
			else -- корневая кость тела соответствует тазу набора: берём весь его путь
				shift = a[twin.name].Position - twin.world.Position
			end
			result[bone.as] = here:Inverse() * b[bone.name] + here:Inverse() * shift
		else
			b[bone.name] = here
		end
	end
	return result
end

-- Анимация -> короткая запись: время кадров, повороты (ось * угол, тысячные) и сдвиги (сотые)
local function record(frames, every, adapt)
	local data, moved = { times = {}, turns = {}, moves = {} }, {}
	for index, frame in frames do
		if index % every ~= 1 % every and index ~= #frames then
			continue
		end
		table.insert(data.times, math.round((frame.time - frames[1].time) * 1000) / 1000)
		for name, at in adapt(frame.found) do
			local axis, angle = at:ToAxisAngle()
			local turns, moves = data.turns[name] or {}, data.moves[name] or {}
			data.turns[name], data.moves[name] = turns, moves
			for _, value in { axis.X, axis.Y, axis.Z } do
				table.insert(turns, math.round(value * angle * 1000))
			end
			for _, value in { at.X, at.Y, at.Z } do
				table.insert(moves, math.round(value * 100))
				moved[name] = moved[name] or math.abs(value) > 0.01
			end
		end
	end
	for name in data.moves do
		if not moved[name] then
			data.moves[name] = nil
		end
	end
	if next(data.moves) == nil then
		data.moves = { none = {} } -- пустая таблица в JSON стала бы списком
	end
	return HttpService:JSONEncode(data)
end

local function readFrames(sequence)
	local frames = {}
	for _, frame in sequence:GetKeyframes() do
		local found = {}
		for _, item in frame:GetDescendants() do
			if item:IsA("Pose") and item.Weight > 0 then
				found[item.Name] = item.CFrame
			end
		end
		table.insert(frames, { time = frame.Time, found = found })
	end
	table.sort(frames, function(one, two)
		return one.time < two.time
	end)
	return frames
end

local bodies, clips = Instance.new("Folder"), Instance.new("Folder")
bodies.Name, clips.Name = "MonsterBodies", "RigClips"
api.add(bodies, game:GetService("ServerStorage"))
api.add(clips, game:GetService("ReplicatedStorage"))

local function build(info, source, kit, kitBase, sequences)
	local base = source:FindFirstChild(info.base, true)
	local figure = base.Parent
	local start = figure.HumanoidRootPart.CFrame:ToObjectSpace(base.CFrame)
	local body = chain(base, start, info.names)
	local hip, low = 0, math.huge
	for _, bone in body do
		bone.twin = bone.as and kit[bone.as]
		bone.straight = bone.world.Rotation
		if bone.twin then
			local turn = between(bone.world.YVector, bone.twin.world.YVector)
			if select(2, turn:ToAxisAngle()) > math.rad(20) then
				bone.straight = turn * bone.straight
				bone.bone:SetAttribute("Straight", turn)
			end
			bone.bone:SetAttribute("As", bone.as)
		end
		if bone.as == "LowerTorso" then
			hip = bone.world.Y
		end
		low = math.min(low, bone.world.Y)
	end
	local ground = if info.names then 0 else low -- у тел набора корневая кость лежит на земле
	local size = info.scale * HIP / (hip - ground)

	local set = Instance.new("Folder")
	set.Name = info.name
	for name, every in CLIPS do
		local value = Instance.new("StringValue")
		value.Name = name
		value.Value = record(sequences[name], every, function(found)
			return retarget(found, kit.list, body, kitBase, start)
		end)
		value.Parent = set
		task.wait()
	end
	set.Parent = clips

	local model = Instance.new("Model")
	model.Name = "LocustBody"
	for _, item in figure:GetChildren() do
		if item == base or (item:IsA("MeshPart") and item.Transparency < 1) then
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery, item.Massless = false, false, false, false, true
			item.Parent = model
		end
	end
	base.Name = "RootPart"
	for _, item in model:GetDescendants() do
		local loose = item:IsA("JointInstance")
			and not (item.Part0 and item.Part1 and item.Part0:IsDescendantOf(model) and item.Part1:IsDescendantOf(model))
		if loose or item:IsA("LuaSourceContainer") or item:IsA("Sound") or item:IsA("WeldConstraint") or item:IsA("Light") then
			item:Destroy()
		end
	end
	model.PrimaryPart = base
	model:ScaleTo(size)
	model:SetAttribute("Scale", info.scale)
	model:SetAttribute("Foot", CFrame.new(0, (start.Y - ground) * size, 0) * start.Rotation)
	model:SetAttribute("Plant", info.plant)
	model:SetAttribute("Clips", info.name)
	model:SetAttribute("StepSounds", STEPS)
	model:SetAttribute("WalkPace", 4.9 * info.scale) -- измерено по ногам в анимациях
	model:SetAttribute("RunPace", 15 * info.scale)
	model:AddTag("Rig")
	model.Name = info.name
	model.Parent = bodies
end

api.spawn(function()
	local ok, loaded = pcall(InsertService.LoadAsset, InsertService, KIT)
	if not ok then
		warn("[Тела] набор не загрузился:", loaded)
		return
	end
	local source = loaded:FindFirstChild("RootPart", true).Parent
	local kitBase = source.HumanoidRootPart.CFrame:ToObjectSpace(source.RootPart.CFrame)
	local kit = { list = chain(source.RootPart, kitBase) }
	for _, bone in kit.list do
		kit[bone.name] = bone
	end
	local sequences = {}
	for name in CLIPS do
		sequences[name] = readFrames(source.AnimSaves[name])
		task.wait()
	end
	for _, info in BODIES do
		local done, problem = pcall(function()
			local model = if info.asset == KIT then loaded else InsertService:LoadAsset(info.asset)
			build(info, model, kit, kitBase, sequences)
			if model ~= loaded then
				model:Destroy()
			end
		end)
		if not done then
			warn(`[Тела] {info.name}: {problem}`)
		end
	end
	loaded:Destroy()
end)
return "Тела готовятся"
