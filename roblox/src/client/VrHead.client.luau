-- Монстр «Голова VR» на устройстве того, кто в неё превратился: голова смотрит туда же, куда камера, а иглы-руки
-- водит палец по полям HandL и HandR (кнопки и урон: live/head.luau). Рука остаётся там, где её оставили, как в VR.
-- Сервер отдал этому устройству владение головой и иглами, поэтому их движение видят все.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any -- показания для Report

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local LENGTH = 15 -- длина иглы
local TURN = CFrame.Angles(0, 0, 0) -- поворот модели головы, чтобы лицо смотрело вперёд
local SIDE, HIGH, NEAR, DEEP = 16, 15, 3, 26 -- докуда достаёт рука: вбок, вверх и вниз, ближе всего, дальше всего
local PER_PIXEL = 0.2 -- студов на пиксель
local FAST = 26 -- с какой скоростью остриё (студов в секунду) протыкает; медленнее только касается
local ASSIST = math.cos(math.rad(13)) -- укол по касанию доводится до части тела не дальше этого от линии иглы

type Hand = { side: string, sign: number, goal: Vector3, now: Vector3, stab: any, tip: Vector3?, last: { [Instance]: number } }
local function newHand(side: string, sign: number): Hand
	return { side = side, sign = sign, goal = Vector3.new(7 * sign, -2, 7), now = Vector3.new(5 * sign, -4, 2), stab = nil, tip = nil, last = {} }
end
local hands: { [string]: Hand } = {}
local current: Model? = nil
local seen = ""

local function limit(v: Vector3): Vector3
	return Vector3.new(math.clamp(v.X, -SIDE, SIDE), math.clamp(v.Y, -HIGH, HIGH), math.clamp(v.Z, NEAR, DEEP))
end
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
	local kind, side = item.Name:match("^(%a+)([LR])$")
	if not item:IsA("GuiButton") or kind ~= "Hand" and kind ~= "Deep" or not item:FindFirstAncestor("HeadPanel") then
		return
	end
	local finger: InputObject? = nil
	local from, moved, began = Vector3.zero, 0, 0
	item.InputBegan:Connect(function(input)
		if not finger and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			finger, from, moved, began = input, input.Position, 0, os.clock()
		end
	end)
	local changed = UserInputService.InputChanged:Connect(function(input)
		local hand = hands[side :: string]
		local held = finger
		if not held or not hand then
			return
		end
		if input == held or held.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement then
			local step = input.Position - from
			from = input.Position
			moved += step.Magnitude
			hand.goal = limit(hand.goal + (if kind == "Hand" then Vector3.new(step.X, -step.Y, 0) else Vector3.new(0, 0, -step.Y)) * PER_PIXEL)
		end
	end)
	local ended = UserInputService.InputEnded:Connect(function(input)
		if input == finger then
			finger = nil
			local hand = hands[side :: string]
			if hand and kind == "Hand" and moved < 9 and os.clock() - began < 0.3 then
				stab(hand)
			end
		end
	end)
	item.Destroying:Once(function()
		changed:Disconnect()
		ended:Disconnect()
	end)
end
gui.DescendantAdded:Connect(watch)
for _, item in gui:GetDescendants() do
	watch(item)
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
local function start(model: Model)
	current = model
	hands = { R = newHand("R", 1), L = newHand("L", -1) }
	seen = ""
	-- Приказ с сервера (проверки): { side, x, y, z, stab }
	model:GetAttributeChangedSignal("Order"):Connect(function()
		local ok, order = pcall(HttpService.JSONDecode, HttpService, model:GetAttribute("Order") :: string)
		local hand = ok and hands[order.side]
		if hand then
			if order.x then
				hand.goal = limit(Vector3.new(order.x, order.y, order.z))
			end
			if order.stab then
				stab(hand)
			end
		end
	end)
	local camera = workspace.CurrentCamera
	if camera then
		look = camera.CFrame.Rotation
	end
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
			current, hands, Gait.vr = nil, {}, nil
			local humanoid = humanoidOf()
			if humanoid then
				humanoid.CameraOffset = Vector3.zero
			end
		end
		return
	end
	local skull = model:FindFirstChild("Skull") :: BasePart?
	if not skull or not model:FindFirstChild("NeedleR") or not model:FindFirstChild("NeedleL") then
		return
	end
	if current ~= model then
		start(model)
	end
	local humanoid = humanoidOf()
	local eye = (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1.5 -- камера приближена до упора: вид из глаз
	if humanoid then -- со стороны камера смотрит поверх головы
		humanoid.CameraOffset = humanoid.CameraOffset:Lerp(if eye then Vector3.zero else Vector3.new(0, 6.5, 0), math.min(delta * 8, 1))
	end
	local clock = os.clock()
	local bob = Vector3.new(math.sin(clock * 0.9) * 0.3, math.sin(clock * 1.7) * 0.6, 0)
	look = look:Lerp(camera.CFrame.Rotation, math.min(delta * 16, 1))
	local center = CFrame.new(root.Position + bob) * look
	local sway = CFrame.Angles(math.sin(clock * 1.1) * 0.04, 0, math.sin(clock * 0.8) * 0.05)
	skull.CFrame = center * sway * TURN
	skull.AssemblyLinearVelocity, skull.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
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
			local since = clock - thrust.start
			local share = if since < 0.1 then since / 0.1 elseif since < 0.17 then 1 else 1 - smooth((since - 0.17) / 0.26)
			local far = 16
			local part = thrust.part
			if since < 0.17 and part and part.Parent then
				thrust.way = part.Position - base
			end
			if thrust.way then
				forward = forward:Lerp(thrust.way.Unit, math.min(share * 3, 1)).Unit
				far = math.clamp(thrust.way.Magnitude + 4 - LENGTH, 4, 42)
			end
			base += forward * far * share
			if since > 0.43 then
				hand.stab = nil
			end
		end
		local right = forward:Cross(Vector3.yAxis)
		right = if right.Magnitude > 0.05 then right.Unit else look.RightVector
		needle.CFrame = CFrame.fromMatrix(base + forward * LENGTH / 2, right, forward)
		needle.AssemblyLinearVelocity, needle.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		local tip = base + forward * LENGTH
		local speed = if hand.tip then (tip - hand.tip).Magnitude / math.max(delta, 1 / 240) else 0
		touch(hand, needle, tip, speed)
		hand.tip = tip
		report ..= ` {side} {hand.now.X // 0.1 / 10},{hand.now.Y // 0.1 / 10},{hand.now.Z // 0.1 / 10}`
	end
	Gait.vr = `рука{report} укол {seen}{if eye then " из глаз" else ""}`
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
