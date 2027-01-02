--!nonstrict
-- Проигрывает готовые анимации на телах из костей (модели с меткой Rig) на устройстве каждого игрока.
-- Сервер задаёт только данные в атрибутах модели:
--   Scale: размер тела (сдвиги костей растут вместе с ним);
--   Clips: имя папки в ReplicatedStorage.RigClips; в ней по StringValue на анимацию (idle, walk, run, ...);
--   Act: JSON { clip, from, to, rate, loop, fade, upper } — сыграть анимацию поверх ходьбы (loop — повторять
--     отрезок from..to, upper — на ходу ноги шагают сами);
--   Pose: JSON { angles = { Кость = {x, y, z, отставание 0..0.9} }, seconds, style, way } — поза, way: In или Out;
--   Long, AimR, AimL, AimTarget: длинные острые конечности и наведение иглы, см. Reach;
--   WalkPace, RunPace: с какой скоростью анимация идёт сама; StepSounds: номера звуков через запятую.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local Leap = require(script.Parent:WaitForChild("Leap")) :: any
local Reach = require(script.Parent:WaitForChild("Reach")) :: any

-- Кость -> роль в Gait для прыжка
local ROLES = {
	LowerTorso = "Root", MiddleTorso = "Waist", NeckHead = "Neck",
	["UpperArm.L"] = "LeftShoulder", ["LowerArm.L"] = "LeftElbow", ["Needle.L"] = "LeftWrist",
	["UpperArm.R"] = "RightShoulder", ["LowerArm.R"] = "RightElbow", ["Needle.R"] = "RightWrist",
	["UpperLeg.L"] = "LeftHip", ["LowerLeg.L"] = "LeftKnee", ["UpperLeg.R"] = "RightHip", ["LowerLeg.R"] = "RightKnee",
}

local LEGS = {
	Root = true, SMILE = true, LowerTorso = true, Waist = true,
	["UpperLeg.L"] = true, ["LowerLeg.L"] = true, ["UpperLeg.R"] = true, ["LowerLeg.R"] = true,
}
local ZERO = CFrame.identity
local rigs = {}
local library = {}

local function json(text)
	local ok, data = pcall(HttpService.JSONDecode, HttpService, text)
	return if ok and type(data) == "table" then data else nil
end

-- Кадры хранятся числами: поворот как ось * угол (тысячные), сдвиг в сотых
local function clip(set, name, scale)
	local key = `{set}/{name}/{scale}`
	if library[key] == nil then
		local folder = ReplicatedStorage:FindFirstChild("RigClips")
		local item = folder and folder:FindFirstChild(set) and folder[set]:FindFirstChild(name)
		local data = item and json(item.Value)
		if not data then
			return nil -- ещё не пришло с сервера
		end
		local tracks = {}
		for bone, turns in data.turns do
			local moves, frames = data.moves[bone], {}
			for index = 1, #turns, 3 do
				local axis = Vector3.new(turns[index], turns[index + 1], turns[index + 2]) / 1000
				local frame = if axis.Magnitude > 1e-4 then CFrame.fromAxisAngle(axis.Unit, axis.Magnitude) else ZERO
				if moves then
					frame += Vector3.new(moves[index], moves[index + 1], moves[index + 2]) / 100 * scale
				end
				table.insert(frames, frame)
			end
			tracks[bone] = frames
		end
		library[key] = { times = data.times, length = data.times[#data.times], tracks = tracks }
	end
	return library[key]
end

local function sampler(source, time)
	if not source then
		return function()
			return ZERO
		end
	end
	local times = source.times
	local low, high = 1, #times
	while high - low > 1 do
		local middle = (low + high) // 2
		if times[middle] <= time then
			low = middle
		else
			high = middle
		end
	end
	local alpha = math.clamp((time - times[low]) / math.max(times[high] - times[low], 1e-4), 0, 1)
	return function(name)
		local track = source.tracks[name]
		return if track then track[low]:Lerp(track[high], alpha) else ZERO
	end
end

local function build(model)
	local base = model:FindFirstChild("RootPart")
	local weld = base and base:FindFirstChild("RigWeld")
	if not weld then
		return nil
	end
	local rig = {
		base = weld.C0, scale = model:GetAttribute("Scale") or 1, bones = {}, names = {}, joints = {}, leap = Leap.new(), walk = 0, run = 0, crawl = 0, low = 0, tight = false, lookUp = 0, ground = weld:GetAttribute("Ground"), moving = 0, fast = 0, legs = 0, lift = 0,
		act = nil, actText = nil, actTime = 0, actWeight = 0, poseText = nil, started = 0, seconds = 1, style = Enum.EasingStyle.Sine, up = {},
	}
	rig.long = Reach.read(model:GetAttribute("Long"))
	local shift = Vector3.zero -- на сколько ниже стала кость из-за растянутых костей выше
	local function walk(parent, index, world, shift)
		for _, bone in parent:GetChildren() do
			if bone:IsA("Bone") then
				local name = bone:GetAttribute("As") or bone.Name
				local place = bone.CFrame.Rotation + bone.CFrame.Position * Reach.stretch(rig.long, name)
				local rest = world * place
				local lower = shift + (rest.Position - (world * bone.CFrame).Position)
				local straight = (bone:GetAttribute("Straight") or ZERO) * rest.Rotation
				local entry = {
					bone = bone, name = name, parent = index, rest = place, fix = bone.CFrame:Inverse() * place, reach = place.Position.Magnitude,
					world = rest, straight = straight, turn = ZERO, now = rest,
				}
				table.insert(rig.bones, entry)
				rig.names[entry.name] = entry
				if name:find("^LowerLeg") then -- длина от колена до острия
					entry.tip = rest.Position.Y - lower.Y - weld:GetAttribute("Ground") + (rig.long and rig.long.foot or 0)
				end
				walk(bone, #rig.bones, rest, lower)
			end
		end
	end
	walk(base, nil, weld.C0, shift)
	local shin = rig.names["LowerLeg.R"]
	-- Ноги длиннее - тело выше
	rig.raise = if shin then rig.ground - (shin.world.Position.Y - shin.tip) else 0
	rig.lift = rig.raise
	return if #rig.bones > 0 then rig else nil
end

local function readPose(rig, text)
	rig.poseText = text
	local data = text and json(text)
	local angles = data and data.angles or {}
	rig.started, rig.seconds = os.clock(), math.clamp(tonumber(data and data.seconds) or 0.3, 0.01, 10)
	local found, style = pcall(function()
		return Enum.EasingStyle[data.style or "Sine"]
	end)
	rig.style = if found then style else Enum.EasingStyle.Sine
	rig.way = if data and data.way == "In" then Enum.EasingDirection.In elseif data and data.way == "Out" then Enum.EasingDirection.Out else Enum.EasingDirection.InOut
	for name in rig.names do
		local angle = angles[name]
		local joint = rig.joints[name] or { now = ZERO, amount = 0 }
		rig.joints[name] = joint
		joint.from, joint.fromAmount = joint.now, joint.amount
		if type(angle) == "table" then
			joint.to = CFrame.Angles(math.rad(angle[1]), math.rad(angle[2]), math.rad(angle[3]))
			joint.toAmount, joint.delay = 1, math.clamp(angle[4] or 0, 0, 0.9)
			if joint.amount < 0.05 then
				joint.from = joint.to
			end
		else
			joint.to, joint.toAmount, joint.delay = joint.now, 0, 0
		end
	end
end

local function step(model, root, volume)
	local ids = string.split(model:GetAttribute("StepSounds") or "", ",")
	local id = ids[math.random(#ids)]
	if id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Volume = `rbxassetid://{id}`, volume
	sound.PlaybackSpeed = 0.92 + math.random() * 0.16
	sound.RollOffMaxDistance = 200
	sound.Parent = root
	sound:Play()
	Debris:AddItem(sound, 1.6)
end

local function advance(model, rig, delta)
	local character = model.Parent
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local velocity = root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = flat.Magnitude
	local way = if flat:Dot(root.CFrame.LookVector) < -0.3 * speed then -1 else 1
	local stand = -(rig.ground or -9)
	local leaping = Leap.update(rig.leap, root, stand, character, delta)
	local turns, landing = nil, 0
	if leaping then
		turns, landing = Leap.turns(rig.leap)
	end
	local flying = rig.leap.air > 0.5
	local soft = 1 - math.exp(-delta * 9)
	rig.moving += (math.clamp(speed / 3, 0, 1) * (1 - rig.leap.air) - rig.moving) * soft
	rig.fast += (math.clamp((speed - 7) / 8, 0, 1) - rig.fast) * soft

	local set, scale = model:GetAttribute("Clips"), rig.scale
	local idle, walk, run = clip(set, "idle", scale), clip(set, "walk", scale), clip(set, "run", scale)
	if not (idle and walk and run) then
		return
	end
	if not flying then
		rig.walk = (rig.walk + delta * way * math.min(speed / (model:GetAttribute("WalkPace") or 5), 2.5)) % walk.length
		rig.run = (rig.run + delta * way * math.min(speed / (model:GetAttribute("RunPace") or 14), 2.8)) % run.length
	end
	local fromIdle, fromWalk, fromRun = sampler(idle, os.clock() % idle.length), sampler(walk, rig.walk), sampler(run, rig.run)

	local actText = model:GetAttribute("Act")
	if actText ~= rig.actText then
		rig.actText = actText
		local act = actText and json(actText)
		if act then
			rig.act, rig.actTime = act, act.from or 0
		end
	end
	local act, fromAct = rig.act, nil
	if act then
		local source = clip(set, act.clip, scale)
		local from, to = act.from or 0, act.to or (source and source.length or 0)
		rig.actTime += delta * (act.rate or 1)
		if rig.actTime > to then
			rig.actTime = if act.loop then from + (rig.actTime - from) % math.max(to - from, 0.05) else to
		end
		local fade = delta / math.max(act.fade or 0.3, 0.01)
		rig.actWeight = math.clamp(rig.actWeight + (if actText and source then fade else -fade), 0, 1)
		fromAct = sampler(source, rig.actTime)
		if rig.actWeight == 0 and not actText then
			rig.act = nil
		end
	end

	local poseText = model:GetAttribute("Pose")
	if poseText ~= rig.poseText then
		readPose(rig, poseText)
	end
	local progress = (os.clock() - rig.started) / rig.seconds
	for _, joint in rig.joints do
		-- Отстающие суставы начинают позже, но приходят вместе со всеми
		local alpha = TweenService:GetValue(math.clamp((progress - joint.delay) / (1 - joint.delay), 0, 1), rig.style, rig.way)
		joint.now = joint.from:Lerp(joint.to, alpha)
		joint.amount = math.clamp(joint.fromAmount + (joint.toAmount - joint.fromAmount) * alpha, 0, 1)
	end

	-- Под низким потолком и по кнопке (Crouch) пригибается: анимации crouchidle и crouchwalk
	local ground = rig.ground or rig.bones[1].world.Y
	if os.clock() > rig.lookUp then
		rig.lookUp = os.clock() + 0.1
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { character }
		params.RespectCanCollide = true
		local need = 23.5 * scale + ground + rig.raise -- от центра тела до макушки
		rig.tight = workspace:Raycast(root.Position, Vector3.new(0, need + (if rig.tight then 1 else 0), 0), params) ~= nil
	end
	rig.low += ((if rig.tight or model:GetAttribute("Crouch") then 1 else 0) - rig.low) * (1 - math.exp(-delta * 6))
	local crouch, crawl = nil, nil
	if rig.low > 0.01 then
		crouch, crawl = clip(set, "crouchidle", scale), clip(set, "crouchwalk", scale)
	end
	if crawl then
		rig.crawl = (rig.crawl + delta * way * math.min(speed / (model:GetAttribute("WalkPace") or 5), 3.5)) % crawl.length
	end
	local fromCrouch = crouch and sampler(crouch, os.clock() % crouch.length)
	local fromCrawl = crawl and sampler(crawl, rig.crawl)

	-- Ноги ставим на землю в позах, в приседе и всегда у тел с другой длиной ног (Plant)
	local legs = math.max(if fromCrawl then rig.low else 0, landing, if model:GetAttribute("Plant") and not flying then 1 else 0) * (1 - rig.actWeight)
	for _, entry in rig.bones do
		local name = entry.name
		local above = if entry.parent then rig.bones[entry.parent] else nil
		local at = (if above then above.now else rig.base) * entry.rest
		local turn = fromIdle(name):Lerp(fromWalk(name):Lerp(fromRun(name), rig.fast), rig.moving)
		if fromCrouch and fromCrawl then
			turn = turn:Lerp(fromCrouch(name):Lerp(fromCrawl(name), rig.moving), rig.low)
		end
		if fromAct and rig.actWeight > 0 then
			local weight = rig.actWeight * (if act.upper and LEGS[name] then 1 - rig.moving else 1)
			turn = turn:Lerp(fromAct(name), weight * weight * (3 - 2 * weight))
		end
		-- Прыжок добавляется к движению: каждая роль поворачивает кость вслед за родителем в осях тела
		local before = if above then above.delta else ZERO
		local jump = turns and turns[ROLES[name]]
		entry.delta = if jump then before * jump else before
		if jump then
			local now = (at * turn).Rotation
			turn = at.Rotation:Inverse() * (entry.delta * before:Inverse() * now) + turn.Position
		end
		local joint = rig.joints[name]
		if joint and joint.amount > 0 then
			local amount = joint.amount * (if LEGS[name] then 1 - rig.moving else 1)
			if LEGS[name] then
				legs = math.max(legs, amount)
			end
			-- Углы считаются в осях тела от прямой стойки, вслед за костью-родителем
			local parentNow = (if above then above.now else rig.base).Rotation
			local parentRest = (if above then above.straight else rig.base.Rotation)
			local goal = parentNow * parentRest:Inverse() * joint.now * entry.straight
			local now = (at * turn).Rotation:Lerp(goal, amount)
			turn = at.Rotation:Inverse() * now + turn.Position
		end
		entry.turn, entry.now = turn, at * turn
	end

	-- Концы ног: звук шага, а в позах ещё и постановка нижней ноги на землю
	local lowest = math.huge
	for _, side in { "L", "R" } do
		local shin = rig.names["LowerLeg." .. side]
		if shin then
			local rest = shin.world
			local down = rest.Rotation:Inverse() * Vector3.new(0, -shin.tip, 0)
			local tip = (shin.now * down).Y - ground + rig.raise
			lowest = math.min(lowest, tip)
			if tip > 0.45 * scale then
				rig.up[side] = true
			elseif tip < 0.1 * scale and rig.up[side] and not flying then
				rig.up[side] = false
				if rig.moving > 0.3 then
					step(model, root, 0.7 + 0.8 * rig.fast)
				end
			end
		end
	end
	local lift = rig.raise + (if lowest < math.huge then math.clamp(-lowest, -14, 6) * legs else 0)
	rig.lift += (lift - rig.lift) * (1 - math.exp(-delta * 30))
	rig.aimInfo = nil
	if rig.long then
		Reach.aim(rig, model, root, rig.lift)
		if not rig.extra then
			Reach.dress(rig, model, root)
		end
		Reach.follow(rig, rig.lift)
	end
	local first = rig.bones[1]
	first.turn = (rig.base * first.rest):Inverse() * CFrame.new(0, rig.lift, 0) * first.now
	for _, entry in rig.bones do
		entry.bone.Transform = entry.fix * entry.turn
	end

	if character == Players.LocalPlayer.Character then
		local function spot(name)
			local entry = rig.names[name]
			local at = if entry then entry.now.Position else Vector3.zero
			return `{at.X // 0.1 / 10},{at.Y // 0.1 / 10},{at.Z // 0.1 / 10}`
		end
		Gait.info = `кости {#rig.bones} ход {rig.moving // 0.01 / 100} бег {rig.fast // 0.01 / 100} сцена {rig.actWeight // 0.01 / 100}@{rig.actTime // 0.01 / 100} воздух {rig.leap.air // 0.01 / 100} касание {rig.leap.land // 0.01 / 100} присед {rig.low // 0.01 / 100} ступня {lowest // 0.01 / 100} голова {spot("Head")} игла {spot("Needle.R")} плечо {spot("UpperArm.R")} подъём {rig.lift // 0.1 / 10} {rig.aimInfo or ""}`
	end
end

RunService.Stepped:Connect(function(_, delta)
	for model in rigs do
		if not model:IsDescendantOf(workspace) then
			rigs[model] = nil
		end
	end
	for _, model in CollectionService:GetTagged("Rig") do
		if model:IsDescendantOf(workspace) then
			local rig = rigs[model] or build(model)
			rigs[model] = rig
			if rig then
				advance(model, rig, delta)
			end
		end
	end
end)
