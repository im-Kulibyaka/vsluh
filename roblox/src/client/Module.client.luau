--!nonstrict
-- Organator из чужого модуля (метка LeapRig). Модуль двигает кости через CFrame на сервере; здесь поверх них через
-- Transform кладётся своё движение: шаг и бег по скорости, дыхание, прыжок, приземление и позы ударов.
--   Pose на персонаже: JSON { angles = { Роль = {x, y, z, доля задержки} }, seconds, style } - поза поверх движения.
-- Кнопка с ObjectValue Relay и атрибутом Send (JSON), пока её держат, отправляет эти данные в RemoteEvent модуля.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local Leap = require(script.Parent:WaitForChild("Leap")) :: any
local Skeleton = require(script.Parent:WaitForChild("Skeleton")) :: any
local Reach = require(script.Parent:WaitForChild("Reach")) :: any

-- Рука, которой колет: плечо, локоть, кисть. У автора Arm.L стоит справа
local ARMS = { R = { "Arm.L.002", "Arm.L.003", "Arm.L.004" }, L = { "Arm.R.002", "Arm.R.003", "Arm.R.004" } }
local CLAW, SPIKE = 17, 15 -- от кисти до острия и длина самого шипа

local FAST = 46 -- скорость полного бега
local rigs = {}

local function build(model)
	local poses, list, bones = model:FindFirstChild("InitialPoses"), {}, {}
	if not poses then
		return nil
	end
	for _, item in model:GetDescendants() do
		local rest = item:IsA("Bone") and poses:FindFirstChild(item.Name .. "_Initial")
		if rest then
			bones[item.Name] = item
			table.insert(list, { name = item.Name, parent = if item.Parent:IsA("Bone") then item.Parent.Name else nil, rest = rest.Value })
		end
	end
	if #list < 19 then -- ещё не всё загрузилось
		return nil
	end
	return {
		scale = model:GetScale(), body = Skeleton.build(list, model:GetScale()), bones = bones,
		leap = Leap.new(), phase = 0, moving = 0, pace = 0, turn = 0, heading = nil, drop = 0,
		pose = {}, start = 0, seconds = 0.2, style = Enum.EasingStyle.Sine, text = nil,
	}
end

-- Поза удара: у каждой роли свой угол и вес, новая поза начинается с того, что видно сейчас
local function readPose(rig, model)
	local text = model:GetAttribute("Pose")
	if text == rig.text then
		return
	end
	rig.text = text
	local ok, settings = pcall(HttpService.JSONDecode, HttpService, text or "{}")
	settings = if ok and type(settings) == "table" then settings else {}
	local angles = settings.angles or {}
	for role in angles do
		rig.pose[role] = rig.pose[role] or { now = { 0, 0, 0 }, weight = 0 }
	end
	for role, item in rig.pose do
		local goal = angles[role]
		item.from, item.fromWeight = table.clone(item.now), item.weight
		if goal and item.weight < 0.01 then
			item.from = { goal[1], goal[2], goal[3] }
		end
		item.goal, item.goalWeight = goal or item.from, if goal then 1 else 0
		item.delay = goal and goal[4] or 0
	end
	rig.start, rig.seconds = os.clock(), math.max(settings.seconds or 0.2, 0.01)
	local known, style = pcall(function()
		return (Enum.EasingStyle :: any)[settings.style or "Sine"]
	end)
	rig.style = if known then style else Enum.EasingStyle.Sine
end

local function applyPose(rig, angles)
	local passed = (os.clock() - rig.start) / rig.seconds
	for role, item in rig.pose do
		local share = math.clamp((passed - item.delay) / (1 - item.delay), 0, 1)
		share = TweenService:GetValue(share, rig.style, Enum.EasingDirection.InOut)
		item.weight = item.fromWeight + (item.goalWeight - item.fromWeight) * share
		local base = angles[role] or { 0, 0, 0 }
		local result = {}
		for axis = 1, 3 do
			item.now[axis] = item.from[axis] + (item.goal[axis] - item.from[axis]) * share
			result[axis] = base[axis] + (item.now[axis] - base[axis]) * item.weight
		end
		angles[role] = result
	end
end

local function animate(rig, model, root, humanoid, delta)
	local soft = 1 - math.exp(-delta * 8)
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector2.new(velocity.X, velocity.Z).Magnitude
	Leap.update(rig.leap, root, humanoid.HipHeight + root.Size.Y / 2, model, delta)
	rig.moving += (math.clamp(speed / 5, 0, 1) - rig.moving) * soft
	rig.pace += (math.clamp(speed / FAST, 0, 1) - rig.pace) * soft
	local _, heading = root.CFrame:ToOrientation()
	local spin = ((heading - (rig.heading or heading) + math.pi) % (2 * math.pi) - math.pi) / math.max(delta, 1 / 240)
	rig.heading = heading
	rig.turn += (math.clamp(spin / 4, -1, 1) - rig.turn) * soft
	-- Длина шага берётся из размаха ног, чтобы ступни не скользили
	local leg = 14 * rig.scale
	local step = 2 * leg * math.sin(math.rad(13 + 25 * rig.pace))
	rig.phase = (rig.phase + math.pi * speed / step * delta * (1 - rig.leap.air)) % (2 * math.pi)

	local angles = Gait.mix(Gait.idle(os.clock()), Gait.run(rig.phase, rig.pace, rig.turn), rig.moving)
	angles = Gait.mix(angles, Gait.air(rig.leap.rise, os.clock()), rig.leap.air)
	Gait.add(angles, Gait.crouch(rig.leap.land * (1 - rig.leap.air)))
	readPose(rig, model)
	applyPose(rig, angles)

	local world, lift = Skeleton.solve(rig.body, angles)
	-- В воздухе ступни не прижимаем к земле
	rig.drop += (lift * (1 - rig.leap.air) - rig.drop) * (1 - math.exp(-delta * 25))
	local up = Vector3.new(0, rig.drop, 0)
	local stand = Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	local report = ""
	for side, aim in Reach.update(rig, model, root) do
		local names = ARMS[side]
		if aim.on > 0.001 and aim.last then
			local shoulder, goal = world[names[1]].Position, aim.last + stand - up
			local upper, lower = rig.body.offset[names[2]].Magnitude, rig.body.offset[names[3]].Magnitude
			local elbow, wrist, way = Reach.solve(shoulder, goal, upper, lower, CLAW, aim.over, if side == "R" then 1 else -1)
			local place = shoulder
			for index, along in { (elbow - shoulder).Unit, (wrist - elbow).Unit, way } do
				local old = world[names[index]].Rotation
				local now = old:Lerp(Reach.between(old.YVector, along) * old, aim.on)
				world[names[index]] = now + place
				place += now.YVector * (if index == 1 then upper else lower)
			end
			report ..= Reach.report(side, aim.on, world[names[3]], CLAW, goal)
		end
		report ..= ` кончик {side} {(world[names[3]] * CFrame.new(0, CLAW, 0)).Position.Y // 0.1 / 10}`
		-- Шипы на кистях, видны только на устройствах
		rig.spikes = rig.spikes or {}
		rig.spikes[side] = rig.spikes[side] or Reach.part(rig, model, root, "Spike", Reach.DARK, Reach.cone(0.24, SPIKE))
		rig.spikes[side].Transform = CFrame.new(up - stand) * world[names[3]] * CFrame.new(0, CLAW - SPIKE / 2, 0)
	end
	for name, bone in rig.bones do
		local parent = rig.body.parent[name]
		local place = if parent then world[parent]:Inverse() * world[name] else world[name] + up
		bone.Transform = bone.CFrame:Inverse() * place
	end
	if model == (Players.LocalPlayer.Character :: any) then
		Gait.info = `organator скорость {speed // 1} бег {rig.pace // 0.01 / 100} воздух {rig.leap.air // 0.01 / 100} касание {rig.leap.land // 0.01 / 100} взлёт {rig.leap.rise // 0.01 / 100} опора {rig.drop // 0.1 / 10} кадр {math.round(1 / math.max(delta, 0.001))}{report}`
	end
end

RunService.Stepped:Connect(function(_, delta)
	for model in rigs do
		if not model:IsDescendantOf(workspace) then
			rigs[model] = nil
		end
	end
	for _, model in CollectionService:GetTagged("LeapRig") do
		local root, humanoid = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 or not model:IsDescendantOf(workspace) then
			continue
		end
		local rig = rigs[model]
		if not rig or math.abs(rig.scale - model:GetScale()) > 0.001 then
			for _, joint in rig and rig.spikes or {} do
				joint.Parent:Destroy()
			end
			rig = build(model)
			rigs[model] = rig
		end
		if rig then
			animate(rig, model, root, humanoid, delta)
		end
	end
end)

local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
local function watch(button)
	if not button:IsA("GuiButton") or not button:GetAttribute("Live") then
		return
	end
	-- Атрибут Once (JSON с полем data) отправляет одну команду без нажатия: так сервер запускает способность модуля
	button:GetAttributeChangedSignal("Once"):Connect(function()
		local relay, text = button:FindFirstChild("Relay"), button:GetAttribute("Once")
		if relay and relay.Value and type(text) == "string" then
			relay.Value:FireServer(HttpService:JSONDecode(text).data)
		end
	end)
	local finger
	button.InputBegan:Connect(function(input)
		if finger or (input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1) then
			return
		end
		finger = input
		while finger == input and button:IsDescendantOf(gui) do
			local relay, text = button:FindFirstChild("Relay"), button:GetAttribute("Send")
			local remote = relay and relay.Value
			if not remote or type(text) ~= "string" then
				break
			end
			remote:FireServer(HttpService:JSONDecode(text))
			task.wait(0.05)
		end
		finger = nil
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == finger then
			finger = nil
		end
	end)
end
gui.DescendantAdded:Connect(watch)
for _, item in gui:GetDescendants() do
	watch(item)
end
