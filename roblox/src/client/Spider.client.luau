--!strict
-- Монстр «Паук»: анимация на каждом устройстве. Ноги стоят в мире и переступают, когда тело ушло вперёд; поверх хода играются движения
-- из src/shared/Spider: их начинает сервер (live/spider.luau, атрибуты Clip и Began), а ощупывание стоя - само.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Spider = require(ReplicatedStorage:WaitForChild("Spider")) :: any
local Report = require(script.Parent:WaitForChild("Gait")) :: any
local player = Players.LocalPlayer

local PLAIN = Vector3.new(1, 0, 1)
local WALK, RUN = 16, 34 -- на какой скорости шаг становится бегом
type Foot = { at: Vector3, from: Vector3, swinging: boolean }
type Body = {
	holds: { [string]: Motor6D }, feet: { Foot }, base: CFrame?, face: Vector3, phase: number, run: number, lean: number, calm: number,
	still: number, idle: number, look: number, sound: Sound, air: number,
}
local bodies: { [Instance]: Body } = {}
local solid = RaycastParams.new()
solid.FilterType, solid.IgnoreWater, solid.RespectCanCollide = Enum.RaycastFilterType.Exclude, true, true
pcall(function()
	solid.CollisionGroup = "Beasts"
end)
local scanned = 0
local function scan()
	if os.clock() - scanned < 0.3 then
		return
	end
	scanned = os.clock()
	local people: { Instance } = {}
	for _, item in workspace:GetChildren() do
		if item:IsA("Model") and item:FindFirstChildOfClass("Humanoid") then
			table.insert(people, item)
		end
	end
	solid.FilterDescendantsInstances = people
end

local function study(model: Instance, root: BasePart): Body
	local holds: { [string]: Motor6D } = {}
	for _, part in model:GetChildren() do
		local hold = part:FindFirstChild("Hold")
		if hold and hold:IsA("Motor6D") then
			holds[part.Name] = hold
		end
	end
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Volume, sound.RollOffMaxDistance, sound.Parent = "rbxassetid://365001429", 0.12, 120, root
	return {
		holds = holds, feet = {}, face = root.CFrame.LookVector, phase = 0, run = 0, lean = 0, calm = 0, still = 0, idle = 0, look = 0, sound = sound, air = 0,
	}
end
-- Место для конца ноги: не за стеной и на полу
local function footing(base: CFrame, spot: Vector3): Vector3
	local from = base.Position + Vector3.new(0, 4, 0)
	local goal = Vector3.new(spot.X, from.Y, spot.Z)
	local wall = workspace:Raycast(from, goal - from, solid)
	if wall then
		goal = wall.Position + (from - goal).Unit * 0.4
	end
	local floor = workspace:Raycast(goal, Vector3.new(0, -9, 0), solid)
	return Vector3.new(goal.X, if floor then floor.Position.Y else base.Y, goal.Z)
end

local function animate(model: Instance, root: BasePart, humanoid: Humanoid, delta: number)
	local known = bodies[model]
	if known and not known.sound.Parent then
		known = nil :: any
	end
	local body: Body = known or study(model, root)
	bodies[model] = body
	local function ease(now: number, goal: number, rate: number): number
		return now + (goal - now) * (1 - math.exp(-rate * delta))
	end
	local velocity = root.AssemblyLinearVelocity
	local flat = velocity * PLAIN
	local pace = flat.Magnitude
	local face = root.CFrame.LookVector * PLAIN
	face = if face.Magnitude > 0.05 then face.Unit else body.face
	-- Тело поворачивается тяжелее, чем персонаж
	local spin = math.atan2(body.face:Cross(face).Y, body.face:Dot(face))
	local turned = spin * (1 - math.exp(-9 * delta))
	body.face = CFrame.Angles(0, turned, 0) * body.face
	body.face = (body.face * PLAIN).Unit
	local base = CFrame.lookAlong(root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0), body.face)
	local flying = humanoid.FloorMaterial == Enum.Material.Air
	body.air = ease(body.air, if flying then 1 else 0, 10)
	body.run = ease(body.run, math.clamp((pace - WALK) / (RUN - WALK), 0, 1), 6)
	body.lean = ease(body.lean, math.clamp(turned / math.max(delta, 1 / 240), -4, 4), 6)

	-- Ноги: стоят на месте, пока не подойдёт их очередь
	local near = (workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude < 300
	if #body.feet == 0 or (body.feet[1].at - base.Position).Magnitude > 30 then -- появился или перенёсся
		for index, info in Spider.LIMBS do
			local spot = footing(base, base * info.rest)
			body.feet[index] = { at = spot, from = spot, swinging = false }
		end
	end
	local length = 9.5 + 3.5 * body.run -- столько проходит за круг шагов
	local duty = 0.74 - 0.18 * body.run
	local rests: { Vector3 }, late = {}, 0
	for index, info in Spider.LIMBS do
		local rest = info.rest
		if index > 4 then
			rest += Vector3.new(0, 0, 1.6 * math.clamp(pace / 8, 0, 1)) -- на ходу руки ближе: им тянуться недалеко
		end
		rests[index] = base * rest
		late = math.max(late, ((body.feet[index].at - rests[index]) * PLAIN).Magnitude)
	end
	local beat = math.max(pace / length, if late > 0.9 then 0.9 else 0, math.min(math.abs(body.lean) * 0.55, 1.6))
	body.phase = (body.phase + math.min(beat, 3.4) * delta) % 1
	local feet: { Vector3 } = {}
	for index, info in Spider.LIMBS do
		local foot = body.feet[index]
		local gap = ((foot.at - rests[index]) * PLAIN).Magnitude
		if flying then -- в воздухе ноги поджаты и тянутся за телом
			foot.at = foot.at:Lerp(base * (info.rest * Vector3.new(0.8, 0, 0.8) + Vector3.new(0, 0.5, 0)), 1 - math.exp(-14 * delta))
			foot.swinging = false
		else
			local s = Spider.swing(index, body.phase, body.run)
			if s > 0 and not foot.swinging and (pace > 1 or gap > 0.5) and s < 0.5 then
				foot.swinging, foot.from = true, foot.at
			elseif s == 0 and foot.swinging then
				foot.swinging = false
				foot.at = footing(base, rests[index] + flat * (duty / math.max(beat, 0.3) * 0.45))
				if near and pace > 3 then
					body.sound.Volume, body.sound.PlaybackSpeed = 0.07 + 0.1 * body.run, 2.3 + math.random() * 0.6
					body.sound:Play()
				end
			elseif s == 0 and gap > 9 then -- отстала: уперлась в стену или тело толкнули
				foot.at = footing(base, rests[index])
			end
			if foot.swinging then
				-- Опустится там, куда тело придёт к середине опоры
				local ahead = flat * ((1 - s) * (1 - duty) / math.max(beat, 0.3) + duty / math.max(beat, 0.3) * 0.45)
				local goal = if near then footing(base, rests[index] + ahead) else rests[index] + ahead
				local share = s * s * (3 - 2 * s)
				foot.at = foot.from:Lerp(goal, share) + Vector3.new(0, math.sin(s * math.pi) * info.lift * (1 + 0.35 * body.run), 0)
			end
		end
		feet[index] = foot.at
	end

	-- Поза: ход, стоя - ощупывание, сверху - движение от сервера
	local clock = os.clock()
	body.still = if pace < 1 and not flying and math.abs(body.lean) < 0.4 then body.still + delta else 0
	body.calm = ease(body.calm, if body.still > 1.2 then 1 else 0, 4)
	body.idle = if body.calm < 0.02 then 0 else (body.idle + delta) % Spider.length("idle")
	local pose = Spider.clip("idle", body.idle)
	if body.calm < 0.999 then
		pose = Spider.blend(Spider.clip("idle", 0), pose, body.calm)
	end
	local stride = math.clamp(pace / 10, 0, 1)
	local wave = math.sin(body.phase * math.pi * 4)
	pose.y += wave * (0.14 + 0.24 * body.run) * stride - 0.45 * body.run
	pose.z -= 0.5 * body.run
	pose.pitch += -3 * body.run + math.cos(body.phase * math.pi * 4) * (1.2 + 1.8 * body.run) * stride
	pose.roll += math.sin(body.phase * math.pi * 2) * (2 + 1.5 * body.run) * stride + body.lean * 2
	pose.head += (math.cos(body.phase * math.pi * 4 + 0.8) * (2 + 5 * body.run) + 8 * body.run) * stride
	pose.neck += 4 * body.run + 8 * body.air
	pose.flare = math.max(pose.flare, 0.35 * body.run)
	if root.Parent == player.Character then -- у себя голова смотрит за камерой
		local look = base:VectorToObjectSpace(workspace.CurrentCamera.CFrame.LookVector)
		body.look = ease(body.look, if look.Z < 0.5 then math.clamp(math.deg(math.atan2(-look.X, -look.Z)), -60, 60) else 0, 7)
		pose.look = pose.look * 0.5 + body.look
	end
	local clip, began = model:GetAttribute("Clip") :: any, model:GetAttribute("Began") :: any
	local playing = "-"
	if Spider.CLIPS[clip] and type(began) == "number" then
		local t, long = workspace:GetServerTimeNow() - began, Spider.length(clip)
		if t > -0.5 and t < long then
			t = math.max(t, 0)
			playing = `{clip} {math.round(t * 100) / 100}`
			pose = Spider.blend(pose, Spider.clip(clip, t), math.min(t / 0.1, (long - t) / 0.3, 1))
		end
	end
	local parts = Spider.solve(base, feet, pose, clock)
	local back = root.CFrame:Inverse()
	for name, hold in body.holds do
		hold.C0 = back * parts[name]
	end
	if root.Parent == player.Character then
		Report.spider = `скорость {math.round(pace)}, бег {math.round(body.run * 100)}%, фаза {math.round(body.phase * 100)}, покой {math.round(body.calm * 100)}%, отставание {math.round(late * 10) / 10}, движение {playing}, верх {math.round((parts.Head.Position.Y - base.Y) * 10) / 10}`
	end
end
RunService.PreSimulation:Connect(function(delta)
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local model, root = character and character:FindFirstChild("Spider"), character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if model and humanoid and root and root:IsA("BasePart") then
			scan()
			animate(model, root, humanoid, delta)
		end
	end
	for model, body in bodies do
		if not model:IsDescendantOf(workspace) then
			bodies[model] = nil
			body.sound:Destroy()
		end
	end
end)
