-- Плавные позы поверх обычных анимаций, каждый кадр на устройстве игрока.
-- Сервер задаёт только данные в атрибутах персонажа:
--   Pose: JSON { angles = { Сустав = {x, y, z} }, seconds, style } — перейти в позу (углы в градусах);
--   BodyMotion: число 0..2 — живость тела: наклон при беге, махи рук, крен в повороте, дыхание.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

type Joint = { motor: any, raw: CFrame, written: CFrame?, from: CFrame, to: CFrame, now: CFrame }
type Body = {
	joints: { [string]: Joint }, text: string?, started: number, seconds: number, style: Enum.EasingStyle,
	speed: number, turn: number, stride: number, yaw: number, land: number, fall: number,
	twitch: CFrame, twitchGoal: CFrame, twitchAt: number,
}
local bodies: { [Model]: Body } = {}

local function angles(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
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
			body.joints[item.Name] = { motor = item, raw = zero, written = nil, from = zero, to = zero, now = zero }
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
		joint.from = joint.now
		joint.to = if type(angle) == "table"
			then angles(tonumber(angle[1]) or 0, tonumber(angle[2]) or 0, tonumber(angle[3]) or 0)
			else CFrame.identity
	end
end

-- Добавка от движения тела: { сустав = поворот }
local function motion(character: Model, body: Body, strength: number, delta: number): { [string]: CFrame }
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local left = character:FindFirstChild("LeftFoot") :: BasePart?
	local right = character:FindFirstChild("RightFoot") :: BasePart?
	if not (root and humanoid and left and right) then
		return {}
	end
	local now = os.clock()
	local velocity = root.AssemblyLinearVelocity
	local soft = 1 - math.exp(-delta * 7)
	local flat = Vector3.new(velocity.X, 0, velocity.Z).Magnitude / math.max(humanoid.WalkSpeed, 1)
	body.speed += (math.clamp(flat, 0, 1.2) - body.speed) * soft
	local _, yaw = root.CFrame:ToOrientation()
	local change = (yaw - body.yaw + math.pi) % (2 * math.pi) - math.pi
	body.yaw = yaw
	body.turn += (math.clamp(change / math.max(delta, 0.001) / 5, -1, 1) - body.turn) * soft
	-- Какая нога впереди: левая +1, правая -1
	local apart = -(root.CFrame:VectorToObjectSpace(left.Position - right.Position)).Z / math.max(root.Size.Y * 2, 1)
	body.stride += (math.clamp(apart, -1, 1) - body.stride) * (1 - math.exp(-delta * 14))
	-- Приседание корпуса после падения
	if humanoid.FloorMaterial == Enum.Material.Air then
		body.fall = math.min(body.fall, velocity.Y)
	elseif body.fall < 0 then
		body.land = math.clamp(-body.fall / 90, 0, 1)
		body.fall = 0
	end
	body.land *= math.exp(-delta * 4)
	-- Редкие резкие подёргивания головы, когда стоит
	if now > body.twitchAt then
		if body.twitchGoal == CFrame.identity and body.speed < 0.2 then
			body.twitchGoal = angles(math.random(-6, 12), math.random(-38, 38), math.random(-28, 28))
			body.twitchAt = now + 0.15 + math.random() * 0.7
		else
			body.twitchGoal = CFrame.identity
			body.twitchAt = now + 2 + math.random() * 4
		end
	end
	body.twitch = body.twitch:Lerp(body.twitchGoal, 1 - math.exp(-delta * 16))

	local s, t, d, k = body.speed, body.turn, body.stride, strength
	local calm = 1 - math.min(s, 1)
	local breath = math.sin(now * 1.7) * (0.35 + 0.65 * calm)
	return {
		Waist = angles((-20 * s - 32 * body.land + 3.5 * breath) * k, 12 * d * k, (9 * t * s + 4 * d) * k),
		Neck = angles((15 * s + 18 * body.land - 2.5 * breath) * k, (22 * t - 9 * d) * k, 0) * body.twitch,
		LeftShoulder = angles((-34 * d * s + 14 * s) * k, 0, (-3 * breath - 8 * s - 20 * body.land) * k),
		RightShoulder = angles((34 * d * s + 14 * s) * k, 0, (3 * breath + 8 * s + 20 * body.land) * k),
		LeftElbow = angles((18 * s - 12 * d * s + 3 * breath) * k, 0, 0),
		RightElbow = angles((18 * s + 12 * d * s + 3 * breath) * k, 0, 0),
		LeftWrist = angles((-14 * s + 5 * breath) * k, 0, 0),
		RightWrist = angles((-14 * s + 5 * breath) * k, 0, 0),
	}
end

-- Stepped идёт после обычных анимаций и до физики: здесь можно дополнить их своим поворотом.
RunService.Stepped:Connect(function(_, delta)
	for character in bodies do
		if not character.Parent then
			bodies[character] = nil
		end
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local text = character and character:GetAttribute("Pose")
		if not character or type(text) ~= "string" then
			if character and bodies[character] then
				bodies[character] = nil
			end
			continue
		end
		local body = bodies[character]
		if not body then
			local zero = CFrame.identity
			body = {
				joints = {}, text = nil, started = 0, seconds = 1, style = Enum.EasingStyle.Sine,
				speed = 0, turn = 0, stride = 0, yaw = 0, land = 0, fall = 0,
				twitch = zero, twitchGoal = zero, twitchAt = os.clock() + 3,
			}
			bodies[character] = body
		end
		-- Суставы могли прийти с сервера позже самой позы: тогда читаем её ещё раз.
		if body.text ~= text or (not body.joints.Waist or not body.joints.Waist.motor:IsDescendantOf(character)) then
			readPose(character, body, text)
		end
		local progress = math.clamp((os.clock() - body.started) / body.seconds, 0, 1)
		local alpha = TweenService:GetValue(progress, body.style, Enum.EasingDirection.InOut)
		local strength = character:GetAttribute("BodyMotion")
		local extra = if type(strength) == "number" then motion(character, body, math.clamp(strength, 0, 2), delta) else {}
		for name, joint in body.joints do
			joint.now = joint.from:Lerp(joint.to, alpha)
			local current = joint.motor.Transform
			-- Если анимация в этом кадре сустав не трогала, не накладываем поворот второй раз.
			if not (joint.written and current:FuzzyEq(joint.written, 1e-4)) then
				joint.raw = current
			end
			joint.motor.Transform = joint.now * (extra[name] or CFrame.identity) * joint.raw
			joint.written = joint.motor.Transform
		end
	end
end)
