-- Монстры владельца игры: вендиго (тело, анимации и удары свои) и The Locust (готовый набор из магазина Roblox).
-- Удар, захват, невидимость, ESP и зрение в тумане у них общие.
local api = ...
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")

local OUTFIT = 5082350605412153 -- "Wendigo", bundle 75010352959579
-- Шаги: тяжёлая походка Zombie, прыжок Vampire (наборы Roblox). Позы, дыхание и удар ниже свои.
local ANIMATIONS = {
	IdleAnimation = 619535834, WalkAnimation = 619537468, RunAnimation = 619536621, JumpAnimation = 1113742359,
	FallAnimation = 1113742092, ClimbAnimation = 619535091, SwimAnimation = 619537096,
}
local SCALE = 3.2
local STEP = "rbxassetid://9125404769" -- Giant Thumpy Dinosaur Footsteps, ProSoundEffects
local monster = Players:GetHumanoidDescriptionFromOutfitId(OUTFIT)
for name, id in ANIMATIONS do
	monster[name] = id
end
-- В наряде рога не записаны, а цвет тела зелёный: задаём сами.
monster.HairAccessory = "97483287253992"
for _, name in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
	monster[name] = Color3.fromRGB(45, 42, 42)
end
monster.HeightScale, monster.WidthScale, monster.DepthScale, monster.HeadScale = 1.05, 1, 1, 1

-- The Locust: готовые тела и анимации готовит live/rigs.luau, здесь превращение и способности
local function pick(ids)
	return function()
		return `rbxassetid://{ids[math.random(#ids)]}`
	end
end
local LOCUST_GROWLS = pick({ 108872816009067, 137335371713082, 127815902385012, 85587225799207, 98148118548485 })
local function locustKind(body)
	return { body = body, speed = 48, jump = 95, health = 300, howl = pick({ 132283738952435 }), growl = LOCUST_GROWLS }
end
local KINDS = {
	wendigo = { speed = 52, jump = 100, health = 300, howl = pick({ 9113985604 }), growl = pick({ 9113980480 }) },
	locust = locustKind("locust"),
	-- Готовые монстры из чужого модуля: тело, движения и удар его, остальное наше
	locust2 = { module = "locust", jump = 95 }, organator = { module = "organator", jump = 100 },
}
-- MainModule, 2sweett4me: require(MODULE).MorphMonster(имя, монстр) заменяет персонажа целиком
local MODULE = 119819780800418
local MODULE_BODIES = {
	locust = {
		LowerTorso = "Root", MiddleTorso = "Waist", NeckHead = "Neck",
		["UpperArm.L"] = "LeftShoulder", ["LowerArm.L"] = "LeftElbow", ["Needle.L"] = "LeftWrist",
		["UpperArm.R"] = "RightShoulder", ["LowerArm.R"] = "RightElbow", ["Needle.R"] = "RightWrist",
		["UpperLeg.L"] = "LeftHip", ["LowerLeg.L"] = "LeftKnee", ["UpperLeg.R"] = "RightHip", ["LowerLeg.R"] = "RightKnee",
	},
	organator = { -- у автора Arm.R стоит слева, поэтому стороны по месту, а не по имени
		Bone = "Root", ["Bone.002"] = "Waist", ["Bone.003"] = "Neck",
		["Arm.R.002"] = "LeftShoulder", ["Arm.R.003"] = "LeftElbow", ["Arm.R.004"] = "LeftWrist",
		["Arm.L.002"] = "RightShoulder", ["Arm.L.003"] = "RightElbow", ["Arm.L.004"] = "RightWrist",
		["Leg.L.001"] = "LeftHip", ["Leg.L.002"] = "LeftKnee", ["Leg.R.001"] = "RightHip", ["Leg.R.002"] = "RightKnee",
	},
}
local MODULE_PROPS = { heart = true, liver = true, lungs = true, brain = true } -- реквизит, виден только в сценах модуля
local HAIR = "locust_body3" -- карточки волос: рисунок прозрачен, только если сама деталь чуть прозрачна
-- Кнопка меню -> вид монстра
local TOGGLES = { MonsterToggle = "wendigo", LocustToggle = "locust", Locust2Toggle = "locust2", OrganatorToggle = "organator" }
local whisper = pick({ 70525327802740, 126345131543916, 118418749738550, 108563959125577, 90703536163927, 103337369532698, 80809195155515 })
local THUMP = "rbxassetid://365001429"
local AMBIENCE = "rbxassetid://109550779401749"
-- Суставы человека -> кости Locust: удары у обоих монстров одни
local BONES = {
	Root = "LowerTorso", Waist = "MiddleTorso", Neck = "NeckHead",
	LeftShoulder = "UpperArm.L", LeftElbow = "LowerArm.L", LeftWrist = "Needle.L", LeftHip = "UpperLeg.L", LeftKnee = "LowerLeg.L",
	RightShoulder = "UpperArm.R", RightElbow = "LowerArm.R", RightWrist = "Needle.R", RightHip = "UpperLeg.R", RightKnee = "LowerLeg.R",
}

local CAMERA = 12.5 -- камера игрока обычно стоит на столько позади него, поэтому видит дальше на это расстояние
local BODY = 4 -- половина толщины монстра: его заметят по ближайшему краю
local state = {} -- игрок -> { original, active, busy, acting, joints }

local function sound(root, id, volume)
	if id == "" then
		return
	end
	local item = Instance.new("Sound")
	item.SoundId = id
	item.Volume = volume
	item.RollOffMaxDistance = 200
	item.Parent = root
	item:Play()
	Debris:AddItem(item, 10)
	return item
end

local function burst(root)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(60, 10, 14))
	smoke.LightInfluence = 0
	smoke.Size = NumberSequence.new(4, 9)
	smoke.Transparency = NumberSequence.new(0.2, 1)
	smoke.Lifetime = NumberRange.new(0.8, 1.4)
	smoke.Speed = NumberRange.new(6, 14)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Rate = 80
	smoke.Parent = root
	task.delay(0.5, function()
		smoke.Enabled = false
	end)
	Debris:AddItem(smoke, 3)
end

-- Позы ударов и рёва. Бег, дыхание, прыжок и постановку ступней считает src/client/Gait на устройствах.
-- Углы в градусах: x > 0 поднимает руку, бедро вперёд и голову вверх, x < 0 наклоняет корпус и сгибает колено.
-- Стойка: ноги { бедро, колено } для левой и правой, ступни сами становятся ровно.
local function body(root, left, right, upper)
	upper.Root = root
	for side, leg in { Left = left, Right = right } do
		upper[side .. "Hip"] = { leg[1], 0, if side == "Left" then -(leg[3] or 0) else leg[3] or 0 }
		upper[side .. "Knee"] = { leg[2], 0, 0 }
		upper[side .. "Ankle"] = { -(root[1] + leg[1] + leg[2]), 0, 0 }
	end
	return upper
end
-- Сжался перед рёвом, затем раскрылся
local GATHER = body({ -14, 0, 0 }, { 58, -88, 6 }, { 58, -88, 6 }, {
	Waist = { -42, 0, 0 }, Neck = { -18, 0, 0 },
	LeftShoulder = { 55, 0, 12 }, RightShoulder = { 55, 0, -12 }, LeftElbow = { 85, 0, 0 }, RightElbow = { 85, 0, 0 },
	LeftWrist = { 30, 0, 0 }, RightWrist = { 30, 0, 0 },
})
local ROAR = body({ 6, 0, 0 }, { 14, -34, 14 }, { 14, -34, 14 }, {
	Waist = { 20, 0, 0 }, Neck = { 34, 0, 0 },
	LeftShoulder = { 18, 0, -72 }, RightShoulder = { 18, 0, 72 }, LeftElbow = { 58, 0, 0 }, RightElbow = { 58, 0, 0 },
	LeftWrist = { 28, 0, 0 }, RightWrist = { 28, 0, 0 },
})
local WINDUP = body({ 8, 0, 0 }, { 26, -34, 6 }, { -4, -26, 6 }, {
	Waist = { 24, 0, 0 }, Neck = { 2, 0, 0 },
	LeftShoulder = { 168, 0, -6 }, RightShoulder = { 168, 0, 6 }, LeftElbow = { 38, 0, 0 }, RightElbow = { 38, 0, 0 },
	LeftWrist = { 28, 0, 0 }, RightWrist = { 28, 0, 0 },
})
local SLAM = body({ -20, 0, 0 }, { 78, -96, 8 }, { 40, -84, 8 }, {
	Waist = { -54, 0, 0 }, Neck = { 48, 0, 0 },
	LeftShoulder = { 88, 0, -4 }, RightShoulder = { 88, 0, 4 }, LeftElbow = { 6, 0, 0 }, RightElbow = { 6, 0, 0 },
	LeftWrist = { -12, 0, 0 }, RightWrist = { -12, 0, 0 },
})
local SLAM_AFTER = body({ -16, 0, 0 }, { 70, -88, 8 }, { 34, -76, 8 }, {
	Waist = { -46, 0, 0 }, Neck = { 50, 0, 0 },
	LeftShoulder = { 72, 0, -14 }, RightShoulder = { 72, 0, 14 }, LeftElbow = { 24, 0, 0 }, RightElbow = { 24, 0, 0 },
	LeftWrist = { 10, 0, 0 }, RightWrist = { 10, 0, 0 },
})
-- Взмах правой лапой: отвёл, ударил, проводка; для левой поза отражается
local CLAW_BACK = body({ 2, -18, 0 }, { 30, -40, 4 }, { 2, -36, 4 }, {
	Waist = { 6, -40, 0 }, Neck = { 6, 50, 0 },
	LeftShoulder = { 38, 0, -12 }, RightShoulder = { 112, 0, 78 }, LeftElbow = { 50, 0, 0 }, RightElbow = { 62, 0, 0 },
	LeftWrist = { 0, 0, 0 }, RightWrist = { 34, 0, 0 },
})
local CLAW_HIT = body({ -14, 20, 0 }, { 62, -58, 4 }, { -4, -30, 4 }, {
	Waist = { -28, 34, 0 }, Neck = { 28, -46, 0 },
	LeftShoulder = { -34, 0, -28 }, RightShoulder = { 84, 0, -14 }, LeftElbow = { 40, 0, 0 }, RightElbow = { 8, 0, 0 },
	LeftWrist = { 0, 0, 0 }, RightWrist = { -22, 0, 0 },
})
local CLAW_AFTER = body({ -16, 28, 0 }, { 66, -64, 4 }, { -2, -36, 4 }, {
	Waist = { -34, 48, 0 }, Neck = { 30, -58, 0 },
	LeftShoulder = { -42, 0, -30 }, RightShoulder = { 58, 0, -46 }, LeftElbow = { 46, 0, 0 }, RightElbow = { 30, 0, 0 },
	LeftWrist = { 0, 0, 0 }, RightWrist = { -30, 0, 0 },
})
local function mirror(source)
	local result = {}
	for name, angle in source do
		local other = if name:find("^Left") then name:gsub("^Left", "Right") else name:gsub("^Right", "Left")
		result[other] = { angle[1], -angle[2], -angle[3], angle[4] }
	end
	return result
end
local STRIKES = {
	{ back = CLAW_BACK, hit = CLAW_HIT, after = CLAW_AFTER },
	{ back = mirror(CLAW_BACK), hit = mirror(CLAW_HIT), after = mirror(CLAW_AFTER) },
	{ back = WINDUP, hit = SLAM, after = SLAM_AFTER, slam = true },
}
-- Удары Locust. Четвёртое число у сустава - доля времени, на которую он отстаёт: корпус ведёт, игла хлещет последней.
local STAB_BACK = body({ 4, -22, 0 }, { 34, -48, 6 }, { -16, -34, 6 }, {
	Waist = { 10, -44, -8 }, Neck = { 6, 58, 14 },
	RightShoulder = { -48, 0, 34, 0.1 }, RightElbow = { 128, 0, 0, 0.15 }, RightWrist = { 18, 0, 0, 0.25 },
	LeftShoulder = { 64, 0, -16, 0.1 }, LeftElbow = { 46, 0, 0, 0.2 }, LeftWrist = { 6, 0, 0, 0.3 },
})
local STAB_HIT = body({ -18, 26, 0 }, { 72, -66, 6 }, { -30, -14, 6 }, {
	Waist = { -34, 50, 6 }, Neck = { 38, -66, -10 },
	RightShoulder = { 104, 0, -12, 0.1 }, RightElbow = { 2, 0, 0, 0.2 }, RightWrist = { 0, 0, 0, 0.25 },
	LeftShoulder = { -58, 0, -38, 0.1 }, LeftElbow = { 70, 0, 0, 0.15 }, LeftWrist = { 20, 0, 0, 0.2 },
})
local STAB_AFTER = body({ -14, 18, 0 }, { 60, -60, 6 }, { -20, -22, 6 }, {
	Waist = { -26, 34, 2 }, Neck = { 32, -46, 16 },
	RightShoulder = { 86, 0, -4 }, RightElbow = { 34, 0, 0, 0.2 }, RightWrist = { -14, 0, 0, 0.3 },
	LeftShoulder = { -30, 0, -30 }, LeftElbow = { 54, 0, 0 }, LeftWrist = { 8, 0, 0 },
})
-- Коса: левая рука далеко в сторону, широкий взмах поперёк с разворотом всего корпуса
local SCYTHE_BACK = body({ 2, 26, 0 }, { -10, -34, 10 }, { 30, -46, 10 }, {
	Waist = { 4, 54, 10 }, Neck = { 8, -66, -16 },
	LeftShoulder = { 34, 0, -104, 0.1 }, LeftElbow = { 30, 0, 0, 0.2 }, LeftWrist = { 24, 0, 0, 0.3 },
	RightShoulder = { 40, 0, 10, 0.1 }, RightElbow = { 62, 0, 0, 0.2 }, RightWrist = { 0, 0, 0 },
})
local SCYTHE_HIT = body({ -16, -28, 0 }, { 58, -62, 10 }, { -14, -26, 10 }, {
	Waist = { -36, -52, -8 }, Neck = { 38, 66, 8 },
	LeftShoulder = { 88, 0, 26, 0.12 }, LeftElbow = { 4, 0, 0, 0.2 }, LeftWrist = { -10, 0, 0, 0.3 },
	RightShoulder = { -44, 0, 44, 0.1 }, RightElbow = { 50, 0, 0 }, RightWrist = { 0, 0, 0 },
})
local SCYTHE_AFTER = body({ -18, -36, 0 }, { 62, -66, 10 }, { -10, -32, 10 }, {
	Waist = { -40, -68, -12 }, Neck = { 40, 78, 18 },
	LeftShoulder = { 62, 0, 62 }, LeftElbow = { 26, 0, 0, 0.1 }, LeftWrist = { -30, 0, 0, 0.2 },
	RightShoulder = { -50, 0, 50 }, RightElbow = { 56, 0, 0 }, RightWrist = { 0, 0, 0 },
})
-- Обе иглы сверху в землю: вытянулся на цыпочки, рухнул, выдёргивает
local IMPALE_BACK = body({ 12, 0, 0 }, { 14, -10, 6 }, { -8, -12, 6 }, {
	Waist = { 34, 0, 0 }, Neck = { -22, 0, 12 },
	LeftShoulder = { 178, 0, -12, 0.1 }, RightShoulder = { 178, 0, 12, 0.1 }, LeftElbow = { 72, 0, 0, 0.2 }, RightElbow = { 72, 0, 0, 0.2 },
	LeftWrist = { 40, 0, 0, 0.3 }, RightWrist = { 40, 0, 0, 0.3 },
})
local IMPALE_HIT = body({ -26, 0, 0 }, { 88, -104, 10 }, { 44, -92, 10 }, {
	Waist = { -58, 0, 0 }, Neck = { 66, 0, 0, 0.1 },
	LeftShoulder = { 92, 0, -4, 0.08 }, RightShoulder = { 92, 0, 4, 0.08 }, LeftElbow = { 2, 0, 0, 0.15 }, RightElbow = { 2, 0, 0, 0.15 },
	LeftWrist = { -8, 0, 0, 0.2 }, RightWrist = { -8, 0, 0, 0.2 },
})
local IMPALE_STUCK = body({ -22, 6, 0 }, { 80, -96, 10 }, { 38, -84, 10 }, {
	Waist = { -46, -10, 6 }, Neck = { 60, 14, 24 },
	LeftShoulder = { 78, 0, -10 }, RightShoulder = { 70, 0, 14 }, LeftElbow = { 26, 0, 0 }, RightElbow = { 40, 0, 0 },
	LeftWrist = { -20, 0, 0 }, RightWrist = { -26, 0, 0 },
})
-- Шаг удара: поза, за сколько перейти, как, сколько ждать; hit - урон, push - рывок вперёд, slam - в землю
local LOCUST_STRIKES = {
	{
		{ STAB_BACK, 0.36, "Quad", "Out", 0.42 }, { STAB_HIT, 0.13, "Quad", "In", 0.13, hit = 35, push = 46 },
		{ STAB_HIT, 0.1, "Sine", "Out", 0.12 }, { STAB_AFTER, 0.22, "Back", "Out", 0.2 },
	},
	{
		{ SCYTHE_BACK, 0.38, "Quad", "Out", 0.42 }, { SCYTHE_HIT, 0.17, "Quad", "In", 0.15, hit = 35, push = 26 },
		{ SCYTHE_AFTER, 0.24, "Quad", "Out", 0.32 },
	},
	{ -- три быстрых укола подряд
		{ STAB_BACK, 0.26, "Quad", "Out", 0.28 }, { STAB_HIT, 0.1, "Quad", "In", 0.1, hit = 14, push = 30 },
		{ mirror(STAB_BACK), 0.13, "Sine", "InOut", 0.13 }, { mirror(STAB_HIT), 0.1, "Quad", "In", 0.1, hit = 14, push = 30 },
		{ STAB_BACK, 0.13, "Sine", "InOut", 0.13 }, { STAB_HIT, 0.1, "Quad", "In", 0.1, hit = 14, push = 30 },
		{ STAB_AFTER, 0.22, "Back", "Out", 0.24 },
	},
	{
		{ IMPALE_BACK, 0.46, "Quad", "Out", 0.56 }, { IMPALE_HIT, 0.16, "Quad", "In", 0.16, hit = 45, push = 34, slam = true },
		{ IMPALE_HIT, 0.1, "Sine", "Out", 0.22 }, { IMPALE_STUCK, 0.3, "Back", "Out", 0.34 },
	},
}
-- Захват: вытянул правую лапу, держит добычу перед собой (ноги бегут сами), замах и бросок
local REACH = {
	Waist = { -34, 14, 0 }, Neck = { 26, -14, 0 }, RightShoulder = { 92, 0, 4 }, RightElbow = { 6, 0, 0 }, RightWrist = { 0, 0, 0 },
}
local HOLD = { Waist = { -8, 8, 0 }, Neck = { 6, -8, 0 }, RightShoulder = { 78, 0, 6 }, RightElbow = { 34, 0, 0 }, RightWrist = { -8, 0, 0 } }
local SWING = { Waist = { 10, -34, 0 }, RightShoulder = { 128, 0, 34 }, RightElbow = { 62, 0, 0 }, RightWrist = { 0, 0, 0 } }
local TOSS = { Waist = { -30, 26, 0 }, RightShoulder = { 74, 0, -8 }, RightElbow = { 4, 0, 0 }, RightWrist = { -20, 0, 0 } }
local HOLD_TIME, THROW_DAMAGE = 12, 20
local GRIP = Vector3.new(3.4, 1.4, -11)

-- На время превращения суставы заменяются на Motor6D: поза поверх шагов на них работает надёжно.
local function findJoints(character)
	local joints = {}
	for _, item in character:GetDescendants() do
		if item:IsA("AnimationConstraint") and item.Attachment0 and item.Attachment1 then
			local motor = Instance.new("Motor6D")
			motor.Name = item.Name
			motor.Part0, motor.Part1 = item.Attachment0.Parent, item.Attachment1.Parent
			motor.C0, motor.C1 = item.Attachment0.CFrame, item.Attachment1.CFrame
			joints[item.Name] = { motor = motor, constraint = item, parent = item.Parent }
		elseif item:IsA("Motor6D") then
			joints[item.Name] = { motor = item }
		end
	end
	for _, joint in joints do
		if joint.constraint then
			joint.motor.Parent = joint.parent
			joint.constraint.Parent = nil
		end
	end
	return joints
end

local HttpService = game:GetService("HttpService")
local function pose(player, angles, seconds, style, way)
	local info = state[player]
	if info.skin then
		local turned = {}
		for name, angle in angles do
			if BONES[name] then
				turned[BONES[name]] = angle
			end
		end
		info.skin:SetAttribute("Pose", HttpService:JSONEncode({ angles = turned, seconds = seconds, style = style, way = way }))
	elseif player.Character then
		api.pose(player.Character, angles, seconds, style)
	end
end

-- Сыграть готовую анимацию набора; без параметров - вернуться к ходьбе
local function act(player, settings)
	local skin = state[player].skin
	if skin then
		if settings then
			settings.id = os.clock() -- та же анимация второй раз тоже должна начаться
		end
		skin:SetAttribute("Act", if settings then HttpService:JSONEncode(settings) else nil)
	end
end

local function bodyFor(kind)
	local bodies = game:GetService("ServerStorage"):WaitForChild("MonsterBodies", 5)
	return bodies and bodies:WaitForChild(KINDS[kind].body, 25)
end

-- Надеть тело Locust: своё тело остаётся внутри невидимым, поэтому ходьба, камера и урон работают как обычно
local function dress(info, template, character, root, humanoid)
	info.veiled = {}
	for _, item in character:GetDescendants() do
		if (item:IsA("BasePart") or item:IsA("Decal")) and item.Name ~= "Mist" and not item:FindFirstAncestorOfClass("Tool") then
			info.veiled[item] = item.Transparency
			item.Transparency = 1
		end
	end
	local skin, stand = template:Clone(), humanoid.HipHeight + root.Size.Y / 2
	skin.Name = "LocustBody"
	local weld = Instance.new("Weld")
	weld.Name = "RigWeld"
	weld.Part0, weld.Part1 = root, skin.RootPart
	weld.C0 = CFrame.new(0, -stand, 0) * skin:GetAttribute("Foot")
	weld:SetAttribute("Ground", -stand)
	skin:PivotTo(root.CFrame * weld.C0)
	weld.Parent = skin.RootPart
	skin.Parent = character
	info.skin = skin
	local hum = Instance.new("Sound") -- тихий гул рядом с монстром
	hum.Name, hum.SoundId, hum.Looped, hum.Volume, hum.RollOffMaxDistance = "LocustAmbience", AMBIENCE, true, 0.5, 70
	hum:SetAttribute("MonsterPart", true)
	hum.Parent = root
	hum:Play()
end

local function undress(info)
	if info.skin then
		info.skin:Destroy()
		info.skin = nil
	end
	for item, transparency in info.veiled or {} do
		item.Transparency = transparency
	end
	info.veiled = nil
end

-- Вернуть суставы на место
local function straighten(info)
	for _, joint in info.joints do
		if joint.constraint and joint.parent.Parent then
			joint.constraint.Parent = joint.parent
			joint.motor:Destroy()
		end
	end
	info.joints = {}
end

local function refresh(player)
	local info = state[player]
	-- Надписи в меню (live/menu.luau) следят за этими атрибутами
	player:SetAttribute("IsMonster", info.active)
	player:SetAttribute("MonsterKind", if info.active then info.kind else nil)
	player:SetAttribute("EspOn", info.esp)
	local gui = player.PlayerGui:FindFirstChild("MonsterPanel")
	if gui then
		local foreign = info.active and KINDS[info.kind].module ~= nil
		gui.MonsterGrab.Visible = info.active and not foreign -- захвата у модуля нет
		gui.MonsterGrab.Text = if info.held then "БРОСИТЬ" else "СХВАТИТЬ"
		gui.MonsterGrab.BackgroundTransparency = if info.acting then 0.8 else 0.5
		gui.MonsterHide.Visible = info.active
		gui.MonsterHide.Text = if info.hidden then "ПОЯВИТЬСЯ" else "СКРЫТЬСЯ"
		gui.MonsterAttack.Visible = info.active
		gui.MonsterAttack.BackgroundTransparency = if info.acting then 0.8 else 0.5
	end
end

-- ESP: силуэт и подпись с именем, расстоянием и здоровьем, видны сквозь туман и стены.
-- Круг вокруг игрока показывает, откуда он разглядит монстра в тумане: жёлтый - не видит, красный - вы внутри.
local function target(sight, character, head)
	local light = Instance.new("Highlight")
	light.FillColor = Color3.fromRGB(255, 45, 35)
	light.FillTransparency = 0.6
	light.OutlineColor = Color3.fromRGB(255, 90, 70)
	light.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	light.Adornee = character
	light.Parent = sight
	local card = Instance.new("BillboardGui")
	card.Adornee = head
	card.AlwaysOnTop = true
	card.LightInfluence = 0
	card.Size = UDim2.fromOffset(130, 34)
	card.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	card.ResetOnSpawn = false
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextSize = 13
	text.TextColor3 = Color3.fromRGB(255, 120, 105)
	text.TextStrokeTransparency = 0.4
	text.Parent = card
	card.Parent = sight
	local function circle(transparency)
		local item = Instance.new("CylinderHandleAdornment")
		item.Height = 0.3
		item.Transparency = transparency
		item.AlwaysOnTop = true
		item.Visible = false
		item.Parent = sight
		return item
	end
	return { light = light, card = card, text = text, ring = circle(0.15), disk = circle(0.88) }
end

local function view(player, active)
	local settings = {}
	if active then
		settings.HideParticles = { "Mist", "HighMist" }
		local amount = workspace:GetAttribute("FogAmount") or 0
		if amount > 0 then -- проявляется вместе с общим туманом, но встаёт намного дальше
			-- Ползунок силы тумана меняет и зрение монстра, но слабее, чем у людей
			local far = 260 * ((workspace:GetAttribute("FogNear") or 32) / 32) ^ 0.6
			settings.FogEnd = 1500 * (far / 1500) ^ amount
			settings.FogStart = 90 * (player:GetAttribute("CaveLevel") or 0) -- в пещере чисто
		end
		if not workspace:GetAttribute("IsDay") then -- ночью монстру чуть светлее
			settings.Ambient, settings.OutdoorAmbient = Color3.fromRGB(95, 88, 100), Color3.fromRGB(95, 88, 100)
		end
	end
	api.view(player, settings)
	if not active then
		player:SetAttribute("ViewAsk", os.clock())
	end
end

-- Зрение монстра: у него туман далёкий, а живые видны сквозь него красным. Остальные видят как раньше.
local function senses(player, active)
	player:SetAttribute("MuteSteps", if active then true else nil)
	view(player, active)
	local old = player.PlayerGui:FindFirstChild("MonsterSight")
	if old then
		old:Destroy()
	end
	if not active then
		return
	end
	local sight = Instance.new("Folder") -- подсветку в PlayerGui видит только сам игрок
	sight.Name = "MonsterSight"
	sight.Parent = player.PlayerGui
	task.spawn(function()
		local marks = {} -- персонаж -> { light, card, text }
		while sight.Parent and player.Character do
			local eye = player.Character:FindFirstChild("HumanoidRootPart")
			for character, mark in marks do
				if not character:IsDescendantOf(workspace) then
					mark.light:Destroy()
					mark.card:Destroy()
					mark.ring:Destroy()
					mark.disk:Destroy()
					marks[character] = nil
				end
			end
			for _, character in workspace:GetChildren() do
				local humanoid = character:IsA("Model") and character:FindFirstChildOfClass("Humanoid")
				local head = humanoid and character:FindFirstChild("Head")
				if not head or character == player.Character then
					continue
				end
				local mark = marks[character]
				if not mark then
					mark = target(sight, character, head)
					marks[character] = mark
				end
				local distance = if eye then (head.Position - eye.Position).Magnitude else 0
				local shown = state[player].esp and humanoid.Health > 0
				-- Общий туман, а не ослабленный туман монстра. Если он выключен, видно отовсюду и зоны нет.
				local fog = Lighting.FogEnd
				local owner = Players:GetPlayerFromCharacter(character)
				local cave = owner and owner:GetAttribute("CaveLevel") or 0
				-- Из пещеры туман начинается дальше (LIMIT в cave.luau), поэтому и заметят оттуда дальше
				local radius = fog * (math.max(140, fog) / fog) ^ cave + CAMERA
				local seen = distance - BODY <= radius
				local color = if seen then Color3.fromRGB(255, 45, 35) else Color3.fromRGB(255, 190, 60)
				local root = character:FindFirstChild("HumanoidRootPart")
				for _, item in { mark.ring, mark.disk } do
					item.Visible = shown and root ~= nil and fog < 1000
					item.Adornee = root
					item.Radius = radius
					item.Color3 = color
					item.CFrame = CFrame.new(0, -(humanoid.HipHeight + (if root then root.Size.Y / 2 else 0)) + 0.3, 0)
						* CFrame.Angles(math.rad(90), 0, 0)
				end
				mark.ring.InnerRadius = radius - 0.8
				local name = if owner then owner.DisplayName else character.Name
				mark.text.Text = `{name}\n{math.round(distance)} м · {math.ceil(humanoid.Health)} HP`
				mark.light.Enabled = shown
				mark.card.Enabled = shown
			end
			task.wait(0.2)
		end
	end)
end

local function clearExtras(character)
	for _, item in character:GetDescendants() do
		if item:GetAttribute("MonsterPart") then
			item:Destroy()
		end
	end
end

-- Невидимость рисует src/client/Hidden: остальные не видят монстра совсем, он себя - полупрозрачным.
-- Шаги слышно; удар или захват выдаёт.
local function hide(player, on)
	local info = state[player]
	local character = player.Character
	if on and (not info.active or info.busy or info.held) then
		return
	end
	info.hidden = on
	if character then
		character:SetAttribute("Invisible", if on then true else nil)
		for _, item in character:GetDescendants() do
			if item:IsA("PointLight") and item:GetAttribute("MonsterPart") then
				item.Enabled = not on
			elseif item.Name == "LocustAmbience" then
				item.Playing = not on -- гул выдал бы невидимку
			end
		end
	end
	refresh(player)
end

-- Отпустить добычу. push - скорость броска; без неё жертва просто падает.
local function release(player, push)
	local info = state[player]
	local held = info.held
	if not held then
		return
	end
	info.held = nil
	held.weld:Destroy()
	for part in held.light do
		part.Massless = false
	end
	local root, humanoid = held.root, held.humanoid
	if root.Parent and humanoid.Parent then
		local owner = Players:GetPlayerFromCharacter(held.model)
		if not root.Anchored then
			root:SetNetworkOwner(nil) -- на время полёта движение считает сервер
		end
		root.AssemblyLinearVelocity = push or Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		task.delay(if push then 1.1 else 0.15, function()
			if humanoid.Parent and root.Parent then
				humanoid.PlatformStand = false
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
				if owner and owner.Parent then
					root:SetNetworkOwner(owner)
				else
					root:SetNetworkOwnershipAuto()
				end
			end
		end)
	end
	if info.active then
		refresh(player)
	end
end

local function setRelay(player, remote)
	local button = player.PlayerGui.MonsterPanel.MonsterAttack
	local relay = button:FindFirstChild("Relay") or Instance.new("ObjectValue")
	relay.Name, relay.Value = "Relay", remote
	relay.Parent = button
	button:SetAttribute("Send", if remote then '{"g":"attack"}' else nil)
end

-- Поставить персонажа на землю там, где игрок стоял
local function putBack(character, ground, facing)
	local humanoid, root = character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("HumanoidRootPart")
	if humanoid and root then
		local at = ground + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2 + 0.5, 0)
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(CFrame.lookAlong(at, facing) * root.CFrame:ToObjectSpace(character:GetPivot()))
	end
end
local function placeOf(humanoid, root)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	return root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0), if look.Magnitude > 0.1 then look.Unit else -Vector3.zAxis
end

local function dropModule(player)
	local info = state[player]
	if info.remote then
		info.remote:Destroy()
		info.remote = nil
	end
	setRelay(player, nil)
end

-- Превращение через модуль: он сам создаёт нового персонажа
local function morph(player, kind, humanoid, root)
	local info, name = state[player], KINDS[kind].module
	local ground, facing = placeOf(humanoid, root)
	info.busy, info.swapping = true, true
	local ok, err = pcall(function()
		(require :: any)(MODULE).MorphMonster(player.Name, name)
	end)
	task.wait(0.4)
	info.busy, info.swapping = false, false
	local character = player.Character
	local remote = character and character:FindFirstChild("RemoteEvent")
	if not ok or not character or not remote or not character:FindFirstChildOfClass("Humanoid") then
		return false, `модуль не сработал: {err}`
	end
	putBack(character, ground, facing) -- cave.luau переносит нового персонажа на место появления
	-- Модуль появляется невидимым
	local veil = character:FindFirstChild("invis")
	if veil then
		veil.Value = false
	end
	for _, item in character:GetChildren() do
		if item:IsA("MeshPart") and not MODULE_PROPS[item.Name] then
			item.Transparency = if item.Name == HAIR then 0.01 else 0
		end
	end
	character:SetAttribute("LeapMap", HttpService:JSONEncode(MODULE_BODIES[name]))
	character:AddTag("LeapRig")
	local body = character:FindFirstChildOfClass("Humanoid")
	body.UseJumpPower, body.JumpPower = true, KINDS[kind].jump
	-- Скрипт модуля бьёт от любого касания экрана. Убираем RemoteEvent с устройства и возвращаем в другом месте:
	-- у его скрипта ссылка пропадает, а наша кнопка получает новую (src/client/Module).
	local stub = Instance.new("RemoteEvent")
	stub.Name = "RemoteEvent"
	remote.Name = "MonsterRemote"
	remote.Parent = game:GetService("ServerStorage")
	stub.Parent = character
	stub.OnServerEvent:Connect(function() end) -- касания экрана не копятся в очереди
	task.wait(0.5)
	remote.Parent = game:GetService("ReplicatedStorage")
	info.remote, info.kind, info.active, info.acting = remote, kind, true, false
	setRelay(player, remote)
	api.camera(player, { FieldOfView = 90 })
	player:SetAttribute("IsMonster", true)
	senses(player, true)
	refresh(player)
	return true
end

local function change(player, active, kind)
	local info = state[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if info.busy or not humanoid or humanoid.Health <= 0 or not root then
		return false, "нет живого персонажа"
	end
	local template
	if active and KINDS[kind].body then
		info.busy = true
		template = bodyFor(kind) -- сразу после запуска сервера тело может ещё готовиться
		info.busy = false
		if not template or not root.Parent then
			return false, "тело ещё не готово"
		end
	end
	hide(player, false)
	if active and KINDS[kind].module then
		return morph(player, kind, humanoid, root)
	end
	if not active and info.active and KINDS[info.kind].module then
		local ground, facing = placeOf(humanoid, root)
		player:SetAttribute("StayPut", true) -- cave.luau не переносит на место появления
		player:LoadCharacter() -- прежнего тела нет: модуль заменил персонажа целиком
		player:SetAttribute("StayPut", nil)
		task.wait(0.4)
		if player.Character then
			putBack(player.Character, ground, facing)
		end
		return true
	end
	info.busy = true
	release(player)
	burst(root)
	if active then
		info.original, info.kind = humanoid:GetAppliedDescription(), kind
	end
	local locustNow = KINDS[info.kind].body ~= nil
	info.active = false
	undress(info)
	api.pose(character, nil)
	character:SetAttribute("BodyMotion", nil)
	character:SetAttribute("StepSound", nil)
	straighten(info)
	-- Обычный масштаб до смены тела: иначе он применится дважды и человек станет меньше.
	character:ScaleTo(1)
	local ok, err = pcall(function()
		if locustNow then
			return -- тело Locust надевается поверх, своё менять не нужно
		end
		humanoid:ApplyDescriptionAsync(if active then monster else info.original)
	end)
	info.busy = false
	if not ok then
		return false, tostring(err)
	end
	info.active = active
	clearExtras(character)
	if active then
		-- Дымка тумана висит на персонаже: на время убираем, чтобы она не выросла вместе с ним.
		local mist = character:FindFirstChild("Mist")
		if mist then
			mist.Parent = nil
		end
		character:ScaleTo(SCALE)
		if mist then
			mist.CFrame = root.CFrame * CFrame.new(0, 3, 0)
			mist.Parent = character
		end
	end
	local traits = KINDS[info.kind]
	humanoid.WalkSpeed = if active then traits.speed else 16
	humanoid.UseJumpPower = true
	humanoid.JumpPower = if active then traits.jump else 50
	humanoid.MaxHealth = if active then traits.health else 100
	humanoid.Health = humanoid.MaxHealth
	if active and locustNow then
		-- Выбирается из-под земли (готовая анимация spawn), затем рёв
		dress(info, template, character, root, humanoid)
		info.acting = true
		humanoid.WalkSpeed, humanoid.JumpPower = 0, 0
		act(player, { clip = "spawn", from = 6.2, rate = 1.5, fade = 0.01 })
		sound(root, traits.growl(), 1.5)
		api.camera(player, { FieldOfView = 90, Shake = 1 })
		task.delay(2.5, function()
			local skin = info.skin
			if not info.active or not skin or not skin.Parent then
				return
			end
			act(player, nil)
			pose(player, ROAR, 0.3, "Back")
			sound(root, traits.howl(), 2)
			api.camera(player, { Shake = 1.5 })
			task.wait(1.4)
			if info.skin ~= skin then
				return
			end
			pose(player, {}, 0.6)
			humanoid.WalkSpeed, humanoid.JumpPower = traits.speed, traits.jump
			task.wait(0.4)
			info.acting = false
			refresh(player)
		end)
		task.spawn(function() -- бормочет, пока не прячется
			local skin = info.skin
			while info.skin == skin and skin.Parent do
				task.wait(9 + math.random() * 9)
				if info.skin == skin and not info.hidden and not info.acting then
					sound(root, whisper(), 1.2)
				end
			end
		end)
	elseif active then
		sound(root, traits.howl(), 2)
		info.joints = findJoints(character)
		info.acting = true
		character:SetAttribute("StepSound", STEP)
		character:SetAttribute("BodyMotion", true)
		pose(player, GATHER, 0.35)
		task.delay(0.55, function()
			if info.active then
				pose(player, ROAR, 0.3, "Back")
			end
		end)
		api.camera(player, { FieldOfView = 90, Shake = 1.5 })
		task.delay(2.2, function()
			if info.active then
				pose(player, {}, 0.7)
			end
			task.wait(0.5)
			info.acting = false
			refresh(player)
		end)
		local head = character:FindFirstChild("Head")
		if head then
			local glow = Instance.new("PointLight") -- красный отсвет видно в темноте
			glow.Color = Color3.fromRGB(255, 40, 30)
			glow.Range, glow.Brightness = 24, 3
			glow:SetAttribute("MonsterPart", true)
			glow.Parent = head
		end
	end
	if not active then
		api.camera(player, { FieldOfView = 70 })
	end
	player:SetAttribute("IsMonster", active) -- раньше зрения, чтобы cave.luau уже не вмешивался
	senses(player, active)
	refresh(player)
	return true
end

-- Земля и пыль из-под лап
local function dust(root)
	local spot = Instance.new("Part")
	spot.Anchored, spot.Transparency, spot.Size = true, 1, Vector3.new(12, 1, 8)
	spot.CanCollide, spot.CanQuery, spot.CanTouch = false, false, false
	local filter = RaycastParams.new()
	filter.FilterDescendantsInstances = { root.Parent }
	local ahead = (root.CFrame * CFrame.new(0, 0, -9)).Position
	local ground = workspace:Raycast(ahead, Vector3.new(0, -40, 0), filter)
	if not ground then
		spot:Destroy()
		return
	end
	spot.CFrame = CFrame.new(ground.Position + Vector3.new(0, 0.5, 0))
	spot.Parent = workspace
	local puff = Instance.new("ParticleEmitter")
	puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
	puff.Color = ColorSequence.new(Color3.fromRGB(84, 74, 58))
	puff.Size = NumberSequence.new(3, 8)
	puff.Transparency = NumberSequence.new(0.25, 1)
	puff.Lifetime = NumberRange.new(0.7, 1.3)
	puff.Speed = NumberRange.new(8, 18)
	puff.SpreadAngle = Vector2.new(75, 75)
	puff.Acceleration = Vector3.new(0, -14, 0)
	puff.Rate = 150
	puff.Parent = spot
	task.delay(0.2, function()
		puff.Enabled = false
	end)
	Debris:AddItem(spot, 2)
end

-- Урон всем живым перед монстром; size 1 - вендиго
local function strikeAhead(character, root, amount, size)
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = { character }
	local hit, count = {}, 0
	for _, part in workspace:GetPartBoundsInBox(root.CFrame * CFrame.new(0, 0, -11 * size), Vector3.new(20, 24, 22) * size, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		local target = model and model:FindFirstChildOfClass("Humanoid")
		if target and not hit[target] then
			hit[target] = true
			count += 1
			target:TakeDamage(amount)
		end
	end
	return count
end

-- Короткий рывок вперёд вместе с ударом
local function lunge(root, speed)
	local spot, force = Instance.new("Attachment"), Instance.new("LinearVelocity")
	spot.Parent = root
	force.Attachment0, force.MaxForce = spot, 1e6
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	force.PrimaryTangentAxis, force.SecondaryTangentAxis = Vector3.xAxis, Vector3.zAxis
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.PlaneVelocity = Vector2.new(root.CFrame.LookVector.X, root.CFrame.LookVector.Z) * speed
	force.Parent = spot
	Debris:AddItem(spot, 0.16)
end

local function locustAttack(player, info, character, root)
	local skin = info.skin
	info.combo = if os.clock() - info.lastHit > 3 then 1 else info.combo % #LOCUST_STRIKES + 1
	info.acting = true
	refresh(player)
	sound(root, KINDS[info.kind].growl(), 1.5)
	local size = math.max(1, skin:GetAttribute("Scale") / 0.9)
	for _, step in LOCUST_STRIKES[info.combo] do
		if info.skin ~= skin or not root.Parent then
			break
		end
		pose(player, step[1], step[2], step[3], step[4])
		if step.push then
			lunge(root, step.push)
		end
		task.wait(step[5])
		if step.hit and info.skin == skin and root.Parent then
			info.lastHit = os.clock()
			local count = strikeAhead(character, root, step.hit, size)
			api.camera(player, { Shake = if step.slam then 2.5 elseif count > 0 then 1.2 else 0.5 })
			if step.slam then
				dust(root)
				sound(root, THUMP, 1.5)
			end
		end
	end
	if info.skin == skin then
		pose(player, {}, 0.4, "Sine", "InOut")
	end
	task.wait(0.25)
	info.lastHit = os.clock()
	info.acting = false
	refresh(player)
end

local function attack(player)
	local info = state[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not info.active or not root or not humanoid or humanoid.Health <= 0 or info.acting or info.held then
		return
	end
	if KINDS[info.kind].module then
		hide(player, false) -- бьёт сам модуль, команду ему шлёт кнопка
		return
	end
	hide(player, false)
	if info.skin then
		locustAttack(player, info, character, root)
		return
	end
	-- Правая лапа, левая лапа, обе в землю; после паузы серия начинается сначала
	info.combo = if os.clock() - info.lastHit > 3 then 1 else info.combo % #STRIKES + 1
	local strike = STRIKES[info.combo]
	info.acting = true
	refresh(player)
	pose(player, strike.back, 0.5, "Quad")
	sound(root, KINDS[info.kind].growl(), 1.5)
	task.wait(0.55)
	pose(player, strike.hit, 0.2, "Quad")
	task.wait(0.22)
	info.lastHit = os.clock()
	pose(player, strike.after, 0.18)
	task.delay(if strike.slam then 0.45 else 0.25, function()
		if info.active then
			pose(player, {}, 0.55)
		end
		task.wait(0.45)
		info.acting = false
		refresh(player)
	end)
	if not info.active or not root.Parent then
		return
	end
	api.camera(player, { Shake = if strike.slam then 2.5 else 0.8 })
	if strike.slam then
		dust(root)
	end
	strikeAhead(character, root, 35, 1)
end

-- Ближайший живой перед монстром. Поднятый навстречу щит (live/shield.luau) не даёт схватить.
local function prey(character, root)
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = { character }
	local best, distance = nil, math.huge
	for _, part in workspace:GetPartBoundsInBox(root.CFrame * CFrame.new(0, 0, -11), Vector3.new(20, 24, 24), params) do
		local model = part:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		local body = humanoid and humanoid.Health > 0 and model:FindFirstChild("HumanoidRootPart")
		if body and not model:FindFirstChildOfClass("ForceField") then
			local far = (body.Position - root.Position).Magnitude
			if far < distance then
				best, distance = model, far
			end
		end
	end
	return best
end

local function throw(player, character, root)
	local info = state[player]
	info.acting = true
	refresh(player)
	if info.skin then
		act(player, { clip = "jumpscare", from = 2.75, to = 4, rate = 1.6, fade = 0.12, upper = true })
		task.wait(0.32)
	else
		pose(player, SWING, 0.3, "Quad")
		task.wait(0.32)
		pose(player, TOSS, 0.14, "Quad")
	end
	sound(root, KINDS[info.kind].growl(), 1.5)
	task.wait(0.1)
	local held = info.held
	if held and root.Parent then
		release(player, root.CFrame.LookVector * 85 + Vector3.new(0, 42, 0))
		held.humanoid:TakeDamage(THROW_DAMAGE)
		api.camera(player, { Shake = 1.2 })
	end
	task.wait(0.35)
	if info.active then
		act(player, nil)
		pose(player, {}, 0.5)
	end
	task.wait(0.3)
	info.acting = false
	refresh(player)
end

local function grab(player)
	local info = state[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not info.active or KINDS[info.kind].module or info.busy or info.acting or not (root and humanoid) or humanoid.Health <= 0 then
		return
	end
	if info.held then
		throw(player, character, root)
		return
	end
	hide(player, false)
	info.acting = true
	refresh(player)
	pose(player, REACH, 0.22, "Quad")
	sound(root, KINDS[info.kind].growl(), 1.2)
	task.wait(0.24)
	local model = info.active and root.Parent and prey(character, root)
	if model then
		local body, target = model.HumanoidRootPart, model:FindFirstChildOfClass("Humanoid")
		local light = {}
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and not part.Massless then
				part.Massless = true
				light[part] = true
			end
		end
		target.Sit, target.PlatformStand = false, true
		root.RootPriority = 100
		-- Крепим к телу, а не к лапе: анимацию лапы сервер не видит, и добыча висела бы у него в другом месте.
		-- GRIP - куда приходит лапа в позе HOLD (измерено на телефоне); добыча лицом к монстру
		local weld = Instance.new("Weld")
		weld.Name = "MonsterGrip"
		weld.Part0, weld.Part1 = root, body
		-- У Locust место добычи задаёт кость eat в анимации jumpscare: 11.2 над землёй и 5.8 впереди
		local size = if info.skin then info.skin:GetAttribute("Scale") else 1
		local grip = if info.skin
			then Vector3.new(0, 11.2 * size - humanoid.HipHeight - root.Size.Y / 2, -5.8 * size)
			else GRIP
		weld.C0 = CFrame.new(grip) * CFrame.Angles(0, math.pi, 0)
		weld.Parent = root
		if not root.Anchored then
			root:SetNetworkOwner(player)
		end
		local held = { model = model, root = body, humanoid = target, weld = weld, light = light }
		info.held = held
		if info.skin then
			pose(player, {}, 0.2)
			act(player, { clip = "jumpscare", from = 0.8, to = 2.4, loop = true, fade = 0.2, upper = true })
		else
			pose(player, HOLD, 0.35)
		end
		task.delay(HOLD_TIME, function()
			if info.held == held then -- устал держать
				release(player)
				if info.active then
					act(player, nil)
					pose(player, {}, 0.4)
				end
			end
		end)
		task.spawn(function() -- добыча погибла или вышла из игры
			while info.held == held do
				if target.Health <= 0 or not body:IsDescendantOf(workspace) then
					release(player)
					if info.active then
						act(player, nil)
						pose(player, {}, 0.4)
					end
				end
				task.wait(0.1)
			end
		end)
	else
		task.wait(0.12)
		if info.active then
			pose(player, {}, 0.4)
		end
	end
	task.wait(0.35)
	info.acting = false
	refresh(player)
end

api.eachPlayer(function(player)
	if player.UserId ~= game.CreatorId then
		return
	end
	state[player] = { active = false, busy = false, acting = false, joints = {}, combo = 0, lastHit = 0, esp = true, kind = "wendigo" }
	local gui = Instance.new("ScreenGui")
	gui.Name = "MonsterPanel"
	gui.ResetOnSpawn = false
	-- Большая круглая кнопка под правый палец, рядом с прыжком
	local hit = Instance.new("TextButton")
	hit.Name = "MonsterAttack"
	hit.Text = "УДАР"
	hit.Font = Enum.Font.GothamBold
	hit.TextSize = 20
	hit.TextColor3 = Color3.new(1, 1, 1)
	hit.BackgroundColor3 = Color3.fromHex("#6B6E75")
	hit.AnchorPoint = Vector2.new(1, 1)
	hit.Position = UDim2.new(1, -108, 1, -62)
	hit.Size = UDim2.fromOffset(96, 96)
	hit:SetAttribute("Live", true)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = hit
	local ring = Instance.new("UIStroke")
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Color = Color3.fromHex("#C9CBD1")
	ring.Thickness, ring.Transparency = 2, 0.6
	ring.Parent = hit
	hit.Visible = false
	hit.Parent = gui
	-- Кнопка захвата слева от удара; пока добыча в лапе, она же бросает
	local take = hit:Clone()
	take.Name, take.Text, take.TextSize = "MonsterGrab", "СХВАТИТЬ", 13
	take.Position, take.Size = UDim2.new(1, -214, 1, -62), UDim2.fromOffset(84, 84)
	take.Parent = gui
	local veil = hit:Clone()
	veil.Name, veil.Text, veil.TextSize = "MonsterHide", "СКРЫТЬСЯ", 10
	veil.Position, veil.Size = UDim2.new(1, -220, 1, -156), UDim2.fromOffset(72, 72)
	veil.Parent = gui
	api.add(gui, player:WaitForChild("PlayerGui"))
	refresh(player)
	api.connect(player:GetAttributeChangedSignal("CaveLevel"), function()
		if state[player].active then
			view(player, true)
		end
	end)
	api.connect(player.CharacterAdded, function()
		release(player)
		local info = state[player] -- после возрождения снова человек
		dropModule(player)
		if info.swapping then
			return -- нового персонажа создал модуль, дальше всё настроит morph
		end
		info.active, info.acting, info.hidden, info.joints, info.skin, info.veiled = false, false, false, {}, nil, nil
		api.camera(player, { FieldOfView = 70 })
		senses(player, false)
		refresh(player)
	end)
end)

for _, name in { "IsDay", "FogAmount", "FogNear" } do
	api.connect(workspace:GetAttributeChangedSignal(name), function()
		for player, info in state do
			if info.active and player.Parent then
				view(player, true)
			end
		end
	end)
end

api.connect(Players.PlayerRemoving, function(player)
	if state[player] then
		release(player)
		if state[player].remote then
			state[player].remote:Destroy()
		end
		state[player] = nil
	end
end)

api.onInput(function(player, kind, value)
	if state[player] and kind == "button" then
		if TOGGLES[value] then
			local info, kind = state[player], TOGGLES[value]
			local same = info.kind == kind
			local ok, err = true, nil
			if info.active then
				ok, err = change(player, false)
			else
				same = false
			end
			if ok and not same then -- выключен или был другой монстр
				ok, err = change(player, true, kind)
			end
			if not ok then
				warn("[Монстр]", err)
			end
		elseif value == "EspToggle" then
			state[player].esp = not state[player].esp
			refresh(player)
		elseif value == "MonsterAttack" then
			attack(player)
		elseif value == "MonsterGrab" then
			grab(player)
		elseif value == "MonsterHide" then
			hide(player, not state[player].hidden)
		end
	elseif state[player] and kind == "key" and value == "F" then
		attack(player)
	elseif state[player] and kind == "key" and value == "G" then
		grab(player)
	elseif state[player] and kind == "key" and value == "H" then
		hide(player, not state[player].hidden)
	end
end)

api.onStop(function()
	for player, info in state do
		if info.active and player.Parent then
			change(player, false)
		end
	end
end)
return "Кнопка превращения готова"
