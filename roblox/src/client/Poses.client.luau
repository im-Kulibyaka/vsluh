-- Движение тела каждый кадр на устройстве игрока. Сервер задаёт только данные в атрибутах персонажа:
--   Pose: JSON { angles = { Сустав = {x, y, z} }, seconds, style } — перейти в позу (углы в градусах);
--   BodyMotion: true — двигать всё тело по расчёту Gait вместо обычных анимаций; поза тогда заменяет
--     движение перечисленных суставов. Без BodyMotion поза складывается с обычными анимациями;
--   StepSound: звук шага.
local Debris = game:GetService("Debris")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any

type Joint = {
	motor: any, raw: CFrame, written: CFrame?,
	from: CFrame, to: CFrame, now: CFrame, fromAmount: number, toAmount: number, amount: number,
}
type Body = {
	joints: { [string]: Joint }, text: string?, started: number, seconds: number, style: Enum.EasingStyle,
	speed: number, moving: number, turn: number, yaw: number, phase: number, air: number, rise: number,
	fall: number, land: number, lift: number, twitch: CFrame, twitchGoal: CFrame, twitchAt: number,
}
local bodies: { [Model]: Body } = {}
local LEGS = { LeftHip = true, LeftKnee = true, LeftAnkle = true, RightHip = true, RightKnee = true, RightAnkle = true, Root = true }

local function turnBy(angle: { any }): CFrame
	return CFrame.Angles(math.rad(tonumber(angle[1]) or 0), math.rad(tonumber(angle[2]) or 0), math.rad(tonumber(angle[3]) or 0))
end

local function collect(character: Model, body: Body)
	for name, joint in body.joints do
		if not joint.motor:IsDescendantOf(character) then
			body.joints[name] = nil
		end
	end
	for _, item in character:GetDescendants() do
		if (item:IsA("Motor6D") or item:IsA("AnimationConstraint")) and not body.joints[item.Name] then
			local zero = CFrame.identity
			body.joints[item.Name] = {
				motor = item, raw = zero, written = nil, from = zero, to = zero, now = zero,
				fromAmount = 0, toAmount = 0, amount = 0,
			}
		end
	end
end

local function readPose(character: Model, body: Body, text: string)
	body.text = text
	local ok, data = pcall(HttpService.JSONDecode, HttpService, text)
	if not ok or type(data) ~= "table" or type(data.angles) ~= "table" then
		return
	end
	collect(character, body)
	body.started = os.clock()
	body.seconds = math.clamp(tonumber(data.seconds) or 0.3, 0.01, 10)
	local found, style = pcall(function()
		return (Enum.EasingStyle :: any)[data.style or "Sine"]
	end)
	body.style = if found then style else Enum.EasingStyle.Sine
	for name, joint in body.joints do
		local angle = data.angles[name]
		joint.from, joint.fromAmount = joint.now, joint.amount
		if type(angle) == "table" then
			joint.to, joint.toAmount = turnBy(angle), 1
			if joint.amount < 0.05 then
				joint.from = joint.to -- из обычного движения поза плавно проступает
			end
		else
			joint.to, joint.toAmount = joint.now, 0
		end
	end
end

local function step(character: Model, root: BasePart, volume: number)
	local id = character:GetAttribute("StepSound")
	if type(id) ~= "string" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.PlaybackSpeed = 0.82 + math.random() * 0.14
	sound.RollOffMaxDistance = 200
	sound.Parent = root
	sound:Play()
	Debris:AddItem(sound, 0.9) -- в записи несколько шагов, нужен один
end

-- Насколько поднять или опустить таз, чтобы нижняя ступня стояла точно на земле.
local function footing(body: Body, pose: { [string]: CFrame }, character: Model, floor: number): number
	local joints = body.joints
	local rootJoint = joints.Root
	if not rootJoint or not rootJoint.motor:IsA("Motor6D") then
		return 0
	end
	local lowest = math.huge
	local hips = rootJoint.motor.C0 * pose.Root * rootJoint.motor.C1:Inverse()
	for _, side in { "Left", "Right" } do
		local at = hips
		for _, name in { "Hip", "Knee", "Ankle" } do
			local joint = joints[side .. name]
			if not joint or not joint.motor:IsA("Motor6D") then
				return 0
			end
			at = at * joint.motor.C0 * pose[side .. name] * joint.motor.C1:Inverse()
		end
		local foot = character:FindFirstChild(side .. "Foot") :: BasePart?
		if foot then
			local half = foot.Size / 2
			for _, z in { -half.Z, half.Z } do
				lowest = math.min(lowest, (at * Vector3.new(0, -half.Y, z)).Y)
			end
		end
	end
	return if lowest == math.huge then 0 else floor - lowest
end

local function advance(character: Model, root: BasePart, humanoid: Humanoid, body: Body, delta: number)
	local now = os.clock()
	local size = root.Size.Y / 6.4 -- 1 для полного роста монстра
	local velocity = root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local forward = if flat:Dot(root.CFrame.LookVector) < -0.3 * flat.Magnitude then -1 else 1
	local soft = 1 - math.exp(-delta * 7)
	body.speed += (math.clamp((flat.Magnitude - 10) / math.max(humanoid.WalkSpeed - 10, 1), 0, 1) - body.speed) * soft
	body.moving += (math.clamp(flat.Magnitude / 6, 0, 1) - body.moving) * (1 - math.exp(-delta * 9))
	local _, yaw = root.CFrame:ToOrientation()
	local change = (yaw - body.yaw + math.pi) % (2 * math.pi) - math.pi
	body.yaw = yaw
	body.turn += (math.clamp(change / math.max(delta, 0.001) / 5, -1, 1) - body.turn) * soft

	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	local stand = humanoid.HipHeight + root.Size.Y / 2
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -stand - 2.2 * size, 0), params)
	local grounded = hit ~= nil and velocity.Y < 25
	body.air += ((if grounded then 0 else 1) - body.air) * (1 - math.exp(-delta * 12))
	body.rise += (math.clamp(velocity.Y / math.max(humanoid.JumpPower * 0.6, 45), -1, 1) - body.rise) * (1 - math.exp(-delta * 8))
	if not grounded then
		body.fall = math.min(body.fall, velocity.Y)
	elseif body.fall < -12 then
		body.land = math.clamp(-body.fall / 85, 0.3, 1)
		body.fall = 0
		step(character, root, 2.2)
	else
		body.fall = 0
	end
	body.land *= math.exp(-delta * 4.5)

	if grounded and flat.Magnitude > 1 then
		local before = body.phase // math.pi
		body.phase += 2 * math.pi * flat.Magnitude * delta / ((15 + 21 * body.speed) * size) * forward
		if body.phase // math.pi ~= before and body.moving > 0.3 then
			step(character, root, 1.2 + 0.6 * body.speed)
		end
	end

	-- Редкие резкие подёргивания головы, когда стоит
	if now > body.twitchAt then
		if body.twitchGoal == CFrame.identity and body.moving < 0.2 then
			body.twitchGoal = turnBy({ math.random(-6, 12), math.random(-38, 38), math.random(-28, 28) })
			body.twitchAt = now + 0.15 + math.random() * 0.7
		else
			body.twitchGoal = CFrame.identity
			body.twitchAt = now + 2 + math.random() * 4
		end
	end
	body.twitch = body.twitch:Lerp(body.twitchGoal, 1 - math.exp(-delta * 16))

	local angles = Gait.mix(Gait.idle(now), Gait.run(body.phase, body.speed, body.turn), body.moving)
	angles = Gait.mix(angles, (if humanoid.JumpPower > 140 then Gait.pounce(body.rise, now) else Gait.air(body.rise, now)), body.air)
	Gait.add(angles, Gait.crouch(body.land * (1 - body.air)))

	local pose = {}
	for name, joint in body.joints do
		local base = turnBy(angles[name] or { 0, 0, 0 })
		if name == "Neck" then
			base *= body.twitch
		end
		local amount = joint.amount
		if LEGS[name] then
			amount *= 1 - math.max(body.moving, body.air) -- на бегу бьёт только верх тела
		end
		pose[name] = base:Lerp(joint.now, amount)
	end
	if pose.Root then
		local floor = if hit then hit.Position.Y - root.Position.Y else -stand
		local lift = footing(body, pose, character, floor) * (1 - body.air)
		body.lift += (math.clamp(lift, -6 * size, 3 * size) - body.lift) * (1 - math.exp(-delta * 30))
		pose.Root = CFrame.new(0, body.lift, 0) * pose.Root
	end
	if character == (Players.LocalPlayer :: Player).Character then
		Gait.info = `ход {body.moving // 0.01 / 100} бег {body.speed // 0.01 / 100} шаг {body.phase // 0.1 / 10} воздух {body.air // 0.01 / 100} взлёт {body.rise // 0.01 / 100} присед {body.land // 0.01 / 100} таз {body.lift // 0.1 / 10}`
	end
	return pose
end

local function fresh(): Body
	local zero = CFrame.identity
	return {
		joints = {}, text = nil, started = 0, seconds = 1, style = Enum.EasingStyle.Sine,
		speed = 0, moving = 0, turn = 0, yaw = 0, phase = 0, air = 0, rise = 0, fall = 0, land = 0, lift = 0,
		twitch = zero, twitchGoal = zero, twitchAt = os.clock() + 3,
	}
end

-- Stepped идёт после обычных анимаций и до физики: здесь можно заменить или дополнить их.
RunService.Stepped:Connect(function(_, delta)
	for character in bodies do
		if not character.Parent then
			bodies[character] = nil
		end
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then
			continue
		end
		local text = character:GetAttribute("Pose")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if type(text) ~= "string" or not humanoid or not root or humanoid.Health <= 0 then
			bodies[character] = nil
			continue
		end
		local body = bodies[character] or fresh()
		bodies[character] = body
		-- Суставы могли прийти с сервера позже самой позы: тогда читаем её ещё раз.
		if body.text ~= text or (not body.joints.Waist or not body.joints.Waist.motor:IsDescendantOf(character)) then
			readPose(character, body, text)
		end
		local progress = math.clamp((os.clock() - body.started) / body.seconds, 0, 1)
		local alpha = TweenService:GetValue(progress, body.style, Enum.EasingDirection.InOut)
		for _, joint in body.joints do
			joint.now = joint.from:Lerp(joint.to, alpha)
			joint.amount = math.clamp(joint.fromAmount + (joint.toAmount - joint.fromAmount) * alpha, 0, 1)
		end
		local pose = if character:GetAttribute("BodyMotion") then advance(character, root, humanoid, body, delta) else nil
		for name, joint in body.joints do
			if pose then
				joint.motor.Transform = pose[name]
				continue
			end
			local current = joint.motor.Transform
			-- Если анимация в этом кадре сустав не трогала, не накладываем поворот второй раз.
			if not (joint.written and current:FuzzyEq(joint.written, 1e-4)) then
				joint.raw = current
			end
			joint.motor.Transform = CFrame.identity:Lerp(joint.now, joint.amount) * joint.raw
			joint.written = joint.motor.Transform
		end
	end
end)
