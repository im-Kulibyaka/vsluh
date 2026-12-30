-- Монстр «Голова VR» на устройстве того, кто в неё превратился. Джойстики: полёт (куда смотрит камера и вбок), камера,
-- место каждой руки и угол каждой руки; ползунки выдвигают руку туда, куда направлена игла. Всё остаётся там, где оставили, как в VR.
-- Выпад колет вперёд; самонаводка держит иглы на теле ближайшего перед головой; «ДОБИТЬ» колет наколотого второй иглой.
-- Джойстик «удар» ведёт сразу место и угол руки: махнул - порезал, отпустил - рука вернулась. Наколотый от удара о землю гибнет.
-- Кнопки, урон и детали: live/head.luau. Сервер отдал этому устройству владение деталями, поэтому движение видят все.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any -- показания для Report

local OneStick = require(script.Parent:WaitForChild("OneStick")) :: any

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local LENGTH = 26 -- длина иглы, как в live/head.luau
local SIDE, HIGH, NEAR, OUT = 17, 16, 5, 28 -- докуда достаёт рука: вбок, вверх и вниз, обычная длина вперёд, насколько выдвигает ползунок
local BEND = 1.35 -- угол руки у края джойстика, радиан
local SLOW, QUICK = 12, 140 -- скорость полёта у краёв ползунка
local TURN_SPEED, BODY = 2.4, 4.7 -- поворот камеры (радиан в секунду), радиус головы для столкновений
local FAST = 26 -- с какой скоростью остриё (студов в секунду) протыкает; медленнее только касается
local SMASH = 40 -- с какой скоростью (студов в секунду) наколотый должен удариться о землю, чтобы убить
local SEEK, CONE = 95, 0.55 -- самонаводка: на сколько студов и насколько в стороне от взгляда

type Hand = { side: string, sign: number, goal: Vector3, now: Vector3, stab: any, tip: Vector3?, last: { [Instance]: number }, raw: Vector2, way: Vector3?, turn: Vector2, out: number, long: number, face: Vector3?, swing: Vector2?, calm: number, whoosh: number, drag: { [Instance]: { at: Vector3, since: number, fall: number } }, mark: BasePart? }
local function newHand(side: string, sign: number): Hand
	return { side = side, sign = sign, goal = Vector3.new(8 * sign, -2, NEAR), now = Vector3.new(5 * sign, -4, 2), stab = nil, tip = nil, last = {}, raw = Vector2.new(8 * sign / SIDE, 2 / HIGH), turn = Vector2.zero, out = 0, long = 0, calm = 0, whoosh = 0, drag = {} }
end
local hands: { [string]: Hand } = {}
local current: Model? = nil
local seen = ""

local function aim(hand: Hand, raw: Vector2) -- raw: отклонение ручки, 1 - край круга
	hand.raw = raw
	hand.goal = Vector3.new(raw.X * SIDE, -raw.Y * HIGH, NEAR)
end
local assist = true -- самонаводка
local pick = 0.25 -- ползунок скорости полёта, 0-1
-- Отпустили джойстик удара: рука плавно возвращается и по пути никого не задевает
local function rest(hand: Hand)
	if hand.swing then
		hand.swing, hand.calm = nil, os.clock() + 0.3
	end
end
local sticks = { Fly = Vector2.zero, Look = Vector2.zero } -- отклонения полёта и камеры, до 1
local ordered: any = nil -- приказ с сервера вместо пальца, для проверок

local function send(...)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local remote = remotes and remotes:FindFirstChild("VrHand")
	if remote then
		(remote :: RemoteEvent):FireServer(...)
	end
end

-- Живые рядом: персонажи и мишени
local function bodies(): { Model }
	local found = {}
	for _, model in workspace:GetChildren() do
		local humanoid = model ~= player.Character and model:IsA("Model") and model:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and model:FindFirstChild("HumanoidRootPart") then
			table.insert(found, model :: Model)
		end
	end
	return found
end
local function stuckOn(model: Model, needle: BasePart): boolean
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and root.AssemblyRootPart == needle
end

local function trunk(body: Model): BasePart?
	return (body:FindFirstChild("UpperTorso") or body:FindFirstChild("Torso") or body:FindFirstChild("HumanoidRootPart")) :: any
end
-- Кого держат на прицеле: ближайший перед головой; ищем несколько раз в секунду
local target: Model?, sought = nil, 0
local function seek(center: CFrame, needles: { BasePart })
	if os.clock() - sought < 0.15 then
		return
	end
	sought = os.clock()
	local best, near = nil, SEEK
	for _, body in bodies() do
		local held = false
		for _, needle in needles do
			held = held or stuckOn(body, needle)
		end
		local part = trunk(body)
		if part and not held then
			local way = part.Position - center.Position
			if way.Magnitude < near and way.Unit:Dot(center.LookVector) > CONE then
				best, near = body, way.Magnitude
			end
		end
	end
	target = best
end

-- Быстрый выпад: короткий замах назад, рука летит вперёд и возвращается. part - куда довести остриё
local function stab(hand: Hand, part: BasePart?)
	if hand.stab or not current then
		return
	end
	if not part and assist and target and target.Parent then
		part = trunk(target)
	end
	hand.stab = { start = os.clock(), part = part }
	send("swing", hand.side)
end
-- Уколоть того, кто уже висит на другой игле
local function finish()
	local model = current
	if not model then
		return
	end
	for side, hand in hands do
		local needle = model:FindFirstChild("Needle" .. side) :: BasePart?
		for _, body in (if needle then bodies() else {}) :: { Model } do
			if stuckOn(body, needle :: BasePart) then
				stab(hands[if side == "R" then "L" else "R"], trunk(body))
				return
			end
		end
	end
end

local function press(item: GuiButton, action: () -> ())
	item.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			action()
			item.BackgroundTransparency = 0.2
			task.delay(0.15, function()
				item.BackgroundTransparency = 0.5
			end)
		end
	end)
end
local function label(item: Instance)
	(item :: TextButton).Text = `НАВОДКА\n{if assist then "ВКЛ" else "ВЫКЛ"}`
end
local function watch(item: Instance)
	if not item:IsA("GuiButton") or not item:FindFirstAncestor("HeadPanel") then
		return
	end
	local control = item :: GuiButton
	local side = control.Name:match("^Stab([LR])$")
	if side then
		press(control, function()
			if hands[side] then
				stab(hands[side])
			end
		end)
	elseif control.Name == "HeadFinish" then
		press(control, finish)
	elseif control.Name == "HeadAim" then
		label(control)
		press(control, function()
			assist = not assist
			label(control)
		end)
	end
	local kind = control.Name:match("^Stick(%a+)$")
	local slide = control.Name:match("^Slide(%a+)$")
	if not kind and not slide then
		return
	end
	local turned = kind and kind:match("^Turn([LR])$")
	local swung = kind and kind:match("^Swing([LR])$")
	local finger: InputObject? = nil
	local from, moved, began = Vector2.zero, 0, 0
	local function put(place: Vector2)
		local step = (place - from) / (control.AbsoluteSize / 2)
		moved += (place - from).Magnitude
		from = place
		-- Ручку рук ведёт движение пальца, поэтому рука не прыгает к месту касания
		local function shift(raw: Vector2): Vector2
			raw += step
			return if raw.Magnitude > 1 then raw.Unit else raw
		end
		if slide == "Fly" then
			pick = math.clamp((place.X - control.AbsolutePosition.X) / control.AbsoluteSize.X, 0, 1)
		elseif swung then
			local hand = hands[swung]
			if hand then
				hand.swing = shift(hand.swing or Vector2.zero)
			end
		elseif slide then
			local hand = hands[slide]
			if hand then
				hand.out = math.clamp(hand.out - step.Y / 1.4, 0, 1)
			end
		elseif turned then
			local hand = hands[turned]
			if hand then
				hand.turn = shift(hand.turn)
			end
		elseif hands[kind :: string] then
			aim(hands[kind :: string], shift(hands[kind :: string].raw))
		else
			local way = (place - (control.AbsolutePosition + control.AbsoluteSize / 2)) / (control.AbsoluteSize / 2)
			sticks[kind :: string] = if way.Magnitude > 1 then way.Unit else way
		end
	end
	control.InputBegan:Connect(function(input)
		if not finger and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			if kind and not OneStick.take(kind) then
				return -- с этой стороны уже держат другой джойстик
			end
			finger, from, moved, began = input, Vector2.new(input.Position.X, input.Position.Y), 0, os.clock()
			put(from)
		end
	end)
	local changed = UserInputService.InputChanged:Connect(function(input)
		local held = finger
		if held and (input == held or held.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then
			put(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)
	local ended = UserInputService.InputEnded:Connect(function(input)
		if input ~= finger then
			return
		end
		finger = nil
		if kind then
			OneStick.free(kind)
		end
		if swung and hands[swung] then
			rest(hands[swung])
			if moved < 9 and os.clock() - began < 0.3 then
				stab(hands[swung]) -- короткое касание: просто удар вперёд
			end
		elseif turned and hands[turned] and moved < 9 and os.clock() - began < 0.3 then
			hands[turned].turn = Vector2.zero -- короткое касание: игла снова прямо
		elseif kind and sticks[kind] then
			sticks[kind] = Vector2.zero
		end
	end)
	local knob = control:WaitForChild("Knob") :: Frame
	local drawn = RunService.RenderStepped:Connect(function()
		if slide == "Fly" then
			knob.Position = UDim2.fromScale(0.08 + 0.84 * pick, 0.5)
			return
		elseif slide then
			knob.Position = UDim2.fromScale(0.5, 0.85 - 0.7 * (if hands[slide] then hands[slide].out else 0))
			return
		end
		local hand = hands[swung or turned or kind :: string]
		local raw = if swung then (hand and hand.swing or Vector2.zero) elseif not hand then sticks[kind :: string] or Vector2.zero elseif turned then hand.turn else hand.raw
		knob.Position = UDim2.fromScale(0.5 + raw.X * 0.4, 0.5 + raw.Y * 0.4)
	end)
	control.Destroying:Once(function()
		if kind then
			OneStick.free(kind)
		end
		changed:Disconnect()
		ended:Disconnect()
		drawn:Disconnect()
	end)
end
gui.DescendantAdded:Connect(function(item)
	task.spawn(watch, item)
end)
for _, item in gui:GetDescendants() do
	task.spawn(watch, item)
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
-- Прошло ли остриё за кадр сквозь чьё-то тело
local function touch(hand: Hand, needle: BasePart, tip: Vector3, speed: number)
	if speed < FAST or not hand.tip or (os.clock() < hand.calm and not hand.stab and not hand.swing) then
		return
	end
	local list: { Instance } = {}
	for _, body in bodies() do
		if not stuckOn(body, needle) and os.clock() - (hand.last[body] or 0) > 0.45 then
			table.insert(list, body)
		end
	end
	if #list == 0 then
		return
	end
	params.FilterDescendantsInstances = list
	local forward = needle.CFrame.UpVector
	local begin = (hand.tip :: Vector3) - forward * 3 -- чуть позади, чтобы не начать внутри тела
	local hit = workspace:Raycast(begin, tip - begin, params)
	for back = 0, if hand.swing then LENGTH - 3 else 9, 1.5 do -- взмах вбок: задевает передняя часть иглы, при ударе джойстиком - вся
		if not hit then
			local old = hand.tip :: Vector3 - (hand.way or forward) * back
			hit = workspace:Raycast(old, tip - forward * back - old, params)
		end
	end
	if not hit then
		return
	end
	local part: Instance = hit.Instance
	local body: Instance? = part
	while body and body.Parent ~= workspace do
		body = body.Parent
	end
	if not body then
		return
	end
	if part.Parent ~= body then -- шляпа или волосы - это голова
		part = if part:FindFirstAncestorOfClass("Accessory") then body:FindFirstChild("Head") or part else body:FindFirstChild("HumanoidRootPart") or part
	end
	-- Наведённый выпад идёт в тело: рука, оказавшаяся на пути, урон не снижает
	local aimed = hand.stab and hand.stab.part
	if aimed and aimed.Parent == body then
		part = aimed
	end
	hand.last[body] = os.clock()
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart
	seen = `{hand.side} {part.Name} скорость {speed // 1}`
	-- Взмах джойстиком удара поперёк иглы режет, а не накалывает
	if hand.swing and not hand.stab and (tip - hand.tip :: Vector3).Unit:Dot(forward) < 0.75 then
		seen = `{hand.side} порез {part.Name} скорость {speed // 1}`
		send("cut", hand.side, body, part.Name)
		return
	end
	send("hit", hand.side, body, part.Name, needle.CFrame:ToObjectSpace(root.CFrame))
end

local solid = RaycastParams.new() -- земля и стены без персонажей
solid.RespectCanCollide = true
-- Наколотого с размаху ударили о землю
local function smash(hand: Hand, needle: BasePart, place: CFrame, delta: number)
	local drag: { [Instance]: { at: Vector3, since: number, fall: number } } = {}
	for _, body in bodies() do
		if stuckOn(body, needle) then
			local at = place * needle.CFrame:PointToObjectSpace((body :: any).HumanoidRootPart.Position)
			local old = hand.drag[body]
			local since = if old then old.since else os.clock()
			local move = if old then at - old.at else Vector3.zero
			-- Скорость вниз за последние мгновения: у самой земли рука уже может идти по дуге вбок
			local fall = math.max(-move.Y / math.max(delta, 1 / 240), if old then old.fall - 160 * delta else 0)
			-- Первые 0,6 секунды рука возвращается после укола: не считаем
			if old and fall >= SMASH and os.clock() - since > 0.6 then
				local hit = workspace:Raycast(old.at, move + Vector3.new(0, -3.2, 0), solid)
				if hit and hit.Normal.Y > 0.5 then
					seen = `{hand.side} о землю {fall // 1}`
					send("smash", hand.side, body, hit.Position)
					fall = 0
				end
			end
			drag[body] = { at = at, since = since, fall = fall }
		end
	end
	hand.drag = drag
end

local function smooth(value: number): number
	value = math.clamp(value, 0, 1)
	return value * value * (3 - 2 * value)
end
local look = CFrame.identity
local controls: any = nil
local function walking(on: boolean) -- обычный джойстик ходьбы и прыжок на время полёта убираем
	if not controls then
		local module = player:WaitForChild("PlayerScripts"):FindFirstChild("PlayerModule")
		controls = module and (require :: any)(module):GetControls()
	end
	if controls then
		if on then
			controls:Enable()
		else
			controls:Disable()
		end
	end
end
-- Отодвинуть камеру, потом снова разрешить приближать пальцами
local function zoom(distance: number)
	local least, most = 0.5, player.CameraMaxZoomDistance
	player.CameraMinZoomDistance, player.CameraMaxZoomDistance = distance, distance
	task.wait(0.5)
	player.CameraMinZoomDistance, player.CameraMaxZoomDistance = least, math.max(most, distance)
end
local munch: any = nil -- укус: { start, side }
local function start(model: Model)
	current = model
	hands = { R = newHand("R", 1), L = newHand("L", -1) }
	seen, munch, ordered, target = "", nil, nil, nil
	sticks.Fly, sticks.Look = Vector2.zero, Vector2.zero
	task.spawn(walking, false)
	task.spawn(zoom, 27)
	model:GetAttributeChangedSignal("Bite"):Connect(function()
		local ok, data = pcall(HttpService.JSONDecode, HttpService, model:GetAttribute("Bite") :: string)
		if ok then
			munch = { start = os.clock(), side = data.side }
		end
	end)
	-- Приказ с сервера (проверки): { side, x, y, turn = {x, y}, out, stab }, { aim }, { finish } или { fly = {x, y}, look = {x, y}, seconds }
	model:GetAttributeChangedSignal("Order"):Connect(function()
		local ok, order = pcall(HttpService.JSONDecode, HttpService, model:GetAttribute("Order") :: string)
		if not ok then
			return
		end
		local hand = hands[order.side]
		if hand then
			if order.x then
				aim(hand, Vector2.new(order.x, order.y))
			end
			if order.turn then
				hand.turn = Vector2.new(order.turn[1], order.turn[2])
			end
			hand.out = order.out or hand.out
			if order.swing then
				hand.swing = Vector2.new(order.swing[1], order.swing[2])
			elseif order.rest then
				rest(hand)
			end
			if order.stab then
				stab(hand)
			end
		elseif order.aim ~= nil then
			assist = order.aim
			local item = gui:FindFirstChild("HeadAim", true)
			if item then
				label(item)
			end
		elseif order.speed then
			pick = order.speed
		elseif order.finish then
			finish()
		elseif order.seconds then
			order.ends = os.clock() + order.seconds
			ordered = order
		end
	end)
	local camera = workspace.CurrentCamera
	if camera then
		look = camera.CFrame.Rotation
	end
end

-- Камера: поворачиваем её до штатного скрипта, он подхватывает направление
RunService:BindToRenderStep("VrLook", Enum.RenderPriority.Camera.Value - 2, function(delta)
	local camera = workspace.CurrentCamera
	if not current or not camera then
		return
	end
	if ordered then
		local done = os.clock() > ordered.ends
		sticks.Fly = if ordered.fly and not done then Vector2.new(ordered.fly[1], ordered.fly[2]) else Vector2.zero
		sticks.Look = if ordered.look and not done then Vector2.new(ordered.look[1], ordered.look[2]) else Vector2.zero
		if done then
			ordered = nil
		end
	end
	local turn = sticks.Look
	if turn.Magnitude < 0.06 then
		return
	end
	turn *= turn.Magnitude -- у середины точнее, у края быстрее
	local pitch, yaw = camera.CFrame:ToOrientation()
	pitch = math.clamp(pitch - turn.Y * TURN_SPEED * 0.75 * delta, -1.35, 1.35)
	yaw -= turn.X * TURN_SPEED * delta
	local focus = camera.Focus.Position
	local away = (camera.CFrame.Position - focus).Magnitude
	local rotation = CFrame.fromOrientation(pitch, yaw, 0)
	camera.CFrame = CFrame.new(focus) * rotation * CFrame.new(0, 0, away)
end)

local pace = Vector3.zero
-- Полёт в любую сторону; в землю и стены голова не входит, а скользит вдоль них
local function fly(root: BasePart, camera: Camera, delta: number)
	local motor = root:FindFirstChild("HeadFly") :: LinearVelocity?
	if not motor then
		return
	end
	local way = sticks.Fly
	local goal = (camera.CFrame.RightVector * way.X - camera.CFrame.LookVector * way.Y) * (SLOW + (QUICK - SLOW) * pick)
	pace = pace:Lerp(goal, math.min(delta * 5, 1))
	local ignore: { Instance } = {}
	for _, model in workspace:GetChildren() do
		if model:IsA("Model") and model:FindFirstChildOfClass("Humanoid") then
			table.insert(ignore, model)
		end
	end
	solid.FilterDescendantsInstances = ignore
	local move = pace
	for _ = 1, 2 do
		if move.Magnitude > 0.5 then
			local hit = workspace:Spherecast(root.Position - move.Unit * 0.5, BODY, move.Unit * (move.Magnitude * 0.06 + 1), solid)
			if hit and move:Dot(hit.Normal) < 0 then
				move -= hit.Normal * move:Dot(hit.Normal)
			end
		end
	end
	local below = workspace:Raycast(root.Position, Vector3.new(0, -BODY, 0), solid)
	if below then -- оказалась в земле: всплывает
		move += Vector3.new(0, (BODY - below.Distance) * 6, 0)
	end
	motor.VectorVelocity = move
end

local function humanoidOf(): Humanoid?
	return player.Character and player.Character:FindFirstChildOfClass("Humanoid")
end
RunService:BindToRenderStep("VrHead", Enum.RenderPriority.Camera.Value + 3, function(delta)
	local character, camera = player.Character, workspace.CurrentCamera
	local model = character and character:FindFirstChild("VrHead") :: Model?
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not model or not root or not camera then
		if current then
			current, hands, Gait.vr, Gait.eye, ordered, pace = nil, {}, nil, nil, nil, Vector3.zero
			task.spawn(walking, true)
			task.spawn(zoom, 12.5)
			local humanoid = humanoidOf()
			if humanoid then
				humanoid.CameraOffset = Vector3.zero
			end
		end
		return
	end
	local skull = model:FindFirstChild("Skull") :: BasePart?
	local jaw = model:FindFirstChild("Jaw") :: BasePart?
	if not skull or not jaw or not model:FindFirstChild("NeedleR") or not model:FindFirstChild("NeedleL") then
		return
	end
	if current ~= model then
		start(model)
	end
	local humanoid = humanoidOf()
	local eye = (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1.5 -- камера приближена до упора: вид из глаз
	if humanoid then -- со стороны камера смотрит поверх головы
		humanoid.CameraOffset = humanoid.CameraOffset:Lerp(if eye then Vector3.zero else Vector3.new(0, 5.5, 0), math.min(delta * 8, 1))
	end
	fly(root, camera, delta)
	local clock = os.clock()
	local bob = Vector3.new(math.sin(clock * 0.9) * 0.3, math.sin(clock * 1.7) * 0.6, 0)
	look = look:Lerp(camera.CFrame.Rotation, math.min(delta * 16, 1))
	local center = CFrame.new(root.Position + bob) * look
	local sway = CFrame.Angles(math.sin(clock * 1.1) * 0.04, 0, math.sin(clock * 0.8) * 0.05)
	-- Рот: дышит, при укусе широко открывается, смыкается и дожёвывает
	local open, lunge, since = 1.5 + math.sin(clock * 1.3) * 1.5, 0, if munch then clock - munch.start else 99
	local snap = if munch and munch.side then 0.9 else 0.38
	if since < snap then
		open = 5 + 40 * smooth(since / (snap * 0.7))
		lunge = -1.2 * smooth(since / snap)
	elseif since < snap + 0.08 then
		open, lunge = 45 * (1 - (since - snap) / 0.08), 2.5
	elseif since < snap + 0.9 then
		local chew = since - snap - 0.08
		open = math.abs(math.sin(chew * 11)) * 14 * (1 - chew / 0.85)
		lunge = 2.5 * (1 - smooth(chew / 0.5))
	elseif munch then
		munch = nil
	end
	-- Из глаз: шар кивает слабее взгляда, поэтому, опустив глаза, видишь свои зубы и челюсть
	local facing = center
	if eye then
		local pitch, yaw = look:ToOrientation()
		facing = CFrame.new(center.Position) * CFrame.fromOrientation(pitch * 0.35, yaw, 0)
	end
	local head = facing * sway * CFrame.new(0, 0, -lunge)
	local hinge, size = model:GetAttribute("Hinge"), model:GetAttribute("Size")
	local upperAt, jawAt = skull:GetAttribute("At"), jaw:GetAttribute("At")
	if not hinge or not size or not upperAt or not jawAt then
		return
	end
	skull.CFrame = head * upperAt
	Gait.eye = facing * (Vector3.new(0, 0.62, -0.86) * size) -- глаза: камеру туда ставит FirstBody
	jaw.CFrame = head * CFrame.new(hinge) * CFrame.Angles(-math.rad(open), 0, 0) * CFrame.new(-hinge) * jawAt
	for _, part in { skull, jaw } do
		part.AssemblyLinearVelocity, part.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	end
	local report = ""
	local needles = { model:FindFirstChild("NeedleR") :: BasePart, model:FindFirstChild("NeedleL") :: BasePart }
	seek(center, needles)
	for side, hand in hands do
		local needle = model:FindFirstChild("Needle" .. side) :: BasePart
		local swing = hand.swing or Vector2.zero
		hand.now = hand.now:Lerp(hand.goal + Vector3.new(swing.X * SIDE, -swing.Y * HIGH, 0), math.min(delta * 18, 1))
		local turn = hand.turn + swing * 0.8
		turn = if turn.Magnitude > 1.2 then turn.Unit * 1.2 else turn
		hand.long += (hand.out - hand.long) * math.min(delta * 18, 1)
		local spot = hand.now + Vector3.new(0, math.sin(clock * 1.9 + hand.sign) * 0.15, 0)
		local base = center * Vector3.new(spot.X, spot.Y, -spot.Z)
		-- Прямо: иглы чуть сходятся впереди, как руки. Джойстик угла отклоняет их от этого направления
		local straight = Vector3.new(spot.X * 0.6 - spot.X, spot.Y * 0.9 - spot.Y, -70 + spot.Z).Unit
		local goal = center.Rotation * CFrame.Angles(-turn.Y * BEND, 0, 0) * CFrame.Angles(0, -turn.X * BEND, 0) * straight
		local busy = false
		for _, body in (if assist and target then bodies() else {}) :: { Model } do
			busy = busy or stuckOn(body, needle)
		end
		local mark = if assist and not busy and not hand.swing and target and target.Parent then trunk(target) else nil
		if mark ~= hand.mark then -- наводка перелетает на другую цель: сам этот перелёт никого не накалывает
			hand.mark, hand.calm = mark, math.max(hand.calm, clock + 0.35)
		end
		if mark and (mark.Position - base).Magnitude > 3 then
			goal = (mark.Position - base).Unit
		end
		-- Направление храним относительно головы, чтобы при повороте камеры игла не отставала
		hand.face = (hand.face or straight):Lerp(center:VectorToObjectSpace(goal), math.min(delta * 14, 1)).Unit
		local forward = center:VectorToWorldSpace(hand.face)
		base += forward * hand.long * OUT
		local thrust, back = hand.stab, false
		if thrust then
			local passed = clock - thrust.start
			local part = thrust.part
			if passed < 0.2 and part and part.Parent then
				thrust.way = part.Position - base
			end
			local distance = if thrust.way then thrust.way.Magnitude else LENGTH + 20
			local far = math.clamp(distance + 4 - LENGTH, -LENGTH, 50) -- остриё выходит с другой стороны тела
			local pull = math.min(distance - LENGTH - 4, -2) -- замах: остриё не дальше тела
			local turned = math.clamp(passed / 0.08, 0, 1) * (1 - smooth((passed - 0.28) / 0.26))
			if thrust.way then
				forward = forward:Lerp(thrust.way.Unit, turned).Unit
			end
			back = passed < 0.1
			local shift = if back then pull * passed / 0.1
				elseif passed < 0.2 then pull + (far - pull) * (passed - 0.1) / 0.1
				elseif passed < 0.28 then far
				else far * (1 - smooth((passed - 0.28) / 0.26))
			base += forward * shift
			if passed > 0.54 then
				hand.stab = nil
			end
		end
		local right = forward:Cross(Vector3.yAxis)
		right = if right.Magnitude > 0.05 then right.Unit else look.RightVector
		local place = CFrame.fromMatrix(base + forward * LENGTH / 2, right, forward)
		if munch and munch.side == side then -- несёт наколотого в рот
			for _, body in bodies() do
				if stuckOn(body, needle) then
					local grip = needle.CFrame:ToObjectSpace((body :: any).HumanoidRootPart.CFrame)
					local way = center.Rotation * Vector3.new(-hand.sign * 0.85, 0, -0.5)
					local side2 = way:Cross(center.UpVector).Unit
					local held = CFrame.fromMatrix(Vector3.zero, side2, way.Unit)
					local mouth = head * (Vector3.new(0, -0.35, -0.9) * size + Vector3.new(0, -1.5, -3.4 + 2.6 * smooth((since - 0.45) / 0.4)))
					place = place:Lerp(held + (mouth - held * grip.Position), smooth(since / 0.45))
					break
				end
			end
		end
		if not munch then
			smash(hand, needle, place, delta)
		end
		needle.CFrame = place
		needle.AssemblyLinearVelocity, needle.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		local tip = place * Vector3.new(0, LENGTH / 2, 0)
		local speed = if hand.tip then (tip - hand.tip).Magnitude / math.max(delta, 1 / 240) else 0
		if not munch and not back then
			touch(hand, needle, tip, speed)
			if hand.swing and speed > 70 and clock - hand.whoosh > 0.45 then
				hand.whoosh = clock
				send("swing", side)
			end
		end
		hand.tip, hand.way = tip, place.UpVector
		local miss = "-"
		if mark then
			miss = tostring((mark.Position - base):Cross(forward).Magnitude // 0.1 / 10)
		end
		report ..= ` {side} {hand.now.X // 0.1 / 10},{hand.now.Y // 0.1 / 10} выдвинута {hand.long * OUT // 1} отклон {math.round(math.deg(math.acos(math.clamp(hand.face:Dot(straight), -1, 1))))} мимо {miss}`
	end
	Gait.vr = `рука{report} укол {seen}{if eye then " из глаз" else ""} камера {(camera.CFrame.Position - camera.Focus.Position).Magnitude // 1} скорость {root.AssemblyLinearVelocity.Magnitude // 1} рот {open // 1}`
end)
