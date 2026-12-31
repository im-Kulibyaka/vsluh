--!strict
-- Монстр «Жало» на устройстве владельца: летит туда, куда смотрит камера (обычный джойстик ходьбы), сам берёт на прицел ближайшего
-- впереди, а кнопка «ПРОНЗИТЬ» бросает его в цель: рывок доворачивает за ней, шип входит в тело, и жало отлетает назад.
-- Кнопка «БЕЖАТЬ» сажает на землю, стену или дерево, прыжок поднимает. Тело, кнопки и урон: live/stinger.luau, поза: src/shared/Mosquito.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Report = require(script.Parent:WaitForChild("Gait")) :: any
local player = Players.LocalPlayer
local SEEK, CONE = 150, 0.45 -- на сколько шагов берёт на прицел и насколько в стороне от взгляда
local BODY = 1.3 -- радиус тела для столкновений

local mark: Highlight? = nil
local target: Model? = nil
local sought, rest = 0, 0
local loyal = 0 -- до какого времени держит уколотую цель, даже если она ушла из-под взгляда
local dash: { model: Model, began: number, hit: number?, away: Vector3 }? = nil
local moved = "-" -- как на самом деле ходят крыло и лапа, для отчёта
local fall = 0
local cling: Vector3? = nil -- куда смотрит спина, пока держится лапами: по нормали земли, стены или потолка
local pressed = Vector3.zero -- джойстик в прошлом кадре
local edge: RaycastResult?, edgeTill = nil, 0 -- грань, на которую заворачивает через край
local hover, facing = Vector3.zero, Vector3.zAxis -- поправка расстояния до опоры; куда смотрит, пока бежит
local pace, seen = Vector3.zero, "-"
local controls: any = nil

local Mosquito = require(ReplicatedStorage:WaitForChild("Mosquito")) :: any
local solid = RaycastParams.new()
solid.RespectCanCollide, solid.IgnoreWater = true, true
pcall(function()
	solid.CollisionGroup = "Beasts" -- сквозь деревья, как и остальные монстры
end)

-- За что держатся лапы: всё твёрдое, и стволы деревьев тоже
local grip = RaycastParams.new()
grip.RespectCanCollide, grip.IgnoreWater = true, true

local function trunk(model: Model): BasePart?
	return (model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model:FindFirstChild("HumanoidRootPart")) :: any
end
local function alive(model: Instance): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return model ~= player.Character and humanoid ~= nil and humanoid.Health > 0 and model:FindFirstChild("HumanoidRootPart") ~= nil
end
local function seek(root: BasePart, look: Vector3)
	if dash or os.clock() - sought < 0.15 then
		return
	end
	sought = os.clock()
	local best, near = nil, SEEK
	local bodies: { Instance } = {}
	for _, model in workspace:GetChildren() do
		if model:IsA("Model") and model:FindFirstChildOfClass("Humanoid") then
			table.insert(bodies, model)
			local part = if alive(model) then trunk(model) else nil
			if part then
				local way = part.Position - root.Position
				local mine = model == target and os.clock() < loyal and way.Magnitude < 70
				if mine then
					best, near = model, 0
				elseif way.Magnitude < near and way.Unit:Dot(look) > CONE then
					best, near = model, way.Magnitude
				end
			end
		end
	end
	solid.FilterDescendantsInstances = bodies
	grip.FilterDescendantsInstances = bodies
	target = best :: Model?
	if not mark then
		local light = Instance.new("Highlight")
		light.Name, light.FillTransparency, light.OutlineColor = "StingMark", 1, Color3.fromRGB(255, 40, 30)
		light.Parent = player:WaitForChild("PlayerGui")
		mark = light
	end
	(mark :: Highlight).Adornee = target
end
local function stab()
	if target and target.Parent and not dash and os.clock() > rest then
		dash = { model = target, began = os.clock(), hit = nil, away = Vector3.zero }
	end
end

-- Бег по любой поверхности: с земли на стену, по стене вверх, через край и по потолку. Возвращает скорость и куда смотреть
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
	return if flat.Magnitude > 0.001 then flat.Unit else normal:Cross(Vector3.xAxis).Unit
end
local function crawl(root: BasePart, view: CFrame, stick: Vector3, speed: number, delta: number): (Vector3, Vector3)
	local at, stand = root.Position, Mosquito.STAND
	local held = cling
	if not held then -- сел или падает: хватается за ближайшее
		local near = stand + 2.5
		for _, way in AROUND do
			local hit = workspace:Raycast(at, way * near, grip)
			if hit then
				near, held = hit.Distance, hit.Normal
			end
		end
	end
	if not held then
		fall = math.max(fall - 150 * delta, -110)
		cling, hover = nil, Vector3.new(0, fall, 0)
		local flat = flatten(view.LookVector, Vector3.yAxis, view.UpVector)
		facing = flat
		return (flat * -stick.Z + flat:Cross(Vector3.yAxis) * stick.X) * speed * 0.6, flat
	end
	fall = 0
	-- Джойстик вдоль поверхности: перед стеной «вперёд» значит вверх, вдоль стены - туда, куда смотрит камера
	local ahead, side
	if math.abs(view.RightVector:Dot(held)) < 0.75 then
		side = flatten(view.RightVector, held, view.LookVector)
		ahead = held:Cross(side)
	else
		ahead = flatten(view.LookVector, held, view.UpVector)
		side = ahead:Cross(held)
	end
	local way = ahead * -stick.Z + side * stick.X
	local running = way.Magnitude > 0.1
	-- Пока джойстик держат в одну сторону, поворот камеры у стены не разворачивает бег рывком
	if running and pressed.Magnitude > 0.1 and stick.Unit:Dot(pressed.Unit) > 0.7 and way.Unit:Dot(facing) < -0.2 then
		way = flatten(facing, held, way) * way.Magnitude
	end
	pressed = stick
	local normal = held
	local wall = if running then workspace:Raycast(at, way.Unit * (stand + 0.4 + speed * 0.03), grip) else nil
	local floor = workspace:Raycast(at + held * 0.3, -held * (stand + 1.8), grip)
	if wall and wall.Normal:Dot(way.Unit) < -0.35 then
		normal, floor = wall.Normal, wall -- упёрся: переходит на стену
	elseif floor then
		normal = floor.Normal
	else -- край: заглядывает за него и перелезает
		local back = if running then way.Unit else facing
		for _, reach in { stand + 0.6, stand + 1.6 } do
			floor = floor or workspace:Raycast(at - held * reach + back * 0.8, -back * 4.5, grip)
		end
		if floor then -- заворачивает сразу, вместе с разбегом, и миг держится за новую грань, пока до неё не дошёл
			normal = floor.Normal
			local round = flatten(-held, normal, back)
			pace, facing, held = round * pace.Magnitude, round, normal
			if running then
				way = round * way.Magnitude
			end
			edge, edgeTill = floor, os.clock() + 0.2
		elseif edge and os.clock() < edgeTill then
			floor, normal = edge, edge.Normal
			way = if running then facing * way.Magnitude else way
		else
			cling = nil
			return way * speed, facing
		end
	end
	local touch = floor :: RaycastResult
	local turned = held:Lerp(normal, math.min(delta * 16, 1))
	cling = if turned.Magnitude > 0.1 then turned.Unit else normal
	local now = cling :: Vector3
	hover = normal * math.clamp((stand - (at - touch.Position):Dot(normal)) * 14, -45, 45)
	if running then
		facing = way
	elseif now.Y > 0.8 then
		facing = view.LookVector -- на земле стоя смотрит за камерой
	end
	facing = flatten(facing, now, view.UpVector)
	return if running then flatten(way, normal, way) * way.Magnitude * speed else Vector3.zero, facing
end

RunService:BindToRenderStep("Stinger", Enum.RenderPriority.Camera.Value + 2, function(delta: number)
	local character, camera = player.Character, workspace.CurrentCamera
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local motor = root and root:FindFirstChild("StingFly") :: LinearVelocity?
	local turn = root and root:FindFirstChild("StingTurn") :: AlignOrientation?
	if not root or not motor or not turn or not camera then
		if mark then
			mark:Destroy()
			mark, target, dash, pace = nil, nil, nil, Vector3.zero
		end
		return
	end
	if not controls then
		local module = player:WaitForChild("PlayerScripts"):FindFirstChild("PlayerModule")
		controls = module and (require :: any)(module):GetControls()
	end
	-- Скорость, рывок и длину шипа задаёт live/stinger.luau
	local SPEED, DASH, TIP = motor:GetAttribute("Speed") :: any or 95, motor:GetAttribute("Dash") :: any or 240, motor:GetAttribute("Tip") :: any or 4.2
	local look = camera.CFrame.LookVector
	local stick = if controls then controls:GetMoveVector() else Vector3.zero
	stick = player:GetAttribute("StickNow") :: any or stick -- приказ сервера вместо пальца, для проверок
	local goal = camera.CFrame:VectorToWorldSpace(stick) * SPEED
	local face = if goal.Magnitude > 5 then goal.Unit:Lerp(look, 0.5) else look
	-- Бег: стоит на лапах по наклону земли, без опоры падает
	local body = (character :: Model):FindFirstChild("Stinger")
	local walking, up = body ~= nil and body:GetAttribute("Walking") == true, Vector3.yAxis
	local ahead = look * Vector3.new(1, 0, 1)
	seek(root, if walking and ahead.Magnitude > 0.01 then ahead.Unit else look) -- на земле камера смотрит сверху, цель ищем по сторонам света
	if walking and not dash then
		goal, face = crawl(root, camera.CFrame, stick, (motor:GetAttribute("Run") :: any or 60), delta)
		up = cling or Vector3.yAxis
	else
		cling, hover, fall = nil, Vector3.zero, 0
	end
	local now = dash
	if now then
		local part = trunk(now.model)
		local since = os.clock() - now.began
		if now.hit then -- вошёл: миг держится в теле, потом отлетает
			local after = os.clock() - now.hit
			goal = if after < 0.16 then Vector3.zero else now.away * 75
			face = -now.away
			pace = goal
			if after > 0.42 then
				dash, rest, loyal = nil, os.clock() + 0.6, os.clock() + 4
			end
		elseif not part or not alive(now.model) or since > 2.2 then
			dash = nil
		else
			local way = part.Position + part.AssemblyLinearVelocity * 0.05 - root.Position
			face = way.Unit
			goal = if since < 0.16 then -way.Unit * 22 else way.Unit * DASH -- короткий замах назад
			pace = goal
			if since > 0.16 and way.Magnitude < TIP + DASH * delta then
				now.hit, now.away = os.clock(), -(way.Unit) + Vector3.new(0, 0.1, 0)
				seen = `{now.model.Name} за {math.round(since * 100) / 100} с`
				local remotes = ReplicatedStorage:FindFirstChild("Remotes")
				local remote = remotes and remotes:FindFirstChild("Sting")
				if remote then
					(remote :: RemoteEvent):FireServer(now.model)
				end
			end
		end
	end
	if not dash then
		pace = pace:Lerp(goal, math.min(delta * (if walking then 12 else 6), 1))
	end
	-- В землю и стены не влетает, а скользит вдоль них
	local move = pace
	for _ = 1, if walking and not dash then 0 else 2 do
		if move.Magnitude > 0.5 then
			local hit = workspace:Spherecast(root.Position - move.Unit * 0.4, BODY, move.Unit * (move.Magnitude * 0.05 + 0.8), solid)
			if hit and move:Dot(hit.Normal) < 0 then
				move -= hit.Normal * move:Dot(hit.Normal)
			end
		end
	end
	local clock = os.clock()
	motor.VectorVelocity = move + (if dash then Vector3.zero elseif walking then hover else Vector3.new(math.sin(clock * 2.3), math.sin(clock * 3.7) * 1.4, math.cos(clock * 1.9)))
	turn.CFrame = if walking and not dash then CFrame.lookAlong(Vector3.zero, face, up) else CFrame.lookAlong(Vector3.zero, if face.Magnitude > 0.05 then face.Unit else look)
	Report.sting = `цель {if target then target.Name else "нет"}, рывок {dash ~= nil}, скорость {math.round(root.AssemblyLinearVelocity.Magnitude)}, укол {seen}, бежит {walking} спина {if cling then ("%.1f %.1f %.1f"):format(cling.X, cling.Y, cling.Z) else "нет"}, {moved}`
end)

-- Анимация всех таких монстров, которых видно: каждое устройство считает её само
type Piece = { hold: Motor6D, part: BasePart, role: string, leg: number, side: number, hind: boolean, order: number, at: CFrame, rest: CFrame, hinge: Vector3 }
type Body = { pieces: { Piece }, count: number, air: number, phase: number, roll: number, heading: Vector3, low: number, high: number, near: number, far: number, since: number }
local bodies: { [Instance]: Body } = setmetatable({}, { __mode = "k" }) :: any
local function study(model: Instance): Body
	local pieces: { Piece } = {}
	for _, part in model:GetChildren() do
		local hold, at = part:FindFirstChild("Hold"), part:GetAttribute("At") :: any
		if part:IsA("BasePart") and hold and hold:IsA("Motor6D") and at then
			table.insert(pieces, {
				hold = hold, part = part, role = part:GetAttribute("Role") :: any or "", leg = part:GetAttribute("Leg") :: any or 0, side = part:GetAttribute("Side") :: any or 1,
				hind = part:GetAttribute("Hind") == true, order = part:GetAttribute("Order") :: any or 0, at = at,
				rest = part:GetAttribute("Rest") :: any or CFrame.identity, hinge = part:GetAttribute("Hinge") :: any or Vector3.zero,
			})
		end
	end
	return { pieces = pieces, count = #model:GetChildren(), air = 1, phase = 0, roll = 0, heading = Vector3.zAxis, low = 9, high = -9, near = 9, far = -9, since = os.clock() }
end
local function animate(model: Instance, root: BasePart, delta: number)
	local known: Body? = bodies[model]
	local body = if known and known.count == #model:GetChildren() and #known.pieces > 0 then known else study(model)
	bodies[model] = body
	local clock, frame = os.clock(), root.CFrame
	local speed = frame:VectorToObjectSpace(root.AssemblyLinearVelocity)
	if root.Parent ~= player.Character then
		grip.FilterDescendantsInstances = { root.Parent :: Instance } -- чужой комар: свои детали лапам не опора
	end
	local floor = if model:GetAttribute("Walking") then workspace:Raycast(root.Position, -frame.UpVector * (Mosquito.STAND + 1.6), grip) else nil
	body.air += ((if floor then 0 else 1) - body.air) * math.min(delta * 10, 1)
	local air = body.air
	-- Крен в поворотах и лёгкое покачивание на бегу
	local heading = frame.LookVector
	local turn = math.clamp(body.heading:Cross(heading).Y / math.max(delta, 0.004), -4, 4)
	body.heading = heading
	body.roll += (turn - body.roll) * math.min(delta * 6, 1)
	local flat = Vector3.new(speed.X, 0, speed.Z)
	local pacing = math.clamp(flat.Magnitude / 14, 0, 1) * (1 - air)
	body.phase = (body.phase + math.clamp(flat.Magnitude / 5, 0, 5.5) * delta) % 1
	local sway = CFrame.new(0, math.sin(body.phase * math.pi * 4) * 0.07 * pacing + math.sin(clock * 1.8) * 0.03 * (1 - air), 0)
		* CFrame.Angles(math.sin(body.phase * math.pi * 4) * 0.03 * pacing, 0, body.roll * 0.14 * air + math.sin(body.phase * math.pi * 2) * 0.05 * pacing)
	local stride = if flat.Magnitude > 0.5 then flat.Unit * 1.15 * pacing else Vector3.zero
	-- Лапы: на бегу шагают, стопа ложится на землю под ней
	local legs: { { CFrame } } = {}
	for leg = 1, 6 do
		local foot = Mosquito.hang(leg, clock) + Vector3.new(0, 0, math.clamp(flat.Magnitude / 95, 0, 1.2) * 0.5)
		if air < 0.98 then
			local stand = Mosquito.stand(leg)
			local step = stand + Mosquito.step(leg, body.phase, stride)
			local hit = workspace:Raycast(frame * Vector3.new(step.X, 0.6, step.Z), -frame.UpVector * (Mosquito.STAND + 2), grip)
			if hit then
				step += Vector3.new(0, math.clamp(frame:PointToObjectSpace(hit.Position).Y + Mosquito.STAND, -1, 1.2), 0)
			end
			foot = step:Lerp(foot, air)
		end
		legs[leg] = { Mosquito.leg(leg, sway:PointToObjectSpace(foot)) }
	end
	for _, piece in body.pieces do
		local at, role = piece.at, piece.role
		if role == "Wing" then
			at = Mosquito.wing(piece.side, piece.hind, clock, air) * piece.rest
		elseif role == "Tail" then
			at = Mosquito.tail(piece.order, clock, air, body.roll) * at
		elseif role == "Feeler" then
			at = CFrame.new(piece.hinge) * CFrame.Angles(math.sin(clock * 5 + piece.side) * 0.12, math.sin(clock * 3.3 + piece.side * 2) * 0.14, 0) * CFrame.new(-piece.hinge) * at
		elseif piece.leg > 0 then
			local set = legs[piece.leg]
			at = if role == "Thigh" then set[1] elseif role == "Shin" then set[2] elseif role == "Claw" then set[3] else set[4]
		end
		piece.hold.C0 = sway * at
		-- Замер по настоящей детали, а не по расчёту
		if role == "Wing" and not piece.hind and piece.side == 1 and piece.rest.X == 0 then
			local high = frame:PointToObjectSpace(piece.part.Position).Y
			body.low, body.high = math.min(body.low, high), math.max(body.high, high)
		elseif role == "Claw" and piece.leg == 1 then
			local ahead = -frame:PointToObjectSpace(piece.part.Position).Z
			body.near, body.far = math.min(body.near, ahead), math.max(body.far, ahead)
		end
	end
	if clock - body.since > 0.5 then
		moved = ("крыло %.1f..%.1f, лапа %.1f..%.1f, деталей %d, воздух %.1f"):format(body.low, body.high, body.near, body.far, #body.pieces, air)
		body.low, body.high, body.near, body.far, body.since = 9, -9, 9, -9, clock
	end
end
RunService.PreSimulation:Connect(function(delta)
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local model, root = character and character:FindFirstChild("Stinger"), character and character:FindFirstChild("HumanoidRootPart")
		if model and root and root:IsA("BasePart") then
			animate(model, root, delta)
		end
	end
end)

local function watch(item: Instance)
	if item.Name == "StingerStab" and item:IsA("GuiButton") then
		item.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				stab()
			end
		end)
	end
end
local gui = player:WaitForChild("PlayerGui")
gui.DescendantAdded:Connect(watch)
for _, item in gui:GetDescendants() do
	watch(item)
end
UserInputService.InputBegan:Connect(function(input, handled)
	if not handled and input.KeyCode == Enum.KeyCode.F then
		stab()
	end
end)
-- Приказ сервера вместо пальца, для проверок
player:GetAttributeChangedSignal("StingNow"):Connect(stab)
-- Прыжок отрывает от земли
UserInputService.JumpRequest:Connect(function()
	local body = player.Character and player.Character:FindFirstChild("Stinger")
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local remote = remotes and remotes:FindFirstChild("Sting")
	if body and remote and body:GetAttribute("Walking") then
		body:SetAttribute("Walking", false)
		pace = pace * 0.5 + (cling or Vector3.yAxis) * 50 + Vector3.new(0, 25, 0);
		(remote :: RemoteEvent):FireServer(false)
	end
end)
