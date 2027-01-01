--!strict
-- Монстр «Гончая» на устройстве владельца: бег на четырёх лапах со скоростью до 10000, длинные прыжки, таран.
-- Обычный шаг Roblox на такой скорости проваливается сквозь землю, поэтому высоту берём из рельефа, а очень быстро - по формуле
-- карты (Land). Кого и что сбил по пути, говорим серверу. Тело, кнопки и урон: live/beast.luau, поза: src/shared/Beast.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Beast = require(ReplicatedStorage:WaitForChild("Beast")) :: any
local Land = require(ReplicatedStorage:WaitForChild("Land")) :: any
local Report = require(script.Parent:WaitForChild("Gait")) :: any
local player = Players.LocalPlayer

local STAND = Beast.STAND
local FAST = 700 -- быстрее этого землю считаем по формуле
local RAM, SMASH = 45, 90 -- с какой скорости сбивает людей и пробивает барьеры
local JUMP, GRAVITY, BOUND = 135, 95, 230 -- толчок, тяжесть в прыжке и наименьшая скорость вперёд
local SURFACE = 2 -- трава видна выше расчётной высоты

local flat, rise = Vector3.zero, 0 -- скорость вдоль земли и вверх
local grounded, leapt = true, 0
local facing, slope, level = -Vector3.zAxis, Vector3.yAxis, nil :: number?
local controls: any = nil
local hit: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any -- кого уже сбил и когда
local living: { { model: Model, root: BasePart } } = {}
local looked, active = 0, false
local notes = { ram = 0, broke = 0, far = 0 }

local solid = RaycastParams.new()
solid.RespectCanCollide, solid.IgnoreWater = true, true
pcall(function()
	solid.CollisionGroup = "Beasts" -- сквозь деревья, как и остальные монстры
end)
local walls = RaycastParams.new()
walls.RespectCanCollide, walls.IgnoreWater = true, true
pcall(function()
	walls.CollisionGroup = "Beasts"
end)

local function tell(...)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local remote = remotes and remotes:FindFirstChild("Beast")
	if remote then
		(remote :: RemoteEvent):FireServer(...)
	end
end
local function scan()
	if os.clock() - looked < 0.15 then
		return
	end
	looked = os.clock()
	local bodies: { Instance } = {}
	table.clear(living)
	for _, model in workspace:GetChildren() do
		local humanoid = model:IsA("Model") and model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			table.insert(bodies, model)
			local root = model:FindFirstChild("HumanoidRootPart")
			if model ~= player.Character and humanoid.Health > 0 and root and root:IsA("BasePart") then
				table.insert(living, { model = model :: Model, root = root })
			end
		end
	end
	solid.FilterDescendantsInstances = bodies
	local more = table.clone(bodies)
	table.insert(more, workspace.Terrain)
	walls.FilterDescendantsInstances = more
end
local function open(at: Vector3): boolean -- формула земли верна: поля или лес в стороне от пещеры
	return Land.fields() or at.X * at.X + at.Z * at.Z > (Land.CAVE + 30) ^ 2
end
-- Высота земли под точкой и её наклон
local function ground(at: Vector3, from: number, fast: boolean): (number?, Vector3)
	if not fast then
		local found = workspace:Raycast(Vector3.new(at.X, from, at.Z), Vector3.new(0, -500, 0), solid)
		if found then
			return found.Position.Y, found.Normal
		end
	end
	if fast or open(at) then
		local high = Land.height(at.X, at.Z)
		local normal = Vector3.new(high - Land.height(at.X + 8, at.Z), 8, high - Land.height(at.X, at.Z + 8)).Unit
		return high + SURFACE, normal
	end
	return nil, Vector3.yAxis
end

local function smash(model: Instance, speed: number)
	hit[model] = os.clock()
	notes.broke += 1
	tell("break", model, speed)
	for _, part in model:GetDescendants() do -- у себя исчезает сразу, осколки пришлёт сервер
		if part:IsA("BasePart") then
			part.CanCollide, part.CanQuery, part.LocalTransparencyModifier = false, false, 1
		end
	end
end
-- Стены по пути: барьер на скорости пробивает, вдоль остального скользит
local function sweep(at: Vector3, move: Vector3, delta: number, fast: boolean): Vector3
	for _ = 1, 6 do
		local speed = move.Magnitude
		if speed < 0.5 then
			break
		end
		local way = move.Unit
		local found = workspace:Spherecast(at - way * 1.5, 1.8, way * math.min(speed * math.max(delta, 1 / 60) * 1.5 + 5.5, 1000), if fast then walls else solid)
		if not found then
			break
		end
		local barrier = found.Instance:GetAttribute("Barrier") and found.Instance:FindFirstAncestorOfClass("Model")
		if barrier and speed >= SMASH then
			smash(barrier, speed)
		elseif found.Normal.Y > 0.45 then
			break -- склон, а не стена
		else
			local normal = Vector3.new(found.Normal.X, 0, found.Normal.Z)
			normal = if normal.Magnitude > 0.05 then normal.Unit else -way
			local into = move:Dot(normal)
			if into >= 0 then
				break
			end
			move -= normal * into
		end
	end
	return move
end
local function ram(at: Vector3, move: Vector3, delta: number)
	local speed = move.Magnitude
	if speed < RAM then
		return
	end
	local way, long = move.Unit, speed * delta + 6.5
	for _, other in living do
		local gap = other.root.Position - at
		local along = gap:Dot(way)
		if along > -3 and along < long and (gap - way * along - Vector3.new(0, gap.Y, 0)).Magnitude < 4.2 and math.abs(gap.Y) < 9 and os.clock() - (hit[other.model] or 0) > 2 then
			hit[other.model] = os.clock()
			notes.ram += 1
			tell("ram", other.model, speed, way)
		end
	end
end
local function leap()
	local character = player.Character
	if not active or not grounded or not character or os.clock() - leapt < 0.3 then
		return
	end
	grounded, leapt, rise = false, os.clock(), JUMP
	local way = if flat.Magnitude > 3 then flat.Unit else facing
	flat = way * math.max(flat.Magnitude * 1.25, BOUND)
	notes.far = 0
	tell("jump")
end

RunService:BindToRenderStep("Beast", Enum.RenderPriority.Camera.Value + 2, function(delta: number)
	local character, camera = player.Character, workspace.CurrentCamera
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local motor = root and root:FindFirstChild("BeastRun") :: LinearVelocity?
	local turn = root and root:FindFirstChild("BeastTurn") :: AlignOrientation?
	if not character or not root or not motor or not turn or not camera then
		active = false
		return
	end
	if not active then
		active, flat, rise, grounded, level = true, Vector3.zero, 0, false, nil
		facing = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	end
	if not controls then
		local module = player:WaitForChild("PlayerScripts"):FindFirstChild("PlayerModule")
		controls = module and (require :: any)(module):GetControls()
	end
	scan()
	local top = motor:GetAttribute("Speed") :: any or 130
	local stick = player:GetAttribute("StickNow") :: any or if controls then controls:GetMoveVector() else Vector3.zero
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else facing
	local goal = (look * -stick.Z + look:Cross(Vector3.yAxis) * stick.X) * top
	if grounded then
		flat = flat:Lerp(goal, 1 - math.exp(-delta * (if goal.Magnitude > flat.Magnitude then 3 else 5)))
	elseif goal.Magnitude > 1 and flat.Magnitude > 1 then -- в прыжке только подруливает
		flat = flat:Lerp(goal.Unit * flat.Magnitude, math.min(delta * 1.5, 1))
	end
	local at = root.Position
	local fast = flat.Magnitude > FAST and open(at)
	if flat.Magnitude > FAST and not fast then
		flat = flat.Unit * FAST -- у пещеры тесно
	end
	ram(at, flat, delta)
	flat = sweep(at, flat, delta, fast)

	-- Край: поля продолжаются с другой стороны, лес кончается стеной
	if Land.fields() then
		for _, axis in { Vector3.xAxis, Vector3.zAxis } do
			local far = at:Dot(axis)
			if math.abs(far) > 99000 then
				at -= axis * (far * 2 - math.sign(far) * 400)
				at = Vector3.new(at.X, Land.height(at.X, at.Z) + SURFACE + STAND, at.Z)
				root.CFrame = root.CFrame.Rotation + at
				camera.CFrame = camera.CFrame.Rotation + at - camera.CFrame.LookVector * 25
				level = nil
			end
		end
	else
		for _, axis in { Vector3.xAxis, Vector3.zAxis } do
			local far, speed = at:Dot(axis), flat:Dot(axis)
			if far * speed > 0 and math.abs(far + speed * delta * 2) > Land.HALF - 60 then
				flat -= axis * speed
			end
		end
	end

	local step = math.max(delta, 1 / 120)
	local ahead = at + flat * step
	local floor, normal = ground(ahead, at.Y + 4 + flat.Magnitude * step * 0.6, fast)
	if fast and floor then -- на большой скорости волны земли сглаживаются, но внутрь холма не уходит
		local peak = floor
		for index = 1, 3 do
			local spot = at + flat * (0.12 * index)
			peak = math.max(peak, Land.height(spot.X, spot.Z) + SURFACE)
		end
		level = if level then level + (peak - level) * math.min(delta * 5, 1) else peak
		floor = math.max(floor, level :: number)
		normal = Vector3.yAxis
	else
		level = nil
	end
	local goalY = if floor then floor + STAND else nil
	if grounded then
		if not goalY or not fast and at.Y - goalY > 9 then
			grounded, rise = false, 0
		else
			local limit = math.max(220, flat.Magnitude)
			rise = math.clamp((goalY - at.Y) / step * 0.6, -limit, limit)
			if at.Y < goalY - 6 then -- отстал от крутого подъёма
				root.CFrame += Vector3.new(0, goalY - 3 - at.Y, 0)
			end
		end
	else
		rise = math.max(rise - GRAVITY * delta, -400)
		if rise > 0 and not fast and workspace:Raycast(at, Vector3.new(0, rise * step + 4, 0), solid) then
			rise = 0
		end
		notes.far += flat.Magnitude * delta
		if goalY and at.Y + rise * step <= goalY and os.clock() - leapt > 0.15 then
			if rise < -60 then
				tell("land")
			end
			grounded, rise = true, math.clamp((goalY - at.Y) / step * 0.6, -400, 400)
		end
	end
	motor.VectorVelocity = flat + Vector3.new(0, rise, 0)

	local want = if flat.Magnitude > 6 then flat.Unit else look
	local turned = facing:Lerp(want, 1 - math.exp(-delta * 9)) * Vector3.new(1, 0, 1)
	facing = if turned.Magnitude > 0.05 then turned.Unit else want
	slope = slope:Lerp(if grounded then normal else Vector3.yAxis, math.min(delta * 8, 1))
	local tilt = CFrame.lookAlong(Vector3.zero, facing)
	if grounded then
		local along = facing - slope.Unit * facing:Dot(slope.Unit)
		tilt = CFrame.lookAlong(Vector3.zero, if along.Magnitude > 0.05 then along.Unit else facing, slope.Unit)
	else
		tilt *= CFrame.Angles(math.clamp(rise / 260, -0.5, 0.45), 0, 0)
	end
	turn.CFrame = tilt
	Report.beast = `скорость {math.round(root.AssemblyLinearVelocity.Magnitude)} из {top}, на земле {grounded}, над землёй {math.round((at.Y - (floor or 0)) * 10) / 10}, по формуле {fast}, сбито {notes.ram}, пробито {notes.broke}, прыжок {math.round(notes.far)}`
end)
-- Части спрятанного тела не должны цепляться за землю и стены
RunService.PreSimulation:Connect(function()
	local character = player.Character
	if active and character then
		for _, part in character:GetChildren() do
			if part:IsA("BasePart") and part.CanCollide then
				part.CanCollide = false
			end
		end
	end
end)

-- Анимация всех гончих, которых видно
type Piece = { hold: Motor6D, role: string, leg: number, order: number, at: CFrame }
type Body = { pieces: { Piece }, count: number, phase: number, air: number, sound: Sound, beat: number }
local bodies: { [Instance]: Body } = setmetatable({}, { __mode = "k" }) :: any
local function study(model: Instance): Body
	local pieces: { Piece } = {}
	for _, part in model:GetChildren() do
		local hold, at = part:FindFirstChild("Hold"), part:GetAttribute("At") :: any
		if hold and hold:IsA("Motor6D") and at then
			table.insert(pieces, { hold = hold, role = part:GetAttribute("Role") :: any or "", leg = part:GetAttribute("Leg") :: any or 0, order = part:GetAttribute("Order") :: any or 0, at = at })
		end
	end
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Volume, sound.PlaybackSpeed, sound.RollOffMaxDistance = "rbxassetid://365001429", 0.28, 1.7, 220
	return { pieces = pieces, count = #model:GetChildren(), phase = 0, air = 0, sound = sound, beat = 0 }
end
local CHEST, WAIST, NECK, JAW = Vector3.new(0, 0, -0.6), Vector3.new(0, 0, 1), Vector3.new(0, 0.7, -3.3), Vector3.new(0, 0.55, -5.3)
local function animate(model: Instance, root: BasePart, delta: number)
	local known: Body? = bodies[model]
	local body = if known and known.count == #model:GetChildren() and #known.pieces > 0 then known else study(model)
	bodies[model] = body
	body.sound.Parent = root
	local clock, velocity = os.clock(), root.AssemblyLinearVelocity
	local pace = (velocity * Vector3.new(1, 0, 1)).Magnitude
	local flying = model:GetAttribute("Flying") == true
	if (root.Parent :: Instance) == player.Character then
		flying = not grounded
	end
	body.air += ((if flying then 1 else 0) - body.air) * math.min(delta * 9, 1)
	local run = math.clamp((pace - 22) / 30, 0, 1)
	local half = math.clamp(pace / 14, 0, 1) * (1.5 + 2.1 * run)
	local before = body.phase
	body.phase = (body.phase + math.clamp(pace * 0.2 / math.max(half, 0.6), 0, 4.2) * delta) % 1
	local stride = Vector3.new(0, 0, -half)
	if pace > 4 then -- боком и назад лапы идут туда же, куда тело
		local way = root.CFrame:VectorToObjectSpace(velocity) * Vector3.new(1, 0, 1)
		stride = if way.Magnitude > 0.1 then way.Unit * half else stride
	end
	if pace > 10 and body.air < 0.3 and before % 0.5 > body.phase % 0.5 then
		body.sound.Volume = 0.15 + 0.25 * run
		body.sound:Play()
	end
	local wave, calm = math.sin(body.phase * 2 * math.pi), 1 - math.min(pace / 14, 1)
	local lift = CFrame.new(0, math.sin(clock * 1.7) * 0.07 * calm + wave * 0.35 * run * (1 - body.air), 0) * CFrame.Angles(wave * 0.06 * run * (1 - body.air), 0, 0)
	local flex = (wave * 0.16 * run) * (1 - body.air) - 0.1 * body.air
	local front, back = lift * Beast.around(CHEST, CFrame.Angles(flex, 0, 0)), lift * Beast.around(WAIST, CFrame.Angles(-flex, 0, 0))
	local neck = front * Beast.around(NECK, CFrame.Angles(-flex * 1.2 + math.sin(clock * 1.3) * 0.05 * calm, math.sin(clock * 0.8) * 0.16 * calm, 0))
	local bite = model:GetAttribute("Bite") :: any
	local gape = if type(bite) == "number" and workspace:GetServerTimeNow() - bite < 0.7 then 0.75 else 0.12 + 0.2 * run + math.sin(clock * 3) * 0.04
	local jaw = neck * Beast.around(JAW, CFrame.Angles(-gape, 0, 0))
	local legs: { { CFrame } } = {}
	for leg = 1, 4 do
		local foot = Beast.stand(leg) + Beast.step(leg, body.phase, stride, run) * (1 - calm * 0.999)
		foot = foot:Lerp(Beast.leap(leg, math.clamp(velocity.Y / 90, -1, 1)), body.air)
		legs[leg] = { Beast.leg(leg, foot, if leg <= 2 then front else back) }
	end
	local tails: { CFrame } = {}
	local tail = back
	for index = 1, 8 do
		local joint = Vector3.new(0, 0.35, 3.9 + (index - 1) * 0.85)
		tail *= Beast.around(joint, CFrame.Angles(-0.09 + wave * 0.05 * run, math.sin(clock * (2 + 4 * run) - index * 0.6) * 0.09, 0))
		tails[index] = tail
	end
	for _, piece in body.pieces do
		local role, at = piece.role, piece.at
		if piece.leg > 0 then
			local set = legs[piece.leg]
			if role == "Thigh" then
				at = set[1] * at
			elseif role == "Shin" then
				at = set[2] * at
			elseif role == "Foot" then
				at = set[3] * at
			else
				at = set[4] * at
			end
		elseif role == "Front" then
			at = front * at
		elseif role == "Back" then
			at = back * at
		elseif role == "Head" then
			at = neck * at
		elseif role == "Jaw" then
			at = jaw * at
		elseif role == "Tail" then
			at = tails[piece.order] * at
		else
			at = lift * at
		end
		piece.hold.C0 = at
	end
end
RunService.PreSimulation:Connect(function(delta)
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local model, root = character and character:FindFirstChild("Hound"), character and character:FindFirstChild("HumanoidRootPart")
		if model and root and root:IsA("BasePart") then
			animate(model, root, delta)
		end
	end
end)

UserInputService.JumpRequest:Connect(leap)
player:GetAttributeChangedSignal("LeapNow"):Connect(leap) -- приказ сервера вместо пальца, для проверок
