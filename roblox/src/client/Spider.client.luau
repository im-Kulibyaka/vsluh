--!strict
-- Монстр «Паук». На устройстве владельца - ход по земле, стенам и потолку и прыжок; на каждом устройстве - анимация. Ноги стоят в
-- мире и переступают, когда тело ушло вперёд; поверх хода играются движения из src/shared/Spider: их начинает сервер
-- (live/spider.luau, атрибуты Clip и Began), а ощупывание стоя - само.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Spider = require(ReplicatedStorage:WaitForChild("Spider")) :: any
local Report = require(script.Parent:WaitForChild("Gait")) :: any
local player = Players.LocalPlayer

local STAND = Spider.STAND
local WALK, RUN = 16, 34 -- на какой скорости шаг становится бегом
type Foot = { at: Vector3, from: Vector3, swinging: boolean, hurry: number? }
type Body = {
	holds: { [string]: Motor6D }, held: number, feet: { Foot }, base: CFrame?, face: Vector3, phase: number, run: number, lean: number, calm: number,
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

-- Ход владельца. cling - нормаль опоры, за которую держатся лапы; spine - куда сейчас смотрит спина, догоняет cling плавно
local cling: Vector3? = nil
local spine, facing, pace = Vector3.yAxis, -Vector3.zAxis, Vector3.zero
local pressed, hover = Vector3.zero, Vector3.zero
local edge: RaycastResult?, edgeTill = nil, 0 -- грань, на которую заворачивает через край
local fly, free = Vector3.zero, 0 -- скорость в воздухе; до какого времени после прыжка не цепляется
local turnedAt = 0 -- когда перешёл на другую опору: в углу не мечется между стеной и потолком
local active, controls = false, nil :: any
local notes = { jumps = 0, turns = 0 }
local AROUND: { Vector3 } = {}
for x = -1, 1 do
	for y = -1, 1 do
		for z = -1, 1 do
			if x ~= 0 or y ~= 0 or z ~= 0 then
				table.insert(AROUND, Vector3.new(x, y, z).Unit)
			end
		end
	end
end
local function flatten(way: Vector3, normal: Vector3, spare: Vector3): Vector3
	local flat = way - normal * way:Dot(normal)
	if flat.Magnitude < 0.05 then
		flat = spare - normal * spare:Dot(normal)
	end
	return if flat.Magnitude > 0.001 then flat.Unit elseif math.abs(normal.X) < 0.9 then normal:Cross(Vector3.xAxis).Unit else normal:Cross(Vector3.zAxis).Unit
end
-- Повернуть from к to не больше чем на most
local function swivel(from: Vector3, to: Vector3, most: number): Vector3
	local angle = math.acos(math.clamp(from:Dot(to), -1, 1))
	if angle <= most then
		return to
	end
	local axis = from:Cross(to)
	axis = if axis.Magnitude > 0.05 then axis.Unit else flatten(facing, from, Vector3.xAxis):Cross(from).Unit -- с пола на потолок - через бок
	return (CFrame.fromAxisAngle(axis, most) * from).Unit
end
local function crawl(root: BasePart, view: CFrame, stick: Vector3, speed: number, delta: number): Vector3
	local at, now = root.Position, os.clock()
	local held = cling
	if not held and now > free then -- падает или прыгнул: хватается за ближайшее
		local near = STAND + 2
		for _, way in AROUND do
			local hit = workspace:Raycast(at, way * near, solid)
			if hit then
				near, held = hit.Distance, hit.Normal
			end
		end
	end
	if not held then
		fly = Vector3.new(fly.X, math.max(fly.Y - 150 * delta, -120), fly.Z)
		local flat = flatten(view.LookVector, Vector3.yAxis, view.UpVector)
		local wish = (flat * -stick.Z + flat:Cross(Vector3.yAxis) * stick.X) * math.max(speed, 20)
		fly = Vector3.new(fly.X, 0, fly.Z):Lerp(wish, math.min(delta * 3, 1)) + Vector3.new(0, fly.Y, 0)
		cling, hover = nil, Vector3.zero
		-- Летит вверх, а там потолок: переворачивается на лету
		local roof = fly.Y > 15 and workspace:Raycast(at, Vector3.new(0, 14, 0), solid)
		spine = swivel(spine, if roof then roof.Normal else Vector3.yAxis, delta * 9)
		facing = flatten(if wish.Magnitude > 1 then wish else facing, spine, view.UpVector)
		pace = fly
		return fly
	end
	-- Джойстик вдоль опоры: на полу и потолке - куда смотрит камера, на стене «вперёд» значит вверх
	local ahead, side
	if math.abs(held.Y) > 0.7 then
		ahead = flatten(view.LookVector, held, view.UpVector * held.Y)
		side = flatten(view.RightVector, held, view.LookVector)
	elseif math.abs(view.RightVector:Dot(held)) < 0.75 then
		side = flatten(view.RightVector, held, view.LookVector)
		ahead = flatten(Vector3.yAxis, held, view.UpVector)
	else -- камера смотрит вдоль стены
		ahead = flatten(view.LookVector, held, view.UpVector)
		side = flatten(Vector3.yAxis * -math.sign(view.RightVector:Dot(held)), held, view.UpVector)
	end
	local way = ahead * -stick.Z + side * stick.X
	local running = way.Magnitude > 0.1
	-- Пока джойстик держат в одну сторону, переход со стены на потолок не разворачивает бег обратно
	if running and pressed.Magnitude > 0.1 and stick.Unit:Dot(pressed.Unit) > 0.7 and way.Unit:Dot(facing) < -0.2 then
		way = flatten(facing, held, way) * way.Magnitude
	end
	pressed = stick
	local normal = held
	local wall = if running then workspace:Raycast(at, way.Unit * (STAND + 0.8 + speed * 0.04), solid) else nil
	local floor = workspace:Raycast(at + held * 0.3, -held * (STAND + 2.2), solid)
	local facingWall = wall ~= nil and wall.Normal:Dot(way.Unit) < -0.6
	if wall and facingWall and now - turnedAt > 0.4 then -- упёрся лбом, а не скользит вдоль: переходит на неё
		normal, floor = wall.Normal, wall
	elseif floor then
		normal = floor.Normal
	else -- край: заглядывает за него и перелезает
		local back = if running then way.Unit else facing
		for _, reach in { STAND + 0.8, STAND + 2 } do
			floor = floor or workspace:Raycast(at - held * reach + back * 0.8, -back * 6, solid)
		end
		if floor then
			normal = floor.Normal
			local round = flatten(-held, normal, back)
			pace, facing, held = round * pace.Magnitude, round, normal
			if running then
				way = round * way.Magnitude
			end
			edge, edgeTill = floor, now + 0.25
		elseif edge and now < edgeTill then
			floor, normal = edge, edge.Normal
			way = if running then facing * way.Magnitude else way
		else
			cling, fly = nil, pace
			return pace
		end
	end
	if normal:Dot(held) < 0.7 then
		notes.turns += 1
		turnedAt = now
	elseif wall and facingWall then
		way -= wall.Normal * way:Dot(wall.Normal) -- ещё рано: упирается
		running = way.Magnitude > 0.1
	end
	local touch = floor :: RaycastResult
	cling = normal
	spine = swivel(spine, normal, delta * 7)
	hover = normal * math.clamp((STAND - (at - touch.Position):Dot(normal)) * 12, -45, 45)
	if running then
		facing = facing:Lerp(way.Unit, math.min(delta * 9, 1))
	elseif normal.Y > 0.8 then
		facing = facing:Lerp(flatten(view.LookVector, normal, facing), math.min(delta * 7, 1)) -- на земле стоя смотрит за камерой
	end
	facing = flatten(facing, spine, if running then way else view.UpVector)
	local goal = if running then flatten(way, normal, way) * math.min(way.Magnitude, 1) * speed else Vector3.zero
	pace = pace:Lerp(goal, math.min(delta * 10, 1))
	pace -= normal * pace:Dot(normal)
	-- Телом в стену не влезает, а скользит вдоль неё
	local move = pace
	for _ = 1, 2 do
		if move.Magnitude > 0.5 then
			local hit = workspace:Spherecast(at + normal * 4 - move.Unit * 0.4, 2, move.Unit * (move.Magnitude * 0.05 + 1), solid)
			if hit and move:Dot(hit.Normal) < 0 and math.abs(hit.Normal:Dot(normal)) < 0.5 and hit.Normal:Dot(way) > -0.6 * way.Magnitude then
				move -= hit.Normal * move:Dot(hit.Normal)
			end
		end
	end
	return move + hover
end
-- Прыжок: с пола вверх (в лабиринте - сразу на потолок), со стены и потолка - прочь от них
local function leap()
	local normal = cling
	if active and normal then
		local high = workspace:GetAttribute("Map") == "rooms"
		fly = pace + (if normal.Y > 0.7 then Vector3.new(0, if high then 64 else 95, 0) elseif normal.Y < -0.7 then Vector3.new(0, -20, 0) else normal * 45 + Vector3.new(0, 35, 0))
		cling, free = nil, os.clock() + (if normal.Y > 0.7 then 0.2 else 0.3)
		notes.jumps += 1
	end
end
UserInputService.JumpRequest:Connect(leap)
player:GetAttributeChangedSignal("LeapNow"):Connect(leap) -- приказ сервера вместо пальца, для проверок
RunService:BindToRenderStep("Spider", Enum.RenderPriority.Camera.Value + 2, function(delta: number)
	local character, camera = player.Character, workspace.CurrentCamera
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local motor = root and root:FindFirstChild("SpiderRunner") :: LinearVelocity?
	local turn = root and root:FindFirstChild("SpiderTurn") :: AlignOrientation?
	if not root or not motor or not turn or not camera then
		active, cling = false, nil
		return
	end
	scan()
	if not active then
		active, spine, facing, pace, fly, free = true, Vector3.yAxis, flatten(root.CFrame.LookVector, Vector3.yAxis, Vector3.xAxis), Vector3.zero, Vector3.zero, 0
	end
	if not controls then
		local module = player:WaitForChild("PlayerScripts"):FindFirstChild("PlayerModule")
		controls = module and (require :: any)(module):GetControls()
	end
	local stick = if controls then controls:GetMoveVector() else Vector3.zero
	stick = player:GetAttribute("StickNow") :: any or stick -- приказ сервера вместо пальца, для проверок
	motor.VectorVelocity = crawl(root, camera.CFrame, stick, motor:GetAttribute("Speed") :: any or WALK, math.min(delta, 0.05))
	turn.CFrame = CFrame.lookAlong(Vector3.zero, flatten(facing, spine, Vector3.xAxis), spine)
end)
-- Невидимое тело и добыча ни за что не цепляются
RunService.PreSimulation:Connect(function()
	local character = player.Character
	if active and character then
		local grip = character:FindFirstChild("SpiderGrip", true)
		local prey = grip and grip:IsA("Motor6D") and grip.Part1
		for _, body in { character :: Instance, prey and prey.Parent or character } do
			for _, part in body:GetChildren() do
				if part:IsA("BasePart") and part.CanCollide then
					part.CanCollide = false
				end
			end
		end
	end
end)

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
		holds = holds, held = 0, feet = {}, face = root.CFrame.LookVector, phase = 0, run = 0, lean = 0, calm = 0, still = 0, idle = 0, look = 0, sound = sound, air = 0,
	}
end
-- Место для конца ноги: не за стеной и на полу
local function footing(base: CFrame, spot: Vector3): Vector3
	local up = base.UpVector
	local from = base.Position + up * 4
	local goal = spot + up * (from - spot):Dot(up)
	local wall = workspace:Raycast(from, goal - from, solid)
	if wall then
		goal = wall.Position + (from - goal).Unit * 0.4
	end
	local floor = workspace:Raycast(goal, -up * 9, solid)
	return if floor then floor.Position else goal - up * 4
end

local function animate(model: Instance, root: BasePart, delta: number)
	local known = bodies[model]
	if known and not known.sound.Parent then
		known = nil :: any
	end
	local body: Body = known or study(model, root)
	bodies[model] = body
	local function ease(now: number, goal: number, rate: number): number
		return now + (goal - now) * (1 - math.exp(-rate * delta))
	end
	local base = root.CFrame * CFrame.new(0, -STAND, 0)
	local up = base.UpVector
	local flat = root.AssemblyLinearVelocity
	flat -= up * flat:Dot(up)
	local pace = flat.Magnitude
	local face = base.LookVector
	local spin = math.atan2(body.face:Cross(face):Dot(up), body.face:Dot(face))
	local turned = if math.abs(spin) < 1 then spin else 0
	body.face = face
	local flying = workspace:Raycast(root.Position, -up * (STAND + 2.5), solid) == nil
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
		rests[index] = base * rest
		if index <= 4 then
			local gap = body.feet[index].at - rests[index]
			late = math.max(late, (gap - up * gap:Dot(up)).Magnitude)
		end
	end
	local beat = math.max(pace / length, if late > 0.9 then 0.9 else 0, math.min(math.abs(body.lean) * 0.55, 1.6))
	body.phase = (body.phase + math.min(beat, 3.4) * delta) % 1
	local feet: { Vector3 } = {}
	for index, info in Spider.LIMBS do
		local foot = body.feet[index]
		local off = foot.at - rests[index]
		local gap = (off - up * off:Dot(up)).Magnitude
		if index > 4 then -- руки наготове, на ходу покачиваются
			local sway = math.sin((body.phase + (index - 5) * 0.5) * math.pi * 2)
			foot.at = base * (info.rest + Vector3.new(0, sway * 0.5 + 0.7 * body.run, sway * 0.9 - 0.8 * body.run) * math.clamp(pace / 10, 0, 1))
		elseif flying then -- в воздухе ноги поджаты и тянутся за телом
			foot.at = foot.at:Lerp(base * (info.rest * Vector3.new(0.8, 0, 0.8) + Vector3.new(0, 0.5, 0)), 1 - math.exp(-14 * delta))
			foot.swinging, foot.hurry = false, nil
		else
			local s = Spider.swing(index, body.phase, body.run)
			if gap > 7.5 and not foot.swinging then -- сильно отстала (переход на стену): догоняет вне очереди
				foot.hurry, foot.swinging, foot.from = os.clock(), true, foot.at
			end
			if foot.hurry then
				s = (os.clock() - foot.hurry) / 0.16
				if s >= 1 then
					s, foot.hurry = 0, nil
				end
			end
			if s > 0 and not foot.swinging and (pace > 1 or gap > 0.5) and s < 0.5 then
				foot.swinging, foot.from = true, foot.at
			elseif s == 0 and foot.swinging then
				foot.swinging = false
				foot.at = footing(base, rests[index] + flat * (duty / math.max(beat, 0.3) * 0.45))
				if near and pace > 3 then
					body.sound.Volume, body.sound.PlaybackSpeed = 0.07 + 0.1 * body.run, 2.3 + math.random() * 0.6
					body.sound:Play()
				end
			end
			if foot.swinging then
				-- Опустится там, куда тело придёт к середине опоры
				local ahead = flat * ((1 - s) * (1 - duty) / math.max(beat, 0.3) + duty / math.max(beat, 0.3) * 0.45)
				local goal = if near then footing(base, rests[index] + ahead) else rests[index] + ahead
				local share = s * s * (3 - 2 * s)
				foot.at = foot.from:Lerp(goal, share) + up * math.sin(s * math.pi) * info.lift * (1 + 0.35 * body.run)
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
		body.look = ease(body.look, if look.Z < 0.5 and pace > 1 or look.Z < -0.2 then math.clamp(math.deg(math.atan2(-look.X, -look.Z)), -60, 60) else 0, 7)
		pose.look = pose.look * 0.5 + body.look
	end
	-- Держит добычу: рука с щипцами перед собой
	local grip, prey = root:FindFirstChild("SpiderGrip"), model:FindFirstChild("Prey")
	body.held = ease(body.held, if grip then 1 else 0, 9)
	pose.w, pose.d = pose.w:Lerp(Spider.HOLD.w, body.held), pose.d:Lerp(Spider.HOLD.d, body.held)
	pose.open += (Spider.HOLD.open - pose.open) * body.held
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
	local aim = if prey and prey:IsA("ObjectValue") then prey.Value else nil
	if aim and aim:IsA("BasePart") and not grip then
		pose.target = aim.Position
	end
	local parts = Spider.solve(base, feet, pose, clock)
	local back = root.CFrame:Inverse()
	for name, hold in body.holds do
		hold.C0 = back * parts[name]
	end
	if grip and grip:IsA("Motor6D") then
		grip.C0 = back * parts.Grip
	end
	if root.Parent == player.Character then
		Report.spider = `скорость {math.round(pace)}, бег {math.round(body.run * 100)}%, отставание {math.round(late * 10) / 10}, движение {playing}, спина {("%.1f %.1f %.1f"):format(up.X, up.Y, up.Z)}, держится {cling ~= nil}, переходов {notes.turns}, прыжков {notes.jumps}, держит {grip ~= nil}, верх {math.round(base:PointToObjectSpace(parts.Point1.Position).Y * 10) / 10}`
	end
end
RunService.PreSimulation:Connect(function(delta)
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local model, root = character and character:FindFirstChild("Spider"), character and character:FindFirstChild("HumanoidRootPart")
		if model and root and root:IsA("BasePart") then
			scan()
			animate(model, root, delta)
		end
	end
	for model, body in bodies do
		if not model:IsDescendantOf(workspace) then
			bodies[model] = nil
			body.sound:Destroy()
		end
	end
end)
