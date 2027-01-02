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
local Bind = require(game:GetService("ReplicatedStorage"):WaitForChild("SpiderBind")) :: any

local STAND = Spider.STAND
local WALK, RUN = 16, 34 -- на какой скорости шаг становится бегом
type Foot = { at: Vector3, from: Vector3, swinging: boolean, hurry: boolean, step: number, down: number, up: Vector3, claws: { Vector3 } }
type Body = {
	holds: { [string]: { hold: Motor6D, part: BasePart, offset: CFrame } }, count: number, bow: { [any]: number }, lag: Vector3, rush: Vector3, before: Vector3, feet: { Foot }, base: CFrame?, face: Vector3, phase: number, run: number, lean: number, calm: number,
	still: number, idle: number, air: number, grip: Instance?, from: CFrame, since: number, carry: number, target: Vector3?, steps: Sound?, began: number, cue: number, viewing: number, spun: number, miss: Vector3?, look: Vector3?, mutter: number, flown: number,
	skins: { [string]: { [string]: { bone: Bone, before: CFrame, after: CFrame } } },
}
local bodies: { [Instance]: Body } = {}
local GRIPS: { [string]: string } = { SpiderGrip = "Grip", SpiderHalfA = "HalfA", SpiderHalfB = "HalfB" } -- чем добыча привязана к пауку и какое место из Spider.solve ей нужно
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
-- Ход владельца. Паук держится не за одну плоскость, а за всё вокруг сразу: чем ближе поверхность, тем сильнее она поворачивает спину.
-- Поэтому у стены он заранее поднимает перёд и заходит на неё по дуге, а угол и край стены проходит не рывком.
local cling: Vector3? = nil -- общая нормаль опоры
local spine, facing, pace = Vector3.yAxis, -Vector3.zAxis, Vector3.zero
local following = false -- владелец включил поворот за камерой
local turnTo: Vector3? = nil -- к кому повернуться: руками и пастью назад не достать, остальное делает не поворачиваясь
local heading: Vector3?, lastStick, lastYaw = nil, Vector3.zero, 0 -- куда ведёт джойстик, вдоль опоры
local fly, free = Vector3.zero, 0 -- скорость в воздухе; до какого времени после прыжка не цепляется
local active, controls = false, nil :: any
local notes = { jumps = 0, low = 99, frames = 0, loose = 0, bad = 0, lag = 0, torn = 0, air = 0, who = "-", why = "-", heard = "", key = nil :: any } -- за время между отчётами
local FAR, SOFT = 11, 2.4 -- докуда чувствует поверхности и насколько плавно их складывает
local overlap = OverlapParams.new()
overlap.FilterType, overlap.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
pcall(function()
	overlap.CollisionGroup = "Beasts"
end)
type Touch = { point: Vector3, normal: Vector3, far: number }
local function plainBlock(item: Instance): boolean
	return item:IsA("Part") and item.Shape == Enum.PartType.Block
end
-- Все поверхности рядом: ближайшая точка каждой детали, у рельефа и моделей - лучами
local function surfaces(at: Vector3): { Touch }
	local found: { Touch } = {}
	local rough = workspace:GetAttribute("Map") ~= "rooms"
	overlap.FilterDescendantsInstances = solid.FilterDescendantsInstances
	for _, part in workspace:GetPartBoundsInRadius(at, FAR, overlap) do
		if plainBlock(part) then
			local half, spot = part.Size / 2, part.CFrame:PointToObjectSpace(at)
			local near = Vector3.new(math.clamp(spot.X, -half.X, half.X), math.clamp(spot.Y, -half.Y, half.Y), math.clamp(spot.Z, -half.Z, half.Z))
			local far = (spot - near).Magnitude
			if far > 0.01 then
				table.insert(found, { point = part.CFrame * near, normal = part.CFrame:VectorToWorldSpace((spot - near) / far), far = far })
			else -- оказался внутри: наружу через ближайшую грань
				local gap, way = half - Vector3.new(math.abs(spot.X), math.abs(spot.Y), math.abs(spot.Z)), Vector3.yAxis
				local least = math.min(gap.X, gap.Y, gap.Z)
				way = if least == gap.X then Vector3.xAxis * math.sign(spot.X) elseif least == gap.Z then Vector3.zAxis * math.sign(spot.Z) else Vector3.yAxis * math.sign(spot.Y)
				way = part.CFrame:VectorToWorldSpace(way)
				table.insert(found, { point = at + way * least, normal = way, far = -least })
			end
		else
			rough = true
		end
	end
	if rough then
		for _, way in AROUND do
			local hit = workspace:Raycast(at, way * FAR, solid)
			if hit and not plainBlock(hit.Instance) then
				local far = (at - hit.Position):Dot(hit.Normal)
				table.insert(found, { point = at - hit.Normal * far, normal = hit.Normal, far = far })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.far < b.far
	end)
	return found
end
-- Общая нормаль и расстояние. Продолжение той же плоскости (соседняя плитка пола) второй раз не считается
local function sense(at: Vector3): (Vector3?, number, { Touch })
	local kept: { Touch } = {}
	local sum, total = Vector3.zero, 0
	for _, touch in surfaces(at) do
		local share = 1
		for _, other in kept do
			share = math.min(share, math.clamp(((touch.point - other.point):Dot(other.normal) - 0.15) / 1.2, 0, 1))
		end
		if share > 0 and #kept < 8 then
			table.insert(kept, touch)
			local weight = share * math.exp(-touch.far / SOFT)
			sum += touch.normal * weight
			total += weight
		end
	end
	if total < 1e-6 or sum.Magnitude < total * 0.05 then
		return nil, FAR, kept
	end
	return sum.Unit, -SOFT * math.log(total), kept
end
-- Спина наклонилась - перёд наклоняется вместе с ней, не поворачиваясь вокруг неё
local function tilt(before: Vector3)
	local axis = before:Cross(spine)
	if axis.Magnitude > 1e-5 then
		facing = CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(before:Dot(spine), -1, 1))) * facing
	end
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
	local normal, far, touches = sense(at)
	local held = cling
	if now < free or not normal or far > (if held then STAND + 4 else STAND + 1.5) then
		if held then
			fly = pace
		end
		fly = Vector3.new(fly.X, math.max(fly.Y - 150 * delta, -120), fly.Z)
		local flat = flatten(view.LookVector, Vector3.yAxis, view.UpVector)
		local wish = (flat * -stick.Z + flat:Cross(Vector3.yAxis) * stick.X) * math.max(speed, 20)
		fly = Vector3.new(fly.X, 0, fly.Z):Lerp(wish, math.min(delta * 3, 1)) + Vector3.new(0, fly.Y, 0)
		cling, heading = nil, nil
		for _, touch in touches do -- в полёте не входит в стены
			if touch.far < STAND and fly:Dot(touch.normal) < 0 then
				fly -= touch.normal * fly:Dot(touch.normal)
			end
		end
		-- Летит вверх, а там потолок: переворачивается на лету
		local roof = fly.Y > 15 and workspace:Raycast(at, Vector3.new(0, 14, 0), solid)
		local before = spine
		spine = swivel(spine, if roof then roof.Normal else Vector3.yAxis, delta * 9)
		tilt(before)
		facing = flatten(facing, spine, view.UpVector)
		pace = fly
		return fly
	end
	local up = normal :: Vector3
	if held then -- повернулась опора - вместе с ней поворачивается и направление бега
		local axis = held:Cross(up)
		if axis.Magnitude > 1e-4 then
			local turn = CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(held:Dot(up), -1, 1)))
			heading = if heading then turn * (heading :: Vector3) else nil
			pace = turn * pace
		end
	end
	cling = up
	-- Джойстик вдоль опоры: на полу и потолке - куда смотрит камера, на стене «вперёд» значит вверх
	local running = stick.Magnitude > 0.1
	local _, yaw = view:ToOrientation()
	if running then
		local ahead, side
		if math.abs(up.Y) > 0.7 then
			ahead, side = flatten(view.LookVector, up, view.UpVector * up.Y), flatten(view.RightVector, up, view.LookVector)
		elseif math.abs(view.RightVector:Dot(up)) < 0.75 then
			ahead, side = flatten(Vector3.yAxis, up, view.UpVector), flatten(view.RightVector, up, view.LookVector)
		else -- камера смотрит вдоль стены
			ahead, side = flatten(view.LookVector, up, view.UpVector), flatten(Vector3.yAxis * -math.sign(view.RightVector:Dot(up)), up, view.UpVector)
		end
		local wish = flatten(ahead * -stick.Z + side * stick.X, up, facing)
		local way = heading
		if way then
			-- Со стены на потолок «вперёд» у камеры разворачивается: пока джойстик не отпустили, бежит куда бежал, а поворот пальца добавляется
			local twist = math.atan2(-stick.X, -stick.Z) - math.atan2(-lastStick.X, -lastStick.Z)
			twist += if math.abs(up.Y) > 0.7 then yaw - lastYaw else 0
			twist = (twist + math.pi) % (2 * math.pi) - math.pi
			way = CFrame.fromAxisAngle(up, twist * (if up.Y < -0.3 then -1 else 1)) * way
			if way:Dot(wish) > 0.2 then
				way = way:Lerp(wish, math.min(delta * 14, 1))
			end
			way = flatten(way, up, wish)
		else
			way = wish
		end
		-- Идёт вдоль стены, а не в неё: скользит рядом и не лезет
		for _, touch in touches do
			local into = -(way :: Vector3):Dot(touch.normal)
			if touch.far < 6.5 and into > 0 and into < 0.5 and touch.normal:Dot(up) < 0.75 then
				way = flatten((way :: Vector3) + touch.normal * into, up, wish)
			end
		end
		heading, lastStick = way, stick
	else
		heading = nil
	end
	lastYaw = yaw
	local before = spine
	spine = swivel(spine, up, delta * 11)
	tilt(before)
	if turnTo then
		local want = flatten(turnTo, spine, facing)
		local angle = math.atan2(facing:Cross(want):Dot(spine), facing:Dot(want))
		if math.abs(angle) > (if following then 0.02 else 0.35) then
			facing = CFrame.fromAxisAngle(spine, math.clamp(angle, -delta * 12, delta * 12)) * facing
		end
	end
	facing = flatten(facing, spine, view.UpVector)
	local goal = if heading then (heading :: Vector3) * math.min(stick.Magnitude, 1) * speed else Vector3.zero
	pace = pace:Lerp(goal, math.min(delta * 9, 1))
	pace -= up * pace:Dot(up)
	notes.low = math.min(notes.low, if touches[1] then touches[1].far else 99)
	return pace + up * math.clamp((STAND - far) * 12, -45, 45)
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
		active, notes.low, spine, facing, pace, fly, free = true, 99, Vector3.yAxis, flatten(root.CFrame.LookVector, Vector3.yAxis, Vector3.xAxis), Vector3.zero, Vector3.zero, 0
	end
	if not controls then
		local module = player:WaitForChild("PlayerScripts"):FindFirstChild("PlayerModule")
		controls = module and (require :: any)(module):GetControls()
	end
	local stick = if controls then controls:GetMoveVector() else Vector3.zero
	stick = player:GetAttribute("StickNow") :: any or stick -- приказ сервера вместо пальца, для проверок
	local model = character and character:FindFirstChild("Spider")
	local clip, goal = model and model:GetAttribute("Clip"), model and model:FindFirstChild("Prey") :: ObjectValue?
	local began = model and model:GetAttribute("Began") :: any or 0
	local spent, prey = workspace:GetServerTimeNow() - began, goal and goal.Value
	following = player:GetAttribute("SpiderFollow") == true -- переключатель КАМЕРА в live/spider.luau
	turnTo = if following then camera.CFrame.LookVector else nil
	if clip == "toss" and spent < 0.4 then -- бросает туда, куда смотрит камера
		turnTo = camera.CFrame.LookVector
	elseif (clip == "seize" or clip == "bite") and spent < 0.5 and prey and prey:IsA("BasePart") then
		turnTo = prey.Position - root.Position
	end
	motor.VectorVelocity = crawl(root, camera.CFrame, stick, motor:GetAttribute("Speed") :: any or WALK, math.min(delta, 0.05))
	turn.CFrame = CFrame.lookAlong(Vector3.zero, flatten(facing, spine, Vector3.xAxis), spine)
end)
local ghosts: { [BasePart]: Instance } = {} -- детали добычи, которым выключили столкновения
-- Невидимое тело и добыча ни за что не цепляются
RunService.PreSimulation:Connect(function()
	local character = player.Character
	if active and character then
		local held: { Instance } = { character }
		for _, grip in character:GetDescendants() do
			if grip:IsA("Motor6D") and GRIPS[grip.Name] and grip.Part1 and grip.Part1.Parent then
				table.insert(held, grip.Part1.Parent)
			end
		end
		for _, body in held do
			for _, part in body:GetChildren() do
				if part:IsA("BasePart") and part.CanCollide then
					part.CanCollide = false
					if body ~= character then
						ghosts[part] = body
					end
				end
			end
		end
		for part, body in ghosts do -- отпущенная добыча снова твёрдая, иначе провалится сквозь пол
			if not table.find(held, body) then
				ghosts[part] = nil
				part.CanCollide = part.Transparency < 1
			end
		end
	end
end)

-- Насколько кости отстали от палок: для отчёта
local function astray(body: Body, parts: { [string]: CFrame }): string
	local far, count = 0, 0
	for _, bones in body.skins do
		count += 1
		for name, item in bones do
			far = math.max(far, (item.bone.TransformedWorldCFrame.Position - parts[name].Position).Magnitude)
		end
	end
	return if count > 0 then `{math.round(far * 100) / 100} сеток {count}` else "нет"
end
local function study(model: Instance, root: BasePart): Body
	local holds: { [string]: { hold: Motor6D, part: BasePart, offset: CFrame } } = {}
	local count = 0
	for _, part in model:GetChildren() do
		local hold = part:FindFirstChild("Hold")
		if part:IsA("BasePart") and hold and hold:IsA("Motor6D") and hold.Part0 and hold.Part1 then
			holds[part.Name] = { hold = hold, part = part, offset = part:GetAttribute("Offset") :: any or CFrame.identity }
			count += 1
		end
	end
	return {
		holds = holds, count = count, bow = {}, lag = Vector3.zero, rush = Vector3.zero, before = root.AssemblyLinearVelocity, feet = {}, face = root.CFrame.LookVector, phase = 0, run = 0, lean = 0, calm = 0, still = 0, idle = 0, air = 0, grip = nil, from = CFrame.identity, since = 0, carry = 0, target = nil, steps = nil, began = 0, cue = 0, viewing = 0, spun = 0, miss = nil, look = nil, mutter = os.clock() + 5, flown = 0, skins = {},
	}
end
-- Место для конца ноги: любая поверхность, до которой она дотянется, - пол, стена, потолок, край. Лучи идут от самого тела, поэтому
-- место всегда по эту сторону стены. Из найденных - ближайшее к тому, где нога стояла бы на ровном
local REACH, HAND = 10.4, 8 -- докуда достают нога и рука
local function hipOf(base: CFrame, rest: Vector3): Vector3
	if math.abs(rest.X) < 4 then -- рука
		return base * Vector3.new(math.sign(rest.X) * 1.1, Spider.BODY - 1.7, -2.5)
	end
	return base * Vector3.new(math.sign(rest.X) * 2, Spider.BODY - 2, if rest.Z < 0 then -2 else 2.4)
end
local LEVELS = { 0, 2.5, 5.5, 9, -3 }
local function footing(base: CFrame, rest: Vector3, ahead: Vector3): (Vector3, Vector3, boolean)
	local up = base.UpVector
	local from, spot = base.Position + up * STAND, base * rest + ahead
	local hip, heart = hipOf(base, rest), base * Vector3.new(0, Spider.BODY - 0.6, 0)
	local reach = if math.abs(rest.X) < 4 then HAND else REACH
	local best, least, side = nil :: Vector3?, 99, up
	local function offer(hit: RaycastResult?)
		if hit then
			local point = hit.Position + hit.Normal * Spider.ANKLE
			local long = (point - hip).Magnitude
			local score = (point - spot).Magnitude + math.max(long - reach, 0) * 8 + math.max(4 - long, 0) * 1.5
			if score < least and workspace:Raycast(heart, point - heart, solid) then
				score += 9 -- за углом: нога прошла бы сквозь стену
			end
			if score < least then
				best, least, side = point, score, hit.Normal
			end
		end
	end
	for _, level in LEVELS do
		local way = spot + up * level - from
		offer(workspace:Raycast(from, way * 1.5, solid))
	end
	offer(workspace:Raycast(from, spot:Lerp(base.Position, 0.45) - from - up, solid))
	if least > 5 then -- край: заглядывает за него
		local under = spot - up * 2
		offer(workspace:Raycast(under, (base.Position - up * 2 - under) * 0.9, solid))
	end
	if least > 6 then -- рядом с обычным местом ничего: хватается за что угодно в пределах досягаемости
		for _, way in AROUND do
			offer(workspace:Raycast(from, way * 14, solid))
		end
	end
	return best or spot + up * 1.2, side, best ~= nil
end
-- Куда смотрят три пальца: каждый своим концом на поверхность, на какой бы грани та ни была
local function claw(foot: Foot, hip: Vector3, wide: number)
	local out = flatten(foot.at - hip, foot.up, Vector3.xAxis)
	for index = 1, 3 do
		local way = CFrame.fromAxisAngle(foot.up, math.rad((index - 2) * 120)) * out
		local goal = foot.at + way * wide - foot.up * Spider.ANKLE
		local hit = workspace:Raycast(foot.at, way * 1.3, solid) or workspace:Raycast(foot.at + way * wide, -foot.up * 2, solid) -- стена рядом или опора под пальцем
		if not hit then -- свисает с края: загибается к нему
			hit = workspace:Raycast(foot.at + way * wide - foot.up * 1.2, -way * 2, solid)
		end
		goal = if hit then hit.Position else goal
		foot.claws[index] = (goal - foot.at).Unit
	end
end
-- Точка to, если до неё от from нет стены, иначе - перед стеной
local function block(from: Vector3, to: Vector3, margin: number): Vector3
	local way = to - from
	local far = way.Magnitude
	if far < 0.01 then
		return to
	end
	local hit = workspace:Raycast(from, way * ((far + margin) / far), solid)
	return if hit then from + way / far * math.max(hit.Distance - margin, 0) else to
end
local function clear(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, solid) == nil
end

-- Свой взгляд от первого лица - остальным игрокам, не чаще десяти раз в секунду и только когда он изменился
local inputs = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("Input") :: RemoteEvent
local told: Vector3?, toldAt, toldOf = nil, 0, nil :: Instance?
local function gaze(model: Instance, look: Vector3?)
	if toldOf ~= model then -- превратился заново: сервер о взгляде ещё не знает
		told, toldOf = nil, model
	end
	local same = if look and told then look:Dot(told) > 0.9998 else look == told
	if same or look and os.clock() - toldAt < 0.1 then
		return
	end
	told, toldAt = look, os.clock()
	inputs:FireServer("gaze", "", look)
end
local function animate(model: Instance, root: BasePart, delta: number)
	local known = bodies[model]
	if known and known.count < #Spider.STICKS then -- палки приходят по сети не разом: пока не все, пересчитываем
		local fresh = study(model, root)
		for key, value in known :: any do
			if key ~= "holds" and key ~= "count" then
				(fresh :: any)[key] = value
			end
		end
		known = fresh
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
	local flying = workspace:Raycast(root.Position, -up * (STAND + 4.5), solid) == nil
	body.air = ease(body.air, if flying then 1 else 0, 10)
	body.run = ease(body.run, math.clamp((pace - WALK) / (RUN - WALK), 0, 1), 6)
	body.lean = ease(body.lean, math.clamp(turned / math.max(delta, 1 / 240), -4, 4), 6)

	-- Ноги: стоят на месте, пока не подойдёт их очередь
	local near = (workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude < 300
	if #body.feet == 0 or (body.feet[1].at - base.Position).Magnitude > 30 then -- появился или перенёсся
		for index, info in Spider.LIMBS do
			local spot, side = footing(base, info.rest, Vector3.zero)
			body.feet[index] = { at = spot, from = spot, swinging = false, hurry = false, step = 0, down = 0, up = side, claws = {} }
			claw(body.feet[index], base.Position, if index > 4 then 0.8 else 1.1)
		end
	end
	local length = 9.5 + 3.5 * body.run -- столько проходит за круг шагов
	local duty = 0.74 - 0.18 * body.run
	local wants: { Vector3 }, loose, late = {}, 0, 0
	for index, info in Spider.LIMBS do
		wants[index] = (footing(base, info.rest, Vector3.zero))
		late = math.max(late, (body.feet[index].at - wants[index]).Magnitude)
	end
	if flying then -- в прыжке ноги поджаты, догонять нечего
		late = 0
	end
	local beat = math.max(pace / length, if late > 0.9 then 0.9 else 0, math.min(math.abs(body.lean) * 0.55, 1.6))
	body.phase = (body.phase + math.min(beat, 3.4) * delta) % 1
	local heart = base * Vector3.new(0, Spider.BODY - 0.6, 0)
	local feet: { Vector3 }, claws: { { Vector3 } } = {}, {}
	for index, info in Spider.LIMBS do
		local foot = body.feet[index]
		local stride = flat * (if index > 4 then 0.55 else 1) -- у рук шаг короче
		if flying then -- в воздухе ноги поджаты и тянутся за телом
			foot.at = foot.at:Lerp(base * (info.rest * Vector3.new(0.8, 0, 0.8) + Vector3.new(0, 0.5, 0)), 1 - math.exp(-14 * delta))
			foot.at = block(heart, foot.at, 0.3)
			foot.swinging, foot.hurry, foot.step, foot.down = false, false, 0, -1 -- приземлится - сразу ищет опору
		else
			local gap = (foot.at - wants[index]).Magnitude
			local s, now = Spider.swing(index, body.phase, body.run), os.clock()
			if not foot.swinging then
				local lost = gap > 5.5 or foot.down < 0 or gap > 1 and now - foot.down > 0.1 and near
					and ((foot.at - hipOf(base, info.rest)).Magnitude > (if index > 4 then 9 else 12.2) or workspace:Raycast(heart, foot.at - heart, solid) ~= nil) -- сильно отстала или висела в прыжке: ставит вне очереди
				if lost or s > 0 and s < 0.4 and (pace > 1 or gap > 0.5) and now - foot.down > 0.12 then
					foot.swinging, foot.hurry, foot.from, foot.step = true, lost, foot.at, if lost then 0 else s
				end
			else
				-- Начатый шаг всегда доводит до опоры, даже если паук остановился
				foot.step = math.max(foot.step + delta / (if foot.hurry then 0.15 else 0.32), if foot.hurry then 0 elseif s > 0 then s elseif pace > 1 then 1 else 0)
				if foot.step >= 1 then
					foot.swinging, foot.hurry, foot.down = false, false, now
					local found
					foot.at, foot.up, found = footing(base, info.rest, stride * (duty / math.max(beat, 0.3) * 0.45))
					if not found then
						foot.at, foot.up, found = footing(base, info.rest, Vector3.zero)
					end
					foot.down = if found then now else -1 -- опоры не нашлось: сразу ищет снова
					claw(foot, base.Position, if index > 4 then 0.8 else 1.1)
				end
			end
			if foot.swinging then
				s = foot.step
				-- Опустится там, куда тело придёт к середине опоры
				local ahead = stride * ((1 - s) * (1 - duty) / math.max(beat, 0.3) + duty / math.max(beat, 0.3) * 0.45)
				local goal, side = wants[index] + ahead, up
				if near then
					goal, side = footing(base, info.rest, ahead)
				end
				for finger, way in foot.claws do -- в воздухе пальцы поджаты, перед касанием раскрываются
					foot.claws[finger] = way:Lerp(-side * 0.9 + flatten(foot.at - base.Position, side, up) * 0.3, math.min(delta * 18, 1)).Unit
				end
				foot.up = side
				local share = s * s * (3 - 2 * s)
				foot.at = foot.from:Lerp(goal, share) + up * math.sin(s * math.pi) * info.lift * (1 + 0.35 * body.run)
				foot.at = block(heart, foot.at, 0.3)
			end
		end
		feet[index] = foot.at
		claws[index] = foot.claws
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
	-- Держит добычу: в руках или на шипе. Её место каждый миг считается вместе с телом, поэтому она не болтается
	local grip, prey = nil :: Motor6D?, model:FindFirstChild("Prey")
	for name in GRIPS do
		local found = root:FindFirstChild(name)
		if found and found:IsA("Motor6D") then
			grip = found
		end
	end
	local mode = if grip then model:GetAttribute("Hold") :: any else nil
	if not mode then
		body.grip = nil
	elseif not body.grip then
		local first = root:FindFirstChild("SpiderGrip") :: Motor6D?
		body.grip, body.from, body.since = grip, if first then first.C0 else CFrame.identity, if first then 0 else 1
	end
	body.since += delta
	body.carry = ease(body.carry, if mode == "spike" then 1 else 0, 9)
	pose.w, pose.d = pose.w:Lerp(Spider.HOLD.w, body.carry), pose.d:Lerp(Spider.HOLD.d, body.carry)
	pose.open *= 1 - body.carry
	local clip, began = model:GetAttribute("Clip") :: any, model:GetAttribute("Began") :: any
	local playing = "-"
	-- Звуки: голос из пасти, свист от руки, щёлканье лап в такт скорости. Спрятался - молчит
	local maw, wrist = model:FindFirstChild("Maw") :: BasePart?, model:FindFirstChild("Wrist") :: BasePart?
	local loud = maw ~= nil and maw.Transparency < 0.5
	if not body.steps then
		local steps = Instance.new("Sound")
		steps.Name, steps.SoundId, steps.Looped, steps.Volume = "SpiderSteps", Spider.STEPS, true, 0
		steps.RollOffMode, steps.RollOffMinDistance, steps.RollOffMaxDistance, steps.Parent = Enum.RollOffMode.InverseTapered, 12, 150, root
		steps.TimePosition = math.random() * 10
		steps:Play()
		body.steps = steps
	end
	local steps = body.steps :: Sound
	local turning = math.clamp(math.abs(body.lean) / 2, 0, 0.5)
	steps.Volume = ease(steps.Volume, if flying or not loud then 0 else math.clamp(math.max(pace / 14, turning), 0, 1) * (0.5 + 0.35 * body.run), 12)
	steps.PlaybackSpeed = 0.85 + 0.65 * body.run
	if flying then
		if body.flown == 0 and body.air > 0.9 and loud and maw then
			Spider.hear(maw, "exhale", 0.7, 1.15)
		end
		body.flown = if body.air > 0.9 then body.flown + delta else 0
	else
		if body.flown > 0.25 and loud then -- приземлился на все лапы
			Spider.hear(root, "fall", 0.7, 1.2)
		end
		body.flown = 0
	end
	if clock > body.mutter then -- сам по себе бормочет и шипит
		body.mutter = clock + 7 + math.random() * 9
		if loud and maw and (type(began) ~= "number" or workspace:GetServerTimeNow() - began > 3) then
			Spider.hear(maw, if math.random() < 0.7 then "mutter" else "exhale", 0.6)
		end
	end
	if Spider.CLIPS[clip] and type(began) == "number" then
		local t, long = workspace:GetServerTimeNow() - began, Spider.length(clip)
		if t > -0.5 and t < long then
			t = math.max(t, 0)
			if began ~= body.began then
				body.began, body.cue = began, 0
			end
			local cues = Spider.CUES[clip]
			while cues and cues[body.cue + 1] and t >= cues[body.cue + 1][1] do
				body.cue += 1
				local cue = cues[body.cue]
				local from = if cue[2] == "swing" then wrist else maw
				if from and loud and t - cue[1] < 0.4 then
					Spider.hear(from, cue[2], cue[3], cue[4])
					notes.heard = (cue[2] .. " " .. notes.heard):sub(1, 60)
				end
			end
			playing = `{clip} {math.round(t * 100) / 100}`
			pose = Spider.blend(pose, Spider.clip(clip, t), math.min(t / 0.1, (long - t) / 0.3, 1))
		end
	end
	local aim = if prey and prey:IsA("ObjectValue") then prey.Value else nil
	if aim and aim:IsA("BasePart") and not mode then
		body.target = root.CFrame:PointToObjectSpace(aim.Position)
	elseif not aim then
		body.target = nil
	end
	-- Своими глазами (FirstBody: камера на шипе) шип смотрит туда же, куда и камера, поворачивается одна рука. С добычей и в движениях
	-- к пасти рука идёт своим путём
	local lens = workspace.CurrentCamera
	local mine = root.Parent == player.Character
	local seen = model:GetAttribute("View") :: any -- взгляд чужого паука: его присылает сервер (live/spider.luau)
	if mine then
		gaze(model, if Report.first ~= nil then lens.CFrame.LookVector else nil)
		if not player:GetAttribute("SpiderMirror") then -- для проверок: показать себя таким, каким видят другие
			seen = if Report.first ~= nil then lens.CFrame.LookVector else nil
		end
	end
	local own = typeof(seen) == "Vector3" and not mode and (playing == "-" or clip == "stab" or clip == "impale")
	body.viewing = ease(body.viewing, if own then 1 else 0, 9)
	if typeof(seen) == "Vector3" then
		local smooth = if mine and not player:GetAttribute("SpiderMirror") or not body.look then seen else (body.look :: Vector3):Lerp(seen, 1 - math.exp(-14 * delta))
		body.look = if smooth.Magnitude > 0.05 then smooth.Unit else seen
	end
	if body.viewing > 0.01 and body.look then
		local look = body.look :: Vector3
		local side = root.CFrame:VectorToObjectSpace(look)
		if Vector2.new(side.X, side.Z).Magnitude > 0.2 then
			local goal = math.atan2(-side.X, -side.Z)
			body.spun += ((goal - body.spun + math.pi) % (2 * math.pi) - math.pi) * (1 - math.exp(-16 * delta))
			body.spun = (body.spun + math.pi) % (2 * math.pi) - math.pi
		end
		pose.viewing, pose.view, pose.spun = body.viewing, look, body.spun
		body.miss = if own and not body.target then root.CFrame * Vector3.new(0, Spider.BODY - STAND + 2, 0) + look * 14 else nil -- бьёт в пустоту - туда, куда смотрит
	else
		body.miss = nil
	end
	pose.target, pose.mode = if body.target then root.CFrame * body.target else body.miss, mode
	if mode and body.since < 0.2 then
		local share = body.since / 0.2
		pose.from, pose.held = root.CFrame * body.from, share * share * (3 - 2 * share)
	end
	-- Тело, руки и шип отстают от рывков и пружинят обратно
	local speed = root.AssemblyLinearVelocity
	local small = math.min(delta, 1 / 30)
	local jerk = (speed - body.before) / math.max(delta, 1 / 240)
	body.before = speed
	jerk = if jerk.Magnitude > 260 then jerk.Unit * 260 else jerk
	body.rush += (-body.lag * 130 - body.rush * 11 - jerk * 0.9) * small
	body.lag += body.rush * small
	body.lag = if body.lag.Magnitude > 2.2 then body.lag.Unit * 2.2 else body.lag
	pose.lag, pose.bow, pose.claws = body.lag, body.bow, claws
	if near then
		pose.block, pose.clear = block, clear
	end
	local parts = Spider.solve(base, feet, pose, clock)
	local back = root.CFrame:Inverse()
	local torn = 0 -- насколько палки прошлого кадра не там, где должны быть: для отчёта
	for name, piece in body.holds do
		torn = math.max(torn, (piece.part.Position - (root.CFrame * piece.hold.C0).Position).Magnitude)
		piece.hold.C0 = back * parts[name] * piece.offset
	end
	for _, title in { "Skin", "Horn" } do -- кожа и отдельно когти, зубы и пластины: кости обеих сеток идут за палками
		local skin = model:FindFirstChild(title)
		if skin and skin:IsA("BasePart") and not body.skins[title] then
			local _, bones, found = Spider.skin(skin, Bind)
			if found > 0 and found == skin:GetAttribute("Bones") then -- кости приходят по сети не разом
				body.skins[title] = bones
			end
		end
	end
	local flesh = table.clone(parts)
	if next(body.skins) then
		Spider.flesh(flesh, Bind)
	end
	for _, bones in body.skins do
		for name, item in bones do
			item.bone.Transform = item.before * (back * flesh[name]) * item.after
		end
	end
	local gap = 0 -- насколько кисти не на добыче
	for name, place in GRIPS do
		local motor = root:FindFirstChild(name)
		if motor and motor:IsA("Motor6D") and mode then
			motor.C0 = back * parts[place]
			if mode == "arms" then
				gap = math.max(gap, (parts.Toe5.Position - parts.HalfA.Position).Magnitude, (parts.Toe6.Position - parts.HalfB.Position).Magnitude)
			end
		end
	end
	if root.Parent == player.Character then
		-- Сквозь стены: отрезки от тела до каждого сустава и конца
		local through, on = {}, {}
		for index = 1, 6 do
			local hip, knee, toe = base * Vector3.new(0, Spider.BODY, 0), parts["Knee" .. index].Position, parts["Toe" .. index].Position
			if not clear(hip, knee) or not clear(knee, knee:Lerp(toe, 0.95)) then
				table.insert(through, tostring(index))
			end
			local foot = body.feet[index]
			local hit = workspace:Raycast(toe, -foot.up * 1.1, solid)
			if not flying and not mode and not hit and not Spider.CLIPS[playing:match("%a+") or ""] and (not foot.swinging or body.still > 0.6) then
				loose += 1
				notes.why = `{index} до опоры {math.round((toe - foot.at).Magnitude * 10) / 10}, место в {math.round((foot.at - wants[index]).Magnitude * 10) / 10}, шаг {math.round(foot.step * 10) / 10} {foot.swinging}, стоит {math.round(body.still * 10) / 10}`
			end
			table.insert(on, if hit then ("%d%d%d"):format(math.round(hit.Normal.X), math.round(hit.Normal.Y), math.round(hit.Normal.Z)) else "-")
		end
		if not clear(parts.Shoulder.Position, parts.Elbow.Position) or not clear(parts.Elbow.Position, parts.Wrist.Position) or not clear(parts.Wrist.Position, parts.Prong1 * Vector3.new(0, Spider.PRONG, 0)) then
			table.insert(through, "шип")
		end
		notes.frames += 1
		notes.loose += loose
		notes.bad += if #through > 0 then 1 else 0
		notes.air += if flying then 1 else 0
		notes.lag, notes.torn = math.max(notes.lag, late), math.max(notes.torn, torn)
		if #through > 0 then
			notes.who = table.concat(through, ",")
		end
		if player:GetAttribute("SpiderCount") ~= notes.key then -- проверка начала новый счёт
			notes.key, notes.loose, notes.frames, notes.bad, notes.lag, notes.torn, notes.air, notes.low, notes.who = player:GetAttribute("SpiderCount") :: any, 0, 0, 0, 0, 0, 0, 99, "-"
		end
		Report.spider = `кожа {astray(body, parts)}, скорость {math.round(pace)}, ноги на {table.concat(on, " ")}, движение {playing}, шип к взгляду {if body.viewing > 0.5 then math.round((lens.CFrame.LookVector:Dot((parts.Prong1.Position - parts.Wrist.Position).Unit)) * 100) / 100 else "-"}, спина {("%.1f %.1f %.1f"):format(up.X, up.Y, up.Z)}, держит {mode} ({math.round(gap * 10) / 10}), лицом {("%.1f %.1f %.1f"):format(face.X, face.Y, face.Z)}; кадров {notes.frames}, сквозь стену {notes.bad} ({notes.who}), в воздухе {notes.air}, не касается стоя {notes.loose} ({notes.why}), отставание до {math.round(notes.lag * 10) / 10}, оторвано до {math.round(notes.torn * 100) / 100}, ближе всего {math.round(notes.low * 10) / 10}, лапы {math.round(steps.Volume * 100) / 100}/{math.round(steps.PlaybackLoudness)}, звуки {notes.heard}, палок {body.count} из {#Spider.STICKS}`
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
			if body.steps then
				body.steps:Destroy()
			end
			bodies[model] = nil
		end
	end
end)
