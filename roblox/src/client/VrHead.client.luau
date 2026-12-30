-- Монстр «Голова VR» на устройстве того, кто в неё превратился. Четыре джойстика: полёт (куда смотрит камера и вбок),
-- камера и две руки-иглы. Рука остаётся там, где её оставили, как в VR; за краем круга она вытягивается вперёд; касание - укол.
-- Кнопки, урон и детали: live/head.luau. Сервер отдал этому устройству владение деталями, поэтому движение видят все.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any -- показания для Report

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local LENGTH = 15 -- длина иглы
local SIDE, HIGH, NEAR, DEEP = 17, 16, 7, 26 -- докуда достаёт рука: вбок, вверх и вниз, обычная и полная длина вперёд
local STRETCH = 60 -- сколько пикселей за краем джойстика вытягивают руку полностью
local SPEED, TURN_SPEED, BODY = 44, 2.4, 4.7 -- полёт, поворот камеры (радиан в секунду), радиус головы для столкновений
local FAST = 26 -- с какой скоростью остриё (студов в секунду) протыкает; медленнее только касается
local ASSIST = math.cos(math.rad(13)) -- укол по касанию доводится до части тела не дальше этого от линии иглы

type Hand = { side: string, sign: number, goal: Vector3, now: Vector3, stab: any, tip: Vector3?, last: { [Instance]: number }, raw: Vector2, way: Vector3? }
local function newHand(side: string, sign: number): Hand
	return { side = side, sign = sign, goal = Vector3.new(8 * sign, -2, NEAR), now = Vector3.new(5 * sign, -4, 2), stab = nil, tip = nil, last = {}, raw = Vector2.new(8 * sign / SIDE, 2 / HIGH) }
end
local hands: { [string]: Hand } = {}
local current: Model? = nil
local seen = ""

-- raw: отклонение ручки, 1 - край круга; дальше края рука вытягивается вперёд
local function aim(hand: Hand, raw: Vector2, radius: number)
	hand.raw = raw
	local far = raw.Magnitude
	local flat = if far > 1 then raw / far else raw
	hand.goal = Vector3.new(flat.X * SIDE, -flat.Y * HIGH, NEAR + math.clamp((far - 1) * radius / STRETCH, 0, 1) * (DEEP - NEAR))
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

-- Укол по касанию: рука быстро идёт вперёд и возвращается. Если рядом с линией иглы чьё-то тело, игла доводится до него
local function stab(hand: Hand)
	if hand.stab then
		return
	end
	local model = current
	local needle = model and model:FindFirstChild("Needle" .. hand.side) :: BasePart?
	if not needle then
		return
	end
	local base, forward = needle.CFrame * Vector3.new(0, -LENGTH / 2, 0), needle.CFrame.UpVector
	local best, score = nil, ASSIST
	for _, body in bodies() do
		if not stuckOn(body, needle) then
			for _, part in body:GetChildren() do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 1 then
					local way = part.Position - base
					local match = forward:Dot(way.Unit)
					if way.Magnitude < LENGTH + 40 and match > score then
						best, score = part, match
					end
				end
			end
		end
	end
	hand.stab = { start = os.clock(), part = best }
	send("swing", hand.side)
end

local function watch(item: Instance)
	local kind = item.Name:match("^Stick(%a+)$")
	if not item:IsA("GuiButton") or not kind or not item:FindFirstAncestor("HeadPanel") then
		return
	end
	local stick = item :: GuiButton
	local finger: InputObject? = nil
	local from, moved, began = Vector2.zero, 0, 0
	local function put(place: Vector2)
		local hand = hands[kind :: string]
		local radius = stick.AbsoluteSize.X / 2
		if hand then
			hand.raw += (place - from) / radius -- ручку ведёт движение пальца, поэтому рука не прыгает к месту касания
			if hand.raw.Magnitude > 1 + STRETCH / radius then
				hand.raw = hand.raw.Unit * (1 + STRETCH / radius)
			end
			aim(hand, hand.raw, radius)
		else
			local way = (place - (stick.AbsolutePosition + stick.AbsoluteSize / 2)) / radius
			sticks[kind :: string] = if way.Magnitude > 1 then way.Unit else way
		end
		moved += (place - from).Magnitude
		from = place
	end
	stick.InputBegan:Connect(function(input)
		if not finger and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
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
		local hand = hands[kind :: string]
		if hand then
			if hand.raw.Magnitude > 1 then
				aim(hand, hand.raw.Unit, 1) -- отпустили за краем: рука втягивается обратно
			end
			if moved < 9 and os.clock() - began < 0.3 then
				stab(hand)
			end
		else
			sticks[kind :: string] = Vector2.zero
		end
	end)
	local knob = stick:WaitForChild("Knob") :: Frame
	local drawn = RunService.RenderStepped:Connect(function()
		local hand = hands[kind :: string]
		local raw = if hand then hand.raw else sticks[kind :: string]
		raw = if raw.Magnitude > 1 then raw.Unit else raw
		knob.Position = UDim2.fromScale(0.5 + raw.X * 0.5, 0.5 + raw.Y * 0.5)
	end)
	stick.Destroying:Once(function()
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
	if speed < FAST or not hand.tip then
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
	for back = 0, 9, 1.5 do -- взмах вбок: протыкает вся передняя часть иглы, а не только кончик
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
	hand.last[body] = os.clock()
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart
	seen = `{hand.side} {part.Name} скорость {speed // 1}`
	send("hit", hand.side, body, part.Name, needle.CFrame:ToObjectSpace(root.CFrame))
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
	seen, munch, ordered = "", nil, nil
	sticks.Fly, sticks.Look = Vector2.zero, Vector2.zero
	task.spawn(walking, false)
	task.spawn(zoom, 27)
	model:GetAttributeChangedSignal("Bite"):Connect(function()
		local ok, data = pcall(HttpService.JSONDecode, HttpService, model:GetAttribute("Bite") :: string)
		if ok then
			munch = { start = os.clock(), side = data.side }
		end
	end)
	-- Приказ с сервера (проверки): { side, x, y, stab } или { fly = {x, y}, look = {x, y}, seconds }
	model:GetAttributeChangedSignal("Order"):Connect(function()
		local ok, order = pcall(HttpService.JSONDecode, HttpService, model:GetAttribute("Order") :: string)
		if not ok then
			return
		end
		local hand = hands[order.side]
		if hand then
			if order.x then
				aim(hand, Vector2.new(order.x, order.y), 52)
			end
			if order.stab then
				stab(hand)
			end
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

local solid = RaycastParams.new()
solid.RespectCanCollide = true
local pace = Vector3.zero
-- Полёт в любую сторону; в землю и стены голова не входит, а скользит вдоль них
local function fly(root: BasePart, camera: Camera, delta: number)
	local motor = root:FindFirstChild("HeadFly") :: LinearVelocity?
	if not motor then
		return
	end
	local way = sticks.Fly
	local goal = (camera.CFrame.RightVector * way.X - camera.CFrame.LookVector * way.Y) * SPEED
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
			current, hands, Gait.vr, ordered, pace = nil, {}, nil, nil, Vector3.zero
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
	local head = center * sway * CFrame.new(0, 0, -lunge)
	local hinge, size = model:GetAttribute("Hinge"), model:GetAttribute("Size")
	local upperAt, jawAt = skull:GetAttribute("At"), jaw:GetAttribute("At")
	if not hinge or not size or not upperAt or not jawAt then
		return
	end
	skull.CFrame = head * upperAt
	jaw.CFrame = head * CFrame.new(hinge) * CFrame.Angles(-math.rad(open), 0, 0) * CFrame.new(-hinge) * jawAt
	for _, part in { skull, jaw } do
		part.AssemblyLinearVelocity, part.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	end
	local report = ""
	for side, hand in hands do
		local needle = model:FindFirstChild("Needle" .. side) :: BasePart
		hand.now = hand.now:Lerp(hand.goal, math.min(delta * 18, 1))
		local spot = hand.now + Vector3.new(0, math.sin(clock * 1.9 + hand.sign) * 0.15, 0)
		local base = center * Vector3.new(spot.X, spot.Y, -spot.Z)
		-- Иглы чуть сходятся впереди, как руки
		local forward = (center * Vector3.new(spot.X * 0.6, spot.Y * 0.9, -70) - base).Unit
		local thrust = hand.stab
		if thrust then
			local passed = clock - thrust.start
			local share = if passed < 0.1 then passed / 0.1 elseif passed < 0.17 then 1 else 1 - smooth((passed - 0.17) / 0.26)
			local far = 16
			local part = thrust.part
			if passed < 0.17 and part and part.Parent then
				thrust.way = part.Position - base
			end
			if thrust.way then
				forward = forward:Lerp(thrust.way.Unit, math.min(share * 3, 1)).Unit
				far = math.clamp(thrust.way.Magnitude + 4 - LENGTH, 4, 42)
			end
			base += forward * far * share
			if passed > 0.43 then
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
		needle.CFrame = place
		needle.AssemblyLinearVelocity, needle.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		local tip = place * Vector3.new(0, LENGTH / 2, 0)
		local speed = if hand.tip then (tip - hand.tip).Magnitude / math.max(delta, 1 / 240) else 0
		if not munch then
			touch(hand, needle, tip, speed)
		end
		hand.tip, hand.way = tip, place.UpVector
		report ..= ` {side} {hand.now.X // 0.1 / 10},{hand.now.Y // 0.1 / 10},{hand.now.Z // 0.1 / 10}`
	end
	Gait.vr = `рука{report} укол {seen}{if eye then " из глаз" else ""} камера {(camera.CFrame.Position - camera.Focus.Position).Magnitude // 1} скорость {root.AssemblyLinearVelocity.Magnitude // 1} рот {open // 1}`
end)
-- Из глаз свою голову не видно, а иглы видно
RunService:BindToRenderStep("VrHands", Enum.RenderPriority.Last.Value, function()
	local character = player.Character
	if current and character and not character:GetAttribute("Invisible") then
		for _, name in { "NeedleR", "NeedleL" } do
			local needle = current:FindFirstChild(name)
			if needle then
				(needle :: BasePart).LocalTransparencyModifier = 0
			end
		end
	end
end)
