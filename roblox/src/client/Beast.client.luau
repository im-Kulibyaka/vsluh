--!strict
-- Монстр «Гончая» на устройстве владельца: бег на четырёх лапах со скоростью до 10000, длинные прыжки, таран.
-- Обычный шаг Roblox на такой скорости проваливается сквозь землю, поэтому высоту берём из рельефа, а очень быстро - по формуле
-- карты (Land). Здесь же наводка на игроков и эффекты скорости. Кого и что сбил по пути, говорим серверу. Тело, кнопки и урон: live/beast.luau, поза: src/shared/Beast.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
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
local prey: { model: Model, root: BasePart, till: number }? = nil -- на кого наведён
local thrill = 0 -- насколько видны эффекты скорости на своём экране: со временем тают
local notes = { ram = 0, broke = 0, far = 0, lines = 0 }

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
	return not Land.rooms() and (Land.fields() or at.X * at.X + at.Z * at.Z > (Land.CAVE + 30) ^ 2)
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
-- Наводка: сначала тот, на кого смотрит камера, игроки раньше мишеней; расстояние любое
local mark = Instance.new("Highlight")
mark.Name, mark.FillColor, mark.OutlineColor = "BeastPrey", Color3.fromRGB(255, 40, 20), Color3.fromRGB(255, 90, 60)
mark.FillTransparency, mark.DepthMode, mark.Enabled = 0.6, Enum.HighlightDepthMode.AlwaysOnTop, false
mark.Parent = player:WaitForChild("PlayerGui")
local function drop()
	prey, mark.Enabled, mark.Adornee = nil, false, nil
end
local function aim()
	local camera = workspace.CurrentCamera
	if prey or not active or not camera then
		drop()
		return
	end
	looked = 0
	scan()
	local best, score = nil, math.huge
	for _, other in living do
		local gap = other.root.Position - camera.CFrame.Position
		local angle = camera.CFrame.LookVector:Angle(gap)
		local points = angle * 2000 + gap.Magnitude * 0.3 + (if Players:GetPlayerFromCharacter(other.model) then 0 else 20000)
		if points < score then
			best, score = other, points
		end
	end
	if best then
		prey = { model = best.model, root = best.root, till = os.clock() + 20 }
		hit[best.model] = nil
		mark.Adornee, mark.Enabled = best.model, true
	end
end
local function listen(remote: Instance)
	if remote.Name == "Beast" and remote:IsA("RemoteEvent") then
		remote.OnClientEvent:Connect(function(what)
			if what == "hunt" then
				aim()
			end
		end)
	end
end
task.spawn(function() -- событие создаёт live/beast.luau, после его обновления оно новое
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remotes.ChildAdded:Connect(listen)
	for _, remote in remotes:GetChildren() do
		listen(remote)
	end
end)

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
		drop()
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
	if prey then
		local humanoid = prey.model:FindFirstChildOfClass("Humanoid")
		if (hit[prey.model] or 0) > 0 or os.clock() > prey.till or not prey.root:IsDescendantOf(workspace) or not humanoid or humanoid.Health <= 0 then
			drop()
		else
			local gap = prey.root.Position - at
			local plain = gap * Vector3.new(1, 0, 1)
			if plain.Magnitude > 1 then -- вдали на полной скорости, рядом успевает довернуть, но всегда насмерть
				local pace = math.min(math.max(top, 220), plain.Magnitude * 3 + 220)
				flat = flat:Lerp(plain.Unit * pace, 1 - math.exp(-delta * (if plain.Magnitude < 300 then 20 else 7)))
				local way = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
				if way.Magnitude > 0.05 then -- камера сама поворачивается к цели
					local off = math.atan2(way.Unit:Cross(plain.Unit).Y, way.Unit:Dot(plain.Unit))
					camera.CFrame = Beast.around(camera.Focus.Position, CFrame.Angles(0, off * math.min(delta * 5, 1), 0)) * camera.CFrame
				end
			end
			if gap.Y > 9 and plain.Magnitude < 260 then
				task.defer(leap)
			end
		end
	end
	local fast = flat.Magnitude > FAST and open(at)
	if flat.Magnitude > FAST and not fast then
		flat = flat.Unit * FAST -- у пещеры и в комнатах тесно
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
	Report.beast = `скорость {math.round(root.AssemblyLinearVelocity.Magnitude)} из {top}, на земле {grounded}, над землёй {math.round((at.Y - (floor or 0)) * 10) / 10}, по формуле {fast}, сбито {notes.ram}, пробито {notes.broke}, прыжок {math.round(notes.far)}, наводка {prey and prey.model.Name or "нет"}, обзор {math.round(camera.FieldOfView)}, полос {notes.lines}, эффекты {math.round(thrill * 100)}%, урон по скорости {Beast.harm(flat.Magnitude, 15)}`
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

-- Анимация всех гончих, которых видно. Сама поза - Beast.pose, здесь плавность, земля под лапами и следы скорости
type Piece = { hold: Motor6D, role: string, leg: number, order: number }
type Body = {
	pieces: { Piece }, phase: number, air: number, sound: Sound, beat: number, state: any, face: Vector3, drop: number, landed: number, gear: number,
	trails: { Trail }, claws: { Trail }, blade: Trail?, dust: ParticleEmitter, fire: ParticleEmitter, spot: Attachment,
	peak: number, fresh: number, vivid: number, -- разгон, к которому глаз уже привык; когда он был; насколько видны эффекты
}
local PLAIN = Vector3.new(1, 0, 1)
local bodies: { [Instance]: Body } = setmetatable({}, { __mode = "k" }) :: any
local function ribbon(part: Instance, a: Vector3, b: Vector3, color: Color3, life: number): Trail
	local one, two, trail = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
	one.Position, two.Position, one.Parent, two.Parent = a, b, part, part
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.Enabled = one, two, life, false
	trail.Color, trail.LightEmission, trail.LightInfluence = ColorSequence.new(color), 0.8, 0
	trail.Transparency, trail.WidthScale = NumberSequence.new(0.35, 1), NumberSequence.new(1, 0.3)
	trail.Parent = part
	return trail
end
local function smoke(spot: Attachment, color: Color3, glow: number): ParticleEmitter
	local cloud = Instance.new("ParticleEmitter")
	cloud.Texture, cloud.Color, cloud.LightEmission, cloud.LightInfluence = "rbxasset://textures/particles/smoke_main.dds", ColorSequence.new(color), glow, 1 - glow
	cloud.Rotation, cloud.RotSpeed, cloud.SpreadAngle = NumberRange.new(0, 360), NumberRange.new(-60, 60), Vector2.new(50, 50)
	cloud.Rate, cloud.Enabled, cloud.Parent = 0, false, spot
	return cloud
end
local function study(model: Instance, root: BasePart): Body
	local pieces: { Piece } = {}
	local trails: { Trail }, claws: { Trail }, blade: Trail? = {}, {}, nil
	for _, part in model:GetChildren() do
		local hold = part:FindFirstChild("Hold")
		if hold and hold:IsA("Motor6D") then
			local role, leg, order = part:GetAttribute("Role") :: any or "", part:GetAttribute("Leg") :: any or 0, part:GetAttribute("Order") :: any or 0
			table.insert(pieces, { hold = hold, role = role, leg = leg, order = order })
			if role == "Foot" and leg <= 2 then
				local down = -Beast.LEGS[leg].ankle.Magnitude / 2
				claws[leg] = ribbon(part, Vector3.new(-0.7, down, 0), Vector3.new(0.7, down, 0), Color3.fromRGB(255, 70, 50), 0.22)
			elseif role == "Tail" and order == 10 then
				blade = ribbon(part, Vector3.new(0, 0.4, 11.2), Vector3.new(0, 0.5, 15.2), Color3.fromRGB(255, 60, 40), 0.28)
			end
		end
		local trail = part:FindFirstChild("EyeTrail")
		if trail and trail:IsA("Trail") then
			table.insert(trails, trail)
		end
	end
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Volume, sound.PlaybackSpeed, sound.RollOffMaxDistance = "rbxassetid://365001429", 0.28, 1.7, 220
	sound.Parent = root
	local spot = Instance.new("Attachment")
	spot.Name, spot.Position, spot.Parent = "BeastDust", Vector3.new(0, -4.6, 2), root
	local dust, fire = smoke(spot, Color3.fromRGB(112, 104, 84), 0), smoke(spot, Color3.fromRGB(255, 64, 26), 1)
	dust.Size, dust.Transparency = NumberSequence.new(2.5, 11), NumberSequence.new(0.55, 1)
	dust.Lifetime, dust.Speed, dust.Acceleration = NumberRange.new(0.7, 1.4), NumberRange.new(4, 12), Vector3.new(0, 4, 0)
	fire.Size, fire.Transparency = NumberSequence.new(3, 0.5), NumberSequence.new(0.4, 1)
	fire.Lifetime, fire.Speed = NumberRange.new(0.25, 0.6), NumberRange.new(6, 18)
	local zero = Vector3.zero
	return {
		pieces = pieces, phase = 0, air = 0, sound = sound, beat = 0, face = root.CFrame.LookVector, drop = 0, landed = 0, gear = 0,
		trails = trails, claws = claws, blade = blade, dust = dust, fire = fire, spot = spot, peak = 30, fresh = -100, vivid = 0,
		state = { clock = 0, phase = 0, run = 0, bound = 0, half = { zero, zero, zero, zero }, ground = { 0, 0, 0, 0 }, calm = 1, air = 0, rise = 0, dip = 0, bank = 0, turn = 0, yaw = 0, pitch = 0, gape = 0.1, side = 1 },
	}
end
-- Ударная волна: разбежался до смертельной скорости, потом до 1000
local function burst(root: BasePart, way: Vector3, strong: boolean)
	local ring = Instance.new("Part")
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = true, false, false, false, false
	ring.Material, ring.Color, ring.Transparency = Enum.Material.Neon, if strong then Color3.fromRGB(255, 84, 50) else Color3.fromRGB(226, 232, 240), 0.5
	ring.Size, ring.CFrame = Vector3.one, CFrame.lookAlong(root.Position, way)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.MeshId, mesh.Scale, mesh.Parent = Enum.MeshType.FileMesh, "rbxassetid://3270017", Vector3.new(8, 8, 4), ring
	ring.Parent = workspace
	local info, wide = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), if strong then 90 else 46
	TweenService:Create(mesh, info, { Scale = Vector3.new(wide, wide, 6) }):Play()
	TweenService:Create(ring, info, { Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.7)
end
local LASTS = 2.5 -- столько секунд после разгона эффекты видны полностью, потом тают
local function since(model: Instance, name: string, long: number): number? -- доля удара, который начал сервер
	local began = model:GetAttribute(name) :: any
	local part = if type(began) == "number" then (workspace:GetServerTimeNow() - began) / long else 1
	return if part < 1 then math.max(part, 0) else nil
end
local function animate(model: Instance, root: BasePart, delta: number)
	local known: Body? = bodies[model]
	if known and (#known.pieces == 0 or not known.spot.Parent) then
		known.spot:Destroy()
		known.sound:Destroy()
		known = nil
	end
	local body: Body = known or study(model, root)
	bodies[model] = body
	local state, clock, velocity, mine = body.state, os.clock(), root.AssemblyLinearVelocity, root.Parent == player.Character
	local function ease(name: string, goal: number, rate: number)
		state[name] += (goal - state[name]) * (1 - math.exp(-rate * delta))
	end
	local pace = (velocity * PLAIN).Magnitude
	local flying = if mine then not grounded else model:GetAttribute("Flying") == true
	local face = root.CFrame.LookVector * PLAIN
	face = if face.Magnitude > 0.05 then face.Unit else body.face
	local spin = math.atan2(body.face:Cross(face).Y, body.face:Dot(face)) / math.max(delta, 1 / 240) -- влево больше нуля
	body.face = face
	ease("turn", math.clamp(spin, -6, 6), 8)
	ease("bank", math.clamp(state.turn * math.min(pace / 70, 1) * 0.13, -0.42, 0.42), 7)
	ease("air", if flying then 1 else 0, if flying then 10 else 14)
	ease("rise", math.clamp(velocity.Y / 90, -1, 1) * (if flying then 1 else 0), 9)
	ease("run", math.clamp((pace - 22) / 30, 0, 1), 6)
	ease("bound", math.clamp((pace - 70) / 90, 0, 1), 5)
	-- Приседает, когда приземлился, и пружинит обратно
	if flying then
		body.landed = math.max(-velocity.Y, 0)
	elseif body.landed > 0 then
		body.drop -= math.clamp(body.landed * 0.09, 2, 14)
		body.landed = 0
	end
	local small = math.min(delta, 1 / 30)
	body.drop += (-state.dip * 150 - body.drop * 15) * small
	state.dip = math.clamp(state.dip + body.drop * small, -1.9, 0.6)

	-- Каждая лапа идет туда, куда под ней движется земля: бег, ход боком и поворот на месте
	local along, quick = root.CFrame:VectorToObjectSpace(velocity) * PLAIN, 0
	for leg = 1, 4 do
		local spot = Beast.LEGS[leg].stand
		local move = along + Vector3.new(state.turn * spot.Z, 0, -state.turn * spot.X)
		local long = math.clamp(move.Magnitude / 12, 0, 1) * (1.5 + 2.1 * state.run + 0.5 * state.bound)
		quick = math.max(quick, move.Magnitude)
		local goal = if move.Magnitude > 0.8 then move.Unit * long else Vector3.zero
		state.half[leg] = state.half[leg]:Lerp(goal, math.min(delta * 12, 1))
	end
	ease("calm", 1 - math.clamp(quick / 8, 0, 1), 5)
	local before = state.phase
	local long = math.max(state.half[1].Magnitude, state.half[4].Magnitude, 0.6)
	state.phase = (before + math.clamp(quick * 0.2 / long, 0, 3.4) * delta) % 1
	if pace > 8 and not flying and before % 0.5 > state.phase % 0.5 then
		body.sound.Volume, body.sound.PlaybackSpeed = 0.15 + 0.3 * state.run, 1.6 + math.random() * 0.3
		body.sound:Play()
	end
	-- Лапы стоят на неровной земле, пока бежит не слишком быстро
	local near = not flying and pace < 90 and (workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude < 300
	for leg = 1, 4 do
		local offset = 0
		if near then
			local foot = root.CFrame:PointToWorldSpace(Beast.stand(leg) + state.half[leg] * 0.3)
			local found = workspace:Raycast(foot + Vector3.new(0, 3.5, 0), Vector3.new(0, -7, 0), solid)
			offset = if found then math.clamp(found.Position.Y - foot.Y, -1.5, 1.8) else 0
		end
		state.ground[leg] += (offset - state.ground[leg]) * math.min(delta * 12, 1)
	end

	-- Голова: в покое осматривается, у себя смотрит за камерой, в повороте забегает вперёд
	local yaw, pitch = math.clamp(state.turn * 0.12, -0.5, 0.5) + math.sin(clock * 0.7) * math.sin(clock * 0.31) * 0.4 * state.calm, 0
	if mine then
		local look = root.CFrame:VectorToObjectSpace(workspace.CurrentCamera.CFrame.LookVector)
		yaw += math.clamp(math.atan2(-look.X, -look.Z), -0.75, 0.75) * (if look.Z < 0.3 then 1 - state.run * 0.6 else 0)
		pitch = math.clamp(look.Y, -0.5, 0.4) * 0.5
	end
	ease("yaw", math.clamp(yaw, -0.9, 0.9), 6)
	ease("pitch", pitch, 6)
	state.clock, state.strike, state.whip = clock, since(model, "Bite", 0.75), since(model, "Whip", 0.95)
	if state.strike then
		state.side = model:GetAttribute("Side") or 1
	end
	ease("gape", if state.strike and state.strike < 0.7 or state.whip and state.whip < 0.6 then 0.8 else 0.1 + 0.22 * state.run + math.sin(clock * 3) * 0.04, 16)

	local pose = Beast.pose(state)
	for _, piece in body.pieces do
		local role = piece.role
		piece.hold.C0 = if role == "Thigh" then pose.legs[piece.leg][1]
			elseif role == "Shin" then pose.legs[piece.leg][2]
			elseif role == "Foot" then pose.legs[piece.leg][3]
			elseif role == "Knee" then pose.legs[piece.leg][4]
			elseif role == "Front" then pose.front
			elseif role == "Back" then pose.back
			elseif role == "Head" then pose.head
			elseif role == "Jaw" then pose.jaw
			elseif role == "Tail" then pose.tails[piece.order]
			else pose.middle
	end

	-- Следы: глаза, когти, хвост, пыль, а с 600 - огонь. Бежит ровно - со временем пропадают, разогнался - появляются снова
	if pace > body.peak * 1.25 then
		body.peak, body.fresh = pace, clock
	elseif pace < body.peak * 0.7 then
		body.peak = math.max(pace, 30)
	end
	body.vivid += if clock - body.fresh < LASTS then math.min(1 - body.vivid, delta * 4) else -math.min(body.vivid, delta / 2.5)
	if mine then
		thrill = body.vivid
	end
	for _, trail in body.trails do
		trail.Enabled = pace > 60 and body.vivid > 0.02
		trail.Lifetime = 0.05 + 0.4 * body.vivid
	end
	for leg, trail in body.claws do
		trail.Enabled = state.strike ~= nil and state.strike > 0.3 and state.strike < 0.65 and leg == (if state.side > 0 then 1 else 2)
	end
	if body.blade then
		body.blade.Enabled = state.whip ~= nil and state.whip > 0.12 and state.whip < 0.8
	end
	body.dust.Enabled, body.dust.Rate = pace > 30 and not flying and body.vivid > 0.02, math.clamp(pace / 5, 6, 70) * body.vivid
	body.fire.Enabled, body.fire.Rate = pace > 600 and body.vivid > 0.02, math.clamp(pace / 30, 20, 90) * body.vivid
	local gear = if pace > 1000 then 2 elseif pace > Beast.DEADLY then 1 else 0
	if gear > body.gear then
		burst(root, velocity.Unit, gear == 2)
		body.gear, body.beat = gear, clock
	elseif gear < body.gear and clock - body.beat > 1.5 and pace < (if body.gear == 2 then 800 else 120) then
		body.gear = gear
	end
end
RunService.PreSimulation:Connect(function(delta)
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local model, root = character and character:FindFirstChild("Hound"), character and character:FindFirstChild("HumanoidRootPart")
		if model and root and root:IsA("BasePart") then
			scan()
			animate(model, root, delta)
		end
	end
	for model, body in bodies do
		if not model:IsDescendantOf(workspace) then
			bodies[model] = nil
			body.spot:Destroy()
			body.sound:Destroy()
		end
	end
end)

-- Скорость на своём экране: шире обзор, ветер и полосы от краёв к глазам. Ничего не мигает
local screen = Instance.new("ScreenGui")
screen.Name, screen.ResetOnSpawn, screen.IgnoreGuiInset, screen.DisplayOrder, screen.Enabled = "BeastSpeed", false, true, -5, false
screen.Parent = player:WaitForChild("PlayerGui")
local lines: { { item: Frame, angle: number, far: number, rate: number } } = {}
for index = 1, 30 do
	local item = Instance.new("Frame")
	item.AnchorPoint, item.BorderSizePixel, item.BackgroundColor3 = Vector2.new(0.5, 0.5), 0, Color3.fromRGB(235, 240, 248)
	local fade = Instance.new("UIGradient")
	fade.Transparency, fade.Parent = NumberSequence.new(1, 0), item
	item.Parent = screen
	lines[index] = { item = item, angle = index * 2.39996, far = (index * 0.37) % 1, rate = 0.7 + (index * 0.61) % 0.6 }
end
local wind = Instance.new("Sound")
wind.Name, wind.SoundId, wind.Looped, wind.Volume, wind.Parent = "BeastWind", "rbxassetid://9125742262", true, 0, screen
local usual: number? = nil
local force = 0
RunService:BindToRenderStep("BeastScreen", Enum.RenderPriority.Camera.Value + 3, function(delta: number)
	local camera = workspace.CurrentCamera
	if not active or not camera then
		if usual and camera then
			camera.FieldOfView, usual, force = usual, nil, 0
			screen.Enabled = false
			wind:Stop()
		end
		return
	end
	if not usual then
		usual = math.min(camera.FieldOfView, 90)
		screen.Enabled = true
		wind:Play()
	end
	-- 0 до 50, 1 на 10000, каждая ступень во столько же раз
	local goal = math.clamp(math.log(math.max(flat.Magnitude, 1) / 50) / math.log(Beast.TOP / 50), 0, 1) * thrill
	force += (goal - force) * (1 - math.exp(-4 * delta))
	camera.FieldOfView = (usual :: number) + (114 - (usual :: number)) * force
	wind.Volume, wind.PlaybackSpeed = force * 1.1, 0.8 + force * 1.1
	local size = camera.ViewportSize
	local wide, shown = size.Magnitude / 2, math.floor(#lines * math.clamp(force * 1.6, 0, 1))
	notes.lines = shown
	local hot = Color3.fromRGB(235, 240, 248):Lerp(Color3.fromRGB(255, 120, 84), math.clamp(force * 2 - 1, 0, 1))
	for index, line in lines do
		line.item.Visible = index <= shown
		if index <= shown then
			line.far += delta * line.rate * (0.8 + force * 2)
			if line.far > 1 then
				line.far -= 1
				line.angle += 1.7
			end
			local reach = wide * (0.5 + 0.6 * line.far)
			line.item.Position = UDim2.fromOffset(size.X / 2 + math.cos(line.angle) * reach, size.Y / 2 + math.sin(line.angle) * reach)
			line.item.Size = UDim2.fromOffset(wide * (0.1 + 0.22 * force) * (0.5 + line.far), 1.5 + 1.5 * force)
			line.item.Rotation, line.item.BackgroundColor3 = math.deg(line.angle), hot
			line.item.BackgroundTransparency = 1 - math.sin(line.far * math.pi) * (0.18 + 0.3 * force)
		end
	end
	local gui = player:FindFirstChild("PlayerGui")
	local panel = gui and gui:FindFirstChild("BeastPanel")
	local button = panel and panel:FindFirstChild("BeastHunt")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if button and button:IsA("TextButton") and root and root:IsA("BasePart") then
		button.Text = if prey then `СТОП\n{math.round((prey.root.Position - root.Position).Magnitude)}` else "НАВОДКА"
	end
end)

UserInputService.JumpRequest:Connect(leap)
player:GetAttributeChangedSignal("LeapNow"):Connect(leap) -- приказ сервера вместо пальца, для проверок
