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
	wendigo = { speed = 80, jump = 170, ram = true, health = 300, howl = pick({ 9113985604 }), growl = pick({ 9113980480 }) },
	locust = locustKind("locust"),
	-- Готовый монстр из чужого модуля: тело, звуки и удар его, движения (src/client/Module), захваты и рывок наши
	organator = { module = "organator", jump = 125, speed = 46, slow = 18, size = 1.25 },
	-- Парящая голова: тело невидимо, голову и иглы ставит live/head.luau, их водит src/client/VrHead
	-- Маленькое летающее жало: деталь и укол в live/stinger.luau, полёт и наводка в src/client/Stinger
	stinger = { float = true, size = 0.45, speed = 38, jump = 95, health = 100, howl = pick({ 9118851498 }), growl = pick({ 9113976170, 9113977085 }) },
	-- Зверь на четырёх лапах: тело и урон в live/beast.luau, бег в src/client/Beast
	beast = { float = true, size = 1, speed = 38, jump = 95, health = 300, howl = pick({ 9113985604 }), growl = pick({ 9113980480 }) },
	spider = { float = true, size = 1, speed = 14, jump = 32, health = 300, howl = LOCUST_GROWLS, growl = LOCUST_GROWLS }, -- live/spider.luau
	harken = { float = true, size = 1, speed = 22, jump = 125, health = 300, howl = pick({ 9113542694, 9113542645 }), growl = pick({ 9113542856, 9113544629 }) }, -- щелчки: live/harken.luau
	head = { float = true, speed = 38, jump = 95, health = 300, howl = pick({ 132283738952435 }), growl = LOCUST_GROWLS },
}
-- MainModule, 2sweett4me: require(MODULE).MorphMonster(имя, монстр) заменяет персонажа целиком
local MODULE = 119819780800418
local MODULE_PROPS = { heart = true, liver = true, lungs = true, brain = true } -- реквизит, виден только в сценах модуля
local HAIR = "locust_body3" -- карточки волос: рисунок прозрачен, только если сама деталь чуть прозрачна
-- Кнопка меню -> вид монстра
local TOGGLES = { MonsterToggle = "wendigo", LocustToggle = "locust", OrganatorToggle = "organator", HeadToggle = "head", StingerToggle = "stinger", BeastToggle = "beast", SpiderToggle = "spider", HarkenToggle = "harken" }
local whisper = pick({ 70525327802740, 126345131543916, 118418749738550, 108563959125577, 90703536163927, 103337369532698, 80809195155515 })
local THUMP = "rbxassetid://365001429"
local AMBIENCE = "rbxassetid://109550779401749"
-- Суставы человека -> кости Locust: удары у обоих монстров одни
local BONES = {
	Root = "LowerTorso", Waist = "MiddleTorso", Neck = "NeckHead",
	LeftShoulder = "UpperArm.L", LeftElbow = "LowerArm.L", LeftWrist = "Needle.L", LeftHip = "UpperLeg.L", LeftKnee = "LowerLeg.L",
	RightShoulder = "UpperArm.R", RightElbow = "LowerArm.R", RightWrist = "Needle.R", RightHip = "UpperLeg.R", RightKnee = "LowerLeg.R",
}

local CAMERA = 0.5 -- люди смотрят от первого лица (camera.luau), камера у них в голове
local BODY = 4 -- половина толщины монстра: его заметят по ближайшему краю
-- Ползунки вендиго в меню: 50 - обычный. Размер 0 - вдвое меньше, 100 - вдвое больше; урон 0 - никакого, 100 - втрое
local TUNES = { WendigoSize = "wendigoSize", WendigoDamage = "wendigoDamage" }
for name in TUNES do
	workspace:SetAttribute(name, 50)
end
local function sizeOf(info)
	return if info.kind == "wendigo" then 2 ^ ((workspace:GetAttribute("WendigoSize") - 50) / 50) else 1
end
local function harm(info, amount)
	return if info.kind == "wendigo" then amount * (workspace:GetAttribute("WendigoDamage") / 50) ^ 1.585 else amount
end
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
local STAB_BACK_LEFT, STAB_HIT_LEFT = mirror(STAB_BACK), mirror(STAB_HIT)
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
		{ STAB_BACK_LEFT, 0.13, "Sine", "InOut", 0.13 }, { STAB_HIT_LEFT, 0.1, "Quad", "In", 0.1, hit = 14, push = 30 },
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
-- Добивание: заносит левую лапу над схваченным и бьёт в голову
local FINISH_BACK = { Waist = { 4, -6, 0 }, Neck = { 20, -4, 0 }, RightShoulder = HOLD.RightShoulder, RightElbow = HOLD.RightElbow, RightWrist = HOLD.RightWrist,
	LeftShoulder = { 158, 0, -18 }, LeftElbow = { 58, 0, 0 }, LeftWrist = { 24, 0, 0 } }
local FINISH_HIT = { Waist = { -16, 14, 0 }, Neck = { -4, -10, 0 }, RightShoulder = HOLD.RightShoulder, RightElbow = HOLD.RightElbow, RightWrist = HOLD.RightWrist,
	LeftShoulder = { 78, 0, 14 }, LeftElbow = { 4, 0, 0 }, LeftWrist = { -18, 0, 0 } }
local HOLD_TIME, THROW_DAMAGE = 12, 20
local GRIP = Vector3.new(3.4, 1.4, -11)
-- Конечности Locust: руки и ноги длиннее (src/client/Reach); RAISE - насколько выше стало тело
local LONG, RAISE = { arm = 1.22, leg = 1.15, needle = 0, foot = 0, tip = 8.6 }, 0.9
-- Прокол: отвёл иглу, согнулся к цели, поднял над землёй. Правую руку на цель наводит Reach
local SKEWER_BACK = body({ 6, -12, 0 }, { 44, -66, 6 }, { -12, -40, 6 }, {
	Waist = { -14, -30, 0 }, Neck = { 14, 30, 0 }, LeftShoulder = { 50, 0, -24 }, LeftElbow = { 50, 0, 0 }, LeftWrist = { 10, 0, 0 },
})
local SKEWER_HIT = body({ -24, 8, 0 }, { 96, -124, 10 }, { 52, -116, 10 }, {
	Waist = { -62, 16, 0 }, Neck = { 64, -14, 0 }, LeftShoulder = { -46, 0, -40, 0.1 }, LeftElbow = { 66, 0, 0, 0.15 }, LeftWrist = { 16, 0, 0, 0.2 },
})
local SKEWER_HOLD = {
	Waist = { 6, 8, 0 }, Neck = { 2, -8, 0 }, LeftShoulder = { 16, 0, -26 }, LeftElbow = { 58, 0, 0 }, LeftWrist = { 12, 0, 0 },
}
local SKEWER_POKE = { Waist = { -10, -22, 0 }, Neck = { 12, 20, 0 } }
-- Позы, у которых есть вариант на корточках: сами они в live/crouch.luau
local LOW = {
	[ROAR] = "ROAR", [STAB_BACK] = "STAB_BACK", [STAB_HIT] = "STAB_HIT", [STAB_AFTER] = "STAB_AFTER",
	[SCYTHE_BACK] = "SCYTHE_BACK", [SCYTHE_HIT] = "SCYTHE_HIT", [SCYTHE_AFTER] = "SCYTHE_AFTER", [IMPALE_BACK] = "IMPALE_BACK",
	[IMPALE_HIT] = "IMPALE_HIT", [IMPALE_STUCK] = "IMPALE_STUCK", [SWING] = "SWING", [TOSS] = "TOSS",
	[SKEWER_BACK] = "SKEWER_BACK", [SKEWER_HIT] = "SKEWER_HIT", [SKEWER_HOLD] = "SKEWER_HOLD", [SKEWER_POKE] = "SKEWER_POKE",
	[STAB_BACK_LEFT] = "STAB_BACK_LEFT", [STAB_HIT_LEFT] = "STAB_HIT_LEFT",
}
-- side, high, far - где висит наколотый (вправо, над землёй, вперёд); stop - с какого расстояния колет
local SKEWER = {
	locust = { side = 1.6, high = 18, far = -14, stop = 13, low = 9.5 }, -- low - высота на корточках
	organator = { side = 3.2, high = 29, far = -24, stop = 21 },
}
local SQUELCH = pick({ 18512264302, 18512270266, 18512265986, 18512268597 })
local SPLAT = pick({ 88105098975797, 82260638071101 })
local MODULE_GRIP = Vector3.new(5.9, 5.7, -17) -- лапа Organator в позе HOLD, посчитано по скелету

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
-- Locust на корточках: по кнопке или под потолком ниже 23.5 (то же правило на экранах, src/client/Rig)
local function crouched(player)
	local info, character = state[player], player.Character
	local root, humanoid = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
	if not info.skin or not root or not humanoid then
		return false
	elseif info.crouch then
		return true
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances, params.RespectCanCollide = { character, if info.held then info.held.model else nil }, true
	local need = 23.5 * info.skin:GetAttribute("Scale") - humanoid.HipHeight - root.Size.Y / 2 + RAISE
	return workspace:Raycast(root.Position, Vector3.new(0, need, 0), params) ~= nil
end
local function pose(player, angles, seconds, style, way)
	local info = state[player]
	if info.active and KINDS[info.kind].module then
		if player.Character then
			player.Character:SetAttribute("Pose", HttpService:JSONEncode({ angles = angles, seconds = seconds, style = style, id = os.clock() }))
		end
	elseif info.skin then
		local turned = {}
		local low = LOW[angles] and shared.LocustLow and crouched(player)
		for name, angle in if low then shared.LocustLow[LOW[angles]] else angles do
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

-- Своё тело остаётся внутри невидимым, поэтому ходьба, камера и урон работают как обычно
local function conceal(info, character)
	info.veiled = {}
	for _, item in character:GetDescendants() do
		if (item:IsA("BasePart") or item:IsA("Decal")) and item.Name ~= "Mist" and not item:FindFirstAncestorOfClass("Tool") then
			info.veiled[item] = item.Transparency
			item.Transparency = 1
		end
	end
end
-- Надеть тело Locust
local function dress(info, template, character, root, humanoid)
	conceal(info, character)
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
	info.skin, info.crouch = skin, false
	local hum = Instance.new("Sound") -- тихий гул рядом с монстром
	hum.Name, hum.SoundId, hum.Looped, hum.Volume, hum.RollOffMaxDistance = "LocustAmbience", AMBIENCE, true, 0.5, 70
	hum:SetAttribute("MonsterPart", true)
	hum.Parent = root
	hum:Play()
	skin:SetAttribute("Long", HttpService:JSONEncode(LONG))
	local aim = Instance.new("ObjectValue")
	aim.Name, aim.Parent = "AimTarget", skin
	info.figure = skin -- на чём стоят атрибуты наведения
end

local function undress(info)
	if info.skin then
		info.skin:Destroy()
		info.skin, info.crouch = nil, false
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
		local hands = info.active and not KINDS[info.kind].float -- у головы свои кнопки (live/head.luau)
		gui.MonsterGrab.Visible = hands and (not info.skin or info.held ~= nil) -- Locust не хватает, только бросает проткнутого
		gui.MonsterGrab.Text = if info.held then "БРОСИТЬ" else "СХВАТИТЬ"
		gui.MonsterFinish.Visible = info.active and info.kind == "wendigo" and info.held ~= nil
		gui.MonsterFinish.BackgroundTransparency = if info.acting then 0.8 else 0.5
		gui.MonsterHead.Visible = info.active and info.held ~= nil and info.held.impaled == true
		gui.MonsterPierce.Visible = foreign and not info.held
		for _, name in { "MonsterHeavy", "MonsterDash", "MonsterRoar" } do
			gui[name].Visible = foreign
		end
		for _, name in { "MonsterAttack", "MonsterHeavy" } do -- с добычей в лапе модуль не бьёт
			gui[name].Relay.Value = if info.held then nil else info.remote
		end
		gui.MonsterGrab.BackgroundTransparency = if info.acting then 0.8 else 0.5
		gui.MonsterHide.Visible = info.active and (hands or player:GetAttribute("MenuOpen") ~= true)
		gui.MonsterHide.Position = if info.kind == "head" then UDim2.new(1, -316, 1, -292) elseif info.kind == "spider" or info.kind == "harken" then UDim2.new(1, -184, 1, -178) else UDim2.new(1, -190, 1, -132) -- у головы там джойстик
		gui.MonsterHide.Text = if info.hidden then "ПОЯВИТЬСЯ" else "СКРЫТЬСЯ"
		gui.MonsterAttack.Visible = hands
		gui.MonsterCrouch.Visible = info.active and info.skin ~= nil
		gui.MonsterCrouch.Text = if info.crouch then "ВСТАТЬ" else "ПРИСЕСТЬ"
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

-- ESP: норы, вырытые лопатой (shovel.luau), видны сквозь землю, у каждой подпись, кто копал
local function burrows(player, sight)
	local balls, signs = {}, {} -- отметка -> шар; нора -> подпись
	while sight.Parent and player.Character do
		local eye = player.Character:FindFirstChild("HumanoidRootPart")
		local zones = game:GetService("ServerStorage"):FindFirstChild("DigZones")
		local shown = state[player] and state[player].esp == true
		local alive, holes = {}, {}
		for _, zone in if zones and shown then zones:GetChildren() else {} do
			alive[zone] = true
			local at, hole = zone:GetAttribute("At"), zone:GetAttribute("Hole")
			if not balls[zone] then
				local ball = Instance.new("SphereHandleAdornment")
				ball.Name, ball.Adornee, ball.AlwaysOnTop, ball.ZIndex = "DigZone", workspace.Terrain, true, 1
				ball.CFrame, ball.Radius = CFrame.new(at), zone:GetAttribute("Wide")
				ball.Color3, ball.Transparency = Color3.fromRGB(255, 150, 40), 0.78
				ball.Parent = sight
				balls[zone] = ball
			end
			holes[hole] = holes[hole] or { sum = Vector3.zero, count = 0, who = zone:GetAttribute("Who") }
			holes[hole].sum += at
			holes[hole].count += 1
		end
		for zone, ball in balls do
			if not alive[zone] then
				ball:Destroy()
				balls[zone] = nil
			end
		end
		for hole, info in holes do
			local sign = signs[hole]
			if not sign then
				local spot = Instance.new("Attachment") -- подписи нужна точка в мире
				spot.Name, spot.Parent = "DigSign", workspace.Terrain
				local card = Instance.new("BillboardGui")
				card.Name, card.Adornee, card.AlwaysOnTop, card.Size = "DigSign", spot, true, UDim2.fromOffset(130, 30)
				local text = Instance.new("TextLabel")
				text.Size, text.BackgroundTransparency, text.Font, text.TextSize = UDim2.fromScale(1, 1), 1, Enum.Font.GothamBold, 11
				text.TextColor3, text.TextStrokeTransparency = Color3.fromRGB(255, 190, 110), 0.4
				text.Parent, card.Parent = card, sight
				sign = { spot = spot, card = card, text = text }
				signs[hole] = sign
			end
			local center = info.sum / info.count
			sign.spot.Position = center
			sign.text.Text = `Нора: {info.who}\n{if eye then math.round((center - eye.Position).Magnitude) else 0} м`
		end
		for hole, sign in signs do
			if not holes[hole] then
				sign.spot:Destroy()
				sign.card:Destroy()
				signs[hole] = nil
			end
		end
		task.wait(0.4)
	end
	for _, sign in signs do
		sign.spot:Destroy()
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
	task.spawn(burrows, player, sight)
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
				local top = workspace:GetAttribute("FogTop")
				if top and fog < 1000 then -- кто стоит выше тумана, видит дальше (тот же расчёт, что в Senses)
					local rise = math.clamp((head.Position.Y / top - 0.25) / 0.85, 0, 1)
					fog *= (9000 / fog) ^ (rise * rise * (3 - 2 * rise))
				end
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

-- Навести иглу: сила 0..1, over - насколько остриё за целью (меньше нуля - отведено)
local function aimAt(info, side, on, over, seconds, part, fast)
	if info.figure then
		info.figure:SetAttribute("Aim" .. side, HttpService:JSONEncode({
			on = on or 0, over = over, seconds = seconds or 0.25, part = part or "body", fast = fast, id = os.clock(),
		}))
	end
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
	if held.impaled then
		aimAt(info, "R", nil)
		aimAt(info, "L", nil)
	end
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
	for name, command in { MonsterAttack = "attack", MonsterHeavy = "attack2" } do
		local button = player.PlayerGui.MonsterPanel[name]
		button.Relay.Value = remote
		button:SetAttribute("Send", if remote then HttpService:JSONEncode({ g = command }) else nil)
	end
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

local moduleStrike -- удар модуля, ниже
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
	-- Крупнее: корень модели должен остаться на земле, поэтому рост ног считаем по его новому месту
	local settings, form = KINDS[kind], character:FindFirstChildOfClass("Humanoid")
	local trunk = character:FindFirstChild("HumanoidRootPart")
	character:ScaleTo(character:GetScale() * settings.size)
	if trunk and character:FindFirstChild("RootPart") then
		form.HipHeight = -trunk.CFrame:PointToObjectSpace(character.RootPart.Position).Y - trunk.Size.Y / 2
	end
	-- Модуль сам ставит скорость (13, во время удара 2): переводим её в свою
	local function pace()
		local speed = form.WalkSpeed
		if speed > 0 and speed ~= settings.speed and speed ~= settings.slow then
			form.WalkSpeed = if speed < 10 and os.clock() > (info.free or 0) then settings.slow else settings.speed
		end
	end
	pace()
	form:GetPropertyChangedSignal("WalkSpeed"):Connect(pace)
	-- После удара о землю модуль закрепляет монстра на 3,6 секунды и не даёт поворачиваться: снимаем сразу
	local function loose()
		if os.clock() < (info.free or 0) then
			if trunk and trunk.Anchored then
				trunk.Anchored = false
				trunk:SetNetworkOwner(player)
			end
			form.AutoRotate = true
		end
	end
	if trunk then
		trunk:GetPropertyChangedSignal("Anchored"):Connect(loose)
	end
	form:GetPropertyChangedSignal("AutoRotate"):Connect(function()
		if not form.AutoRotate and trunk and os.clock() < (info.free or 0) then
			loose()
		end
	end)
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
	local aim = Instance.new("ObjectValue")
	aim.Name, aim.Parent = "AimTarget", character
	info.figure = character
	character:AddTag("LeapRig")
	form.UseJumpPower, form.JumpPower = true, settings.jump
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
	remote.OnServerEvent:Connect(function(_, command)
		if type(command) == "table" and player.Character == character then
			moduleStrike(player, command.g == "attack2")
		end
	end)
	setRelay(player, remote)
	api.camera(player, { FieldOfView = 90 })
	player:SetAttribute("IsMonster", true)
	senses(player, true)
	refresh(player)
	return true
end

local function change(player, active, kind)
	local info = state[player]
	if active and player:GetAttribute("KnifeOn") then -- с ножом тело R6, а монстру нужно обычное: live/knife.luau его вернёт
		player:SetAttribute("KnifeOff", true)
		local limit = os.clock() + 5
		while player:GetAttribute("KnifeOff") and os.clock() < limit do
			task.wait()
		end
	end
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
	if character:FindFirstChild("DogServer") then -- модуль заменил персонажа целиком: своё тело возвращаем и перед другим монстром
		local ground, facing = placeOf(humanoid, root)
		player:SetAttribute("StayPut", true) -- cave.luau не переносит на место появления
		player:LoadCharacter()
		player:SetAttribute("StayPut", nil)
		task.wait(0.4)
		character = player.Character
		humanoid, root = character and character:FindFirstChildOfClass("Humanoid"), character and character:FindFirstChild("HumanoidRootPart")
		if root then
			putBack(character, ground, facing)
		end
		if not active then
			return true
		elseif not root or not humanoid then
			return false, "тело не вернулось"
		end
	end
	info.busy = true
	release(player)
	burst(root)
	if active then
		info.original, info.kind = humanoid:GetAppliedDescription(), kind
	end
	local locustNow = KINDS[info.kind].body ~= nil or KINDS[info.kind].float ~= nil
	info.active = false
	undress(info)
	info.figure = nil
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
		character:ScaleTo(if KINDS[info.kind].float then KINDS[info.kind].size or 1 else SCALE * sizeOf(info)) -- у головы тело обычное, спрятано внутри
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
	if active and traits.float then
		conceal(info, character)
		if info.kind ~= "spider" and info.kind ~= "harken" then -- у паука свои, в src/shared/Spider
			sound(root, traits.howl(), 2)
		end
		api.camera(player, { FieldOfView = 90, Shake = 1.5 })
		task.spawn(function() -- бормочет, пока не прячется
			while info.active and info.kind == "head" and root.Parent do
				task.wait(8 + math.random() * 9)
				if info.active and info.kind == "head" and not info.hidden and root.Parent then
					sound(root, whisper(), 1.2)
				end
			end
		end)
	elseif active and locustNow then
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
local moduleSound, snarl -- ниже
local function voice(info, character, root, volume)
	local growl = KINDS[info.kind].growl
	if growl then
		sound(root, growl(), volume)
	else
		snarl(info, character, root, { "Roar1", "Roar2", "Roar3" })
	end
end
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

-- Вендиго на бегу сбивает с ног всех, в кого врезался, а после высокого прыжка тяжело приземляется
local RAM_SPEED, RAM_DAMAGE = 45, 15
local rammed = setmetatable({}, { __mode = "k" }) -- когда сбит в последний раз
local function knock(model, humanoid, body, way, amount, force) -- force - скорость броска, обычно 75
	local owner = Players:GetPlayerFromCharacter(model)
	humanoid.Sit, humanoid.PlatformStand = false, true
	if not body.Anchored then
		body:SetNetworkOwner(nil) -- пока летит, движение считает сервер
	end
	body.AssemblyLinearVelocity = way * (force or 75) + Vector3.new(0, 48 + math.max((force or 75) - 75, 0) * 0.25, 0)
	body.AssemblyAngularVelocity = way:Cross(Vector3.yAxis) * -9
	humanoid:TakeDamage(amount)
	task.delay(1.6 + math.max((force or 75) - 75, 0) / 220, function()
		if humanoid.Parent and body.Parent and humanoid.Health > 0 and body.AssemblyRootPart == body then
			local _, yaw = body.CFrame:ToOrientation()
			body.CFrame = CFrame.new(body.Position + Vector3.new(0, 2, 0)) * CFrame.Angles(0, yaw, 0) -- поднимается на ноги, а не остаётся лежать
			body.AssemblyAngularVelocity = Vector3.zero
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			if not body.Anchored then
				if owner and owner.Parent then
					body:SetNetworkOwner(owner)
				else
					body:SetNetworkOwnershipAuto()
				end
			end
		end
	end)
end
local function charge(player, info)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	local velocity = root.AssemblyLinearVelocity
	-- Прыжок и приземление
	if velocity.Y > 90 and not info.leaping then
		info.leaping, info.drop = true, 0
		sound(root, KINDS[info.kind].growl(), 1.4)
	elseif info.leaping then
		info.drop = math.min(info.drop, velocity.Y)
		if info.drop < -40 and velocity.Y > -10 then
			info.leaping = false
			dust(root)
			sound(root, THUMP, 1.2)
			api.camera(player, { Shake = 2 })
		end
	end
	local flat = velocity * Vector3.new(1, 0, 1)
	if flat.Magnitude < RAM_SPEED then
		return
	end
	local way = flat.Unit
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = { character }
	local stand = humanoid.HipHeight + root.Size.Y / 2
	local middle = root.Position + way * (4 * sizeOf(info) + flat.Magnitude * 0.04) - Vector3.new(0, stand / 2 - 2, 0)
	for _, part in workspace:GetPartBoundsInBox(CFrame.lookAlong(middle, way), Vector3.new(10 * sizeOf(info), stand + 6, 9 * sizeOf(info)), params) do
		local model = part:FindFirstAncestorOfClass("Model")
		local target = model and model:FindFirstChildOfClass("Humanoid")
		local body = model and model:FindFirstChild("HumanoidRootPart")
		if part:GetAttribute("Barrier") and shared.Barriers and shared.Barriers.smash(model, way, flat.Magnitude) then
			api.camera(player, { Shake = 0.9 })
			root.AssemblyLinearVelocity = velocity -- барьер не останавливает
		end
		if target and body and target.Health > 0 and body.AssemblyRootPart == body and not model:GetAttribute("Pinned") and not model:FindFirstChildOfClass("ForceField") and os.clock() - (rammed[model] or 0) > 2 then
			rammed[model] = os.clock()
			sound(body, THUMP, 0.9)
			api.camera(player, { Shake = 0.9 })
			knock(model, target, body, way, harm(info, RAM_DAMAGE))
		end
	end
end
api.connect(game:GetService("RunService").Heartbeat, function()
	for player, info in state do
		if info.active and KINDS[info.kind].ram and not info.busy then
			charge(player, info)
		end
	end
end)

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
local function lunge(root, speed, seconds)
	local spot, force = Instance.new("Attachment"), Instance.new("LinearVelocity")
	spot.Parent = root
	force.Attachment0, force.MaxForce = spot, 1e6
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	force.PrimaryTangentAxis, force.SecondaryTangentAxis = Vector3.xAxis, Vector3.zAxis
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.PlaneVelocity = Vector2.new(root.CFrame.LookVector.X, root.CFrame.LookVector.Z) * speed
	force.Parent = spot
	Debris:AddItem(spot, seconds or 0.16)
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

local prey, skewer, poke, seize, finish -- ниже
local function attack(player)
	local info = state[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not info.active or KINDS[info.kind].float or not root or not humanoid or humanoid.Health <= 0 or info.acting then
		return
	end
	if info.held then
		if info.held.impaled then
			poke(player, false)
		elseif info.kind == "wendigo" then
			finish(player, false)
		end
		return
	end
	if KINDS[info.kind].module then
		hide(player, false) -- бьёт сам модуль, команду ему шлёт кнопка
		return
	end
	hide(player, false)
	if info.skin then
		local model = prey(character, root)
		if model then
			skewer(player, info, character, humanoid, root, model)
		else
			locustAttack(player, info, character, root)
		end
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
	strikeAhead(character, root, harm(info, 35), sizeOf(info))
end

-- Organator высокий: ищем от земли до пояса, а не вокруг корня
local function bodyBox(root, humanoid, far, wide)
	local stand = humanoid.HipHeight + root.Size.Y / 2
	return root.CFrame * CFrame.new(0, 4 - stand / 2, -far / 2 - 1), Vector3.new(wide, stand + 12, far + 6)
end
function moduleSound(character, root, name, volume)
	local source = character:FindFirstChild("DogServer")
	source = source and source:FindFirstChild(name, true)
	if source and source:IsA("Sound") then
		local copy = source:Clone()
		copy.Volume = volume or copy.Volume
		copy.Parent = root
		copy:Play()
		Debris:AddItem(copy, 8)
		return copy
	end
	return nil
end
-- Рык при ударе; прежний обрывается, чтобы при удержании кнопки они не накладывались
function snarl(info, character, root, names)
	if info.snarl then
		info.snarl:Destroy()
	end
	info.snarl = moduleSound(character, root, names[math.random(#names)], 2.2)
	if info.snarl then
		info.snarl.PlaybackSpeed *= 0.9 + math.random() * 0.2
	end
end

-- Одна команда модуля - наш взмах. Урон и звуки даёт модуль, а мы добиваем то, до чего он не достал из-за роста.
function moduleStrike(player, heavy)
	local info, character = state[player], player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not info.active or not root or not humanoid or humanoid.Health <= 0 or info.acting or info.held then
		return
	end
	hide(player, false)
	info.acting = true
	if heavy then -- модуль долго держит замедление каждый кадр: удар о землю монстра не останавливает
		info.free = os.clock() + 6
		humanoid.WalkSpeed = KINDS[info.kind].speed
	end
	info.combo = if os.clock() - info.lastHit > 3 then 1 else info.combo % 2 + 1
	local strike = if heavy then STRIKES[3] else STRIKES[info.combo]
	local wait = if heavy then 0.75 else 0.38
	refresh(player)
	snarl(info, character, root, if heavy then { "Roar1", "Roar3" } else { "bark1", "bark2" })
	pose(player, strike.back, wait - 0.04, "Quad")
	task.wait(wait)
	pose(player, strike.hit, 0.16, "Quad")
	task.wait(0.17)
	info.lastHit = os.clock()
	if info.active and root.Parent then
		pose(player, strike.after, 0.18)
		api.camera(player, { Shake = if heavy then 3 else 0.8 })
		if heavy then
			dust(root)
		end
		local params = OverlapParams.new()
		params.FilterDescendantsInstances = { character }
		local at, size = bodyBox(root, humanoid, if heavy then 30 else 24, if heavy then 34 else 24)
		local hit = {}
		for _, part in workspace:GetPartBoundsInBox(at, size, params) do
			local model = part:FindFirstAncestorOfClass("Model")
			local victim = model and model:FindFirstChildOfClass("Humanoid")
			if victim and not hit[victim] and victim.Health > 0 then
				hit[victim] = true
				victim:TakeDamage(100)
			end
		end
	end
	if heavy then -- после удара о землю сразу можно действовать; поза вернётся сама, если не начат новый удар
		info.acting = false
		refresh(player)
		local mark = info.lastHit
		task.wait(0.15)
		if info.active and not info.acting and not info.held and info.lastHit == mark then
			pose(player, {}, 0.3)
		end
		return
	end
	task.wait(0.2)
	if info.active then
		pose(player, {}, 0.4)
	end
	task.wait(0.2)
	info.acting = false
	refresh(player)
end

local ROAR_POSE = {
	Root = { 8, 0, 0 }, Waist = { 22, 0, 0, 0.1 }, Neck = { 30, 0, 0, 0.25 },
	LeftShoulder = { -34, 0, -62, 0.1 }, LeftElbow = { 58, 0, 0, 0.2 }, LeftWrist = { 24, 0, 0, 0.3 },
	RightShoulder = { -34, 0, 62, 0.1 }, RightElbow = { 58, 0, 0, 0.2 }, RightWrist = { 24, 0, 0, 0.3 },
}
local DASH_POSE = {
	Root = { -14, 0, 0 }, Waist = { -34, 0, 0 }, Neck = { 40, 0, 0 },
	LeftShoulder = { 70, 0, -14 }, LeftElbow = { 30, 0, 0 }, LeftWrist = { 14, 0, 0 },
	RightShoulder = { 70, 0, 14 }, RightElbow = { 30, 0, 0 }, RightWrist = { 14, 0, 0 },
}
local function special(player, name)
	local info, character = state[player], player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not info.active or not KINDS[info.kind].module or not root or info.acting or os.clock() < (info.rest or 0) then
		return
	end
	hide(player, false)
	info.acting = true
	refresh(player)
	if name == "dash" then
		info.rest = os.clock() + 2.5
		pose(player, DASH_POSE, 0.15, "Quad")
		moduleSound(character, root, "dash")
		lunge(root, 150, 0.4)
		task.wait(0.5)
	else
		info.rest = os.clock() + 4
		pose(player, GATHER, 0.35, "Quad")
		task.wait(0.35)
		pose(player, ROAR_POSE, 0.25, "Quad")
		moduleSound(character, root, "Roar" .. math.random(3), 3)
		for _, other in Players:GetPlayers() do -- дрожит у всех, кто рядом
			local near = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
			if near and (near.Position - root.Position).Magnitude < 140 then
				api.camera(other, { Shake = 3 })
			end
		end
		task.wait(1.5)
	end
	if info.active then
		pose(player, if info.held then (if info.held.impaled then SKEWER_HOLD else HOLD) else {}, 0.4)
	end
	task.wait(0.2)
	info.acting = false
	refresh(player)
end

-- Ближайший живой перед монстром. Поднятый навстречу щит (live/shield.luau) не даёт схватить.
function prey(character, root, humanoid, wide)
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = { character }
	local best, distance = nil, math.huge
	local at, size = root.CFrame * CFrame.new(0, 0, -11 * (wide or 1)), Vector3.new(20, 24, 24) * (wide or 1)
	if humanoid then
		at, size = bodyBox(root, humanoid, 28, 24)
	end
	for _, part in workspace:GetPartBoundsInBox(at, size, params) do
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
	if info.held and info.held.impaled then
		pose(player, SWING, 0.26, "Quad")
		aimAt(info, "R", 0.35, 5, 0.24)
		task.wait(0.28)
		aimAt(info, "R", 0, 5, 0.12)
		pose(player, TOSS, 0.14, "Quad")
	elseif info.skin then
		act(player, { clip = "jumpscare", from = 2.75, to = 4, rate = 1.6, fade = 0.12, upper = true })
		task.wait(0.32)
	else
		pose(player, SWING, 0.3, "Quad")
		task.wait(0.32)
		pose(player, TOSS, 0.14, "Quad")
	end
	if KINDS[info.kind].growl then
		sound(root, KINDS[info.kind].growl(), 1.5)
	else
		moduleSound(character, root, "letgo", 2)
	end
	task.wait(0.1)
	local held = info.held
	if held and root.Parent then
		release(player, root.CFrame.LookVector * 85 + Vector3.new(0, 42, 0))
		held.humanoid:TakeDamage(harm(info, THROW_DAMAGE))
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
	if not info.active or KINDS[info.kind].float or info.busy or info.acting or not (root and humanoid) or humanoid.Health <= 0 then
		return
	end
	if info.held then
		throw(player, character, root)
		return
	end
	if info.skin then
		return
	end
	hide(player, false)
	info.acting = true
	refresh(player)
	local foreign = KINDS[info.kind].module ~= nil
	if foreign then
		moduleSound(character, root, "grabattempt" .. math.random(2), 2)
	else
		sound(root, KINDS[info.kind].growl(), 1.2)
	end
	pose(player, REACH, 0.22, "Quad")
	task.wait(0.24)
	local model = info.active and root.Parent and prey(character, root, if foreign then humanoid else nil, sizeOf(info))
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
			then Vector3.new(0, RAISE + 11.2 * size - humanoid.HipHeight - root.Size.Y / 2, -5.8 * size)
			else GRIP * sizeOf(info)
		weld.C0 = CFrame.new(grip) * CFrame.Angles(0, math.pi, 0)
		if foreign then -- с земли добыча поднимается вслед за лапой
			local goal = CFrame.new(MODULE_GRIP) * CFrame.Angles(0, math.pi, 0)
			weld.C0 = root.CFrame:ToObjectSpace(body.CFrame)
			game:GetService("TweenService"):Create(weld, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { C0 = goal }):Play()
		end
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

-- Взять живого: обмяк, держится за корень монстра там, где сейчас находится. Дальше его двигает сварка held.weld
function seize(player, root, humanoid, model, more)
	local info = state[player]
	local body, target = model.HumanoidRootPart, model:FindFirstChildOfClass("Humanoid")
	local held = { model = model, root = body, humanoid = target, light = {} }
	for name, value in more do
		held[name] = value
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and not part.Massless then
			part.Massless = true
			held.light[part] = true
		end
	end
	target.Sit, target.PlatformStand = false, true
	root.RootPriority = 100
	held.weld = Instance.new("Weld")
	held.weld.Name = "MonsterGrip"
	held.weld.Part0, held.weld.Part1 = root, body
	held.weld.C0 = root.CFrame:ToObjectSpace(body.CFrame)
	held.weld.Parent = root
	if not root.Anchored then
		root:SetNetworkOwner(player)
	end
	info.held = held
	local limit = os.clock() + 20
	task.spawn(function() -- погиб, вышел из игры или монстр устал держать
		while info.held == held do
			if target.Health <= 0 or not body:IsDescendantOf(workspace) or os.clock() > limit then
				release(player)
				if info.active then
					pose(player, {}, 0.5)
				end
			end
			task.wait(0.1)
		end
	end)
	return held
end

-- Наколотого можно колоть левой иглой: в тело (20) или в голову (сразу насмерть)
local function bleed(part, count)
	local spray = Instance.new("ParticleEmitter")
	spray.Texture, spray.LightInfluence = "rbxasset://textures/particles/smoke_main.dds", 0.4
	spray.Color = ColorSequence.new(Color3.fromRGB(120, 6, 10))
	spray.Size, spray.Transparency = NumberSequence.new(1, 0.2), NumberSequence.new(0.05, 1)
	spray.Lifetime, spray.Speed = NumberRange.new(0.4, 1), NumberRange.new(8, 24)
	spray.SpreadAngle, spray.Acceleration, spray.Rate = Vector2.new(180, 180), Vector3.new(0, -50, 0), 0
	spray.Parent = part
	task.delay(0.05, function()
		spray:Emit(count)
	end)
	Debris:AddItem(spray, 2)
end

-- Голова лопается: брызги, красная волна, ошмётки, лужи под телом
local function headBurst(model, head)
	local center = head.Position
	local spot = Instance.new("Part")
	spot.Name, spot.Shape, spot.Material, spot.Color = "HeadBurst", Enum.PartType.Ball, Enum.Material.Neon, Color3.fromRGB(150, 10, 14)
	spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch, spot.CastShadow = true, false, false, false, false
	spot.Size, spot.Transparency, spot.Position = Vector3.one, 0.3, center
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Parent = Color3.fromRGB(255, 40, 30), 30, 7, spot
	spot.Parent = workspace
	local TweenService = game:GetService("TweenService")
	TweenService:Create(spot, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * 11, Transparency = 1 }):Play()
	TweenService:Create(light, TweenInfo.new(0.4), { Brightness = 0 }):Play()
	Debris:AddItem(spot, 6)
	bleed(spot, 150)
	bleed(spot, 90)
	sound(spot, SPLAT(), 3)
	sound(spot, "rbxassetid://75432133026860", 2)
	head.Transparency = 1
	for _, item in model:GetDescendants() do
		if (item:IsA("Decal") or item:IsA("BasePart")) and item:IsDescendantOf(head) then -- и прежняя голова из live/skins.luau
			item.Transparency = 1
		elseif item:IsA("Accessory") then
			local handle = item:FindFirstChild("Handle")
			if handle and (handle.Position - center).Magnitude < 2.5 then
				handle.Transparency = 1
			end
		end
	end
	for index = 1, 10 do
		local bit = Instance.new("Part")
		bit.Name, bit.Color, bit.Material = "HeadBit", Color3.fromRGB(math.random(80, 130), 6, 10), Enum.Material.SmoothPlastic
		bit.Size, bit.CanTouch, bit.CanQuery = Vector3.one * (math.random(15, 45) / 100), false, false
		bit.CFrame = CFrame.new(center) * CFrame.Angles(index, index * 2, 0)
		bit.Parent = workspace
		bit.AssemblyLinearVelocity = Vector3.new(math.random(-28, 28), math.random(12, 42), math.random(-28, 28))
		Debris:AddItem(bit, 6)
	end
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain, workspace.Baseplate }
	for _ = 1, 5 do
		local hit = workspace:Raycast(center + Vector3.new(math.random(-6, 6), 0, math.random(-6, 6)), Vector3.new(0, -60, 0), params)
		if hit then
			local wide = math.random(20, 55) / 10
			local pool = Instance.new("Part")
			pool.Name, pool.Shape, pool.Material, pool.Color = "HeadBlood", Enum.PartType.Cylinder, Enum.Material.Glass, Color3.fromRGB(85, 4, 8)
			pool.Anchored, pool.CanCollide, pool.CanQuery, pool.CanTouch, pool.CastShadow = true, false, false, false, false
			pool.Size, pool.CFrame = Vector3.new(0.12, 0.4, 0.4), CFrame.lookAlong(hit.Position + hit.Normal * 0.05, hit.Normal) * CFrame.Angles(0, math.pi / 2, 0)
			pool.Parent = workspace
			TweenService:Create(pool, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.4), { Size = Vector3.new(0.12, wide, wide) }):Play()
			Debris:AddItem(pool, 11)
		end
	end
end

shared.MonsterFx = { headBurst = headBurst, bleed = bleed, sound = sound, splat = SPLAT, growl = LOCUST_GROWLS, knock = knock, dust = dust, roar = KINDS.beast.growl, lunge = lunge, poses = { strikes = STRIKES, gather = GATHER, roar = ROAR_POSE, dash = DASH_POSE } } -- нужны live/head.luau и live/beast.luau
function poke(player, head)
	local info, character = state[player], player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local held, figure = info.held, info.figure
	if not info.active or not held or not held.impaled or not figure or not root or info.acting then
		return
	end
	info.acting = true
	refresh(player)
	local part = if head then "head" else "body"
	local back, thrust = if head then 0.85 else 0.18, if head then 0.24 else 0.09 -- в голову бьёт медленно, с замахом
	aimAt(info, "L", 1, if head then -8 else -5, back, part)
	pose(player, SKEWER_HOLD, back)
	if head then
		voice(info, character, root, 1.6)
	end
	task.wait(back + 0.03)
	aimAt(info, "L", 1, 3.5, thrust, part, true)
	pose(player, SKEWER_POKE, thrust, "Quad")
	task.wait(thrust + 0.01)
	if info.held == held and info.figure == figure and held.root.Parent then
		local spot = head and held.model:FindFirstChild("Head") or held.root
		sound(held.root, SQUELCH(), 2)
		bleed(spot, if head then 70 else 30)
		api.camera(player, { Shake = if head then 1.8 else 0.8 })
		if head then
			task.wait(0.15) -- игла миг стоит в голове, потом взрыв
			if spot.Parent then
				headBurst(held.model, spot)
				api.camera(player, { Shake = 2.5 })
			end
			held.humanoid.Health = 0
		else
			held.humanoid:TakeDamage(20)
		end
	end
	task.wait(if head then 0.4 else 0.06)
	aimAt(info, "L", if info.held then 1 else 0, -4, 0.14, part)
	task.wait(0.14)
	aimAt(info, "L", 0, -4, 0.25, part)
	if info.figure == figure then
		pose(player, if info.held then SKEWER_HOLD else {}, 0.3)
	end
	info.acting = false
	refresh(player)
end

-- Вендиго бьёт схваченного левой лапой: deadly - в голову насмерть, иначе обычный удар с уроном из ползунка
function finish(player, deadly)
	local info, character = state[player], player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local held = info.held
	if not info.active or info.kind ~= "wendigo" or not held or not root or info.acting then
		return
	end
	info.acting = true
	refresh(player)
	local back = if deadly then 0.5 else 0.24
	pose(player, FINISH_BACK, back, "Quad", "Out")
	sound(root, if deadly then KINDS.wendigo.howl() else KINDS.wendigo.growl(), if deadly then 2 else 1.4)
	task.wait(back + 0.04)
	pose(player, FINISH_HIT, 0.12, "Quad")
	task.wait(0.12)
	if info.active and info.held == held and held.root.Parent and held.humanoid.Health > 0 then
		local head = held.model:FindFirstChild("Head")
		sound(held.root, SQUELCH(), 2.5)
		bleed(head or held.root, if deadly then 90 else 40)
		api.camera(player, { Shake = if deadly then 2.5 else 1 })
		if deadly then
			if head then
				headBurst(held.model, head)
			end
			held.humanoid.Health = 0
			task.wait(0.5) -- миг держит тело, потом роняет
			if info.held == held then
				release(player, root.CFrame.LookVector * 14)
			end
		else
			held.humanoid:TakeDamage(harm(info, 35))
		end
	end
	if info.active then
		pose(player, if info.held then HOLD else {}, 0.35)
	end
	task.wait(0.3)
	info.acting = false
	refresh(player)
end

-- Удар Locust по цели: игла входит в тело под прямым углом, затем поднимает его
function skewer(player, info, character, humanoid, root, model)
	local figure, place, victim = info.figure, SKEWER[info.kind], model:FindFirstChild("HumanoidRootPart")
	info.acting = true
	refresh(player)
	local toward = (victim.Position - root.Position) * Vector3.new(1, 0, 1)
	if toward.Magnitude > 1 then
		character:PivotTo(CFrame.lookAlong(root.Position, toward.Unit) * root.CFrame:ToObjectSpace(character:GetPivot()))
	end
	figure.AimTarget.Value = model
	voice(info, character, root, 1.5)
	pose(player, SKEWER_BACK, 0.3, "Quad", "Out")
	aimAt(info, "R", 0.85, -7, 0.3)
	task.wait(0.32)
	if info.figure ~= figure or not root.Parent then
		return
	end
	local gap = ((victim.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude
	if gap > place.stop + 2 then
		lunge(root, math.min((gap - place.stop) / 0.16, 90))
	end
	pose(player, SKEWER_HIT, 0.17, "Quad", "In")
	aimAt(info, "R", 1, 4.5, 0.17, "body", true)
	task.wait(0.19)
	local target = model:FindFirstChildOfClass("Humanoid")
	local near = victim.Parent and ((victim.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude < place.stop + 12
	info.lastHit = os.clock()
	if info.figure == figure and near and target and target.Health > 0 and not model:FindFirstChildOfClass("ForceField") then
		sound(victim, SQUELCH(), 2.5)
		sound(victim, "rbxassetid://9125652443", 1.5) -- Male Scream Short, ProSoundEffects
		bleed(victim, 45)
		api.camera(player, { Shake = 1.4 })
		target:TakeDamage(35)
		if target.Health > 0 then
			local stand = humanoid.HipHeight + root.Size.Y / 2
			seize(player, root, humanoid, model, { impaled = true })
			task.wait(0.14)
			local held = info.held
			if held and held.model == model then
				held.hang = function(seconds) -- над землёй, а на корточках ниже: под потолком
					held.low = crouched(player) and place.low ~= nil
					local goal = CFrame.new(place.side, (if held.low then place.low else place.high) - stand, place.far) * CFrame.Angles(0, math.pi, 0)
					game:GetService("TweenService"):Create(held.weld, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { C0 = goal }):Play()
					pose(player, SKEWER_HOLD, seconds, "Quad")
				end
				held.hang(0.5)
				task.wait(0.45)
			end
		end
	else
		api.camera(player, { Shake = 0.5 })
	end
	if info.figure == figure and not info.held then
		aimAt(info, "R", 0, 4, 0.35)
		pose(player, {}, 0.4)
		task.wait(0.2)
	end
	info.acting = false
	refresh(player)
end

-- Кнопка «ПРОТКНУТЬ» у Organator: обычный удар у него остаётся от модуля
local function pierceAhead(player)
	local info, character = state[player], player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not info.active or not info.figure or not SKEWER[info.kind] or not root or not humanoid or humanoid.Health <= 0 or info.acting or info.held then
		return
	end
	hide(player, false)
	local model = prey(character, root, humanoid)
	if model then
		skewer(player, info, character, humanoid, root, model)
	else -- рядом никого: колет воздух
		info.acting = true
		refresh(player)
		voice(info, character, root, 1.5)
		pose(player, STAB_BACK, 0.32, "Quad", "Out")
		task.wait(0.34)
		pose(player, STAB_HIT, 0.13, "Quad", "In")
		task.wait(0.3)
		pose(player, {}, 0.35)
		task.wait(0.15)
		info.acting = false
		refresh(player)
	end
end

local function crouch(player)
	local info = state[player]
	if info.active and info.skin then
		info.crouch = not info.crouch
		info.skin:SetAttribute("Crouch", info.crouch or nil)
		refresh(player)
	end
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
	hit.TextSize = 16
	hit.TextColor3 = Color3.new(1, 1, 1)
	hit.BackgroundColor3 = Color3.fromHex("#6B6E75")
	hit.AnchorPoint = Vector2.new(1, 1)
	hit.Position = UDim2.new(1, -104, 1, -62)
	hit.Size = UDim2.fromOffset(74, 74)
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
	local relay = Instance.new("ObjectValue") -- сюда кладётся RemoteEvent модуля, см. src/client/Module
	relay.Name = "Relay"
	-- Кнопка захвата слева от удара; пока добыча в лапе, она же бросает
	local take = hit:Clone()
	take.Name, take.Text, take.TextSize = "MonsterGrab", "СХВАТИТЬ", 10
	take.Position, take.Size = UDim2.new(1, -186, 1, -62), UDim2.fromOffset(62, 62)
	take.Parent = gui
	local veil = hit:Clone()
	veil.Name, veil.Text, veil.TextSize = "MonsterHide", "СКРЫТЬСЯ", 8
	veil.Position, veil.Size = UDim2.new(1, -190, 1, -132), UDim2.fromOffset(54, 54)
	veil.Parent = gui
	-- Способности organator: ряд слева и дуга над прыжком
	for _, info in {
		{ "MonsterFinish", "ДОБИТЬ", UDim2.new(1, -256, 1, -62), 62, 11 },
		{ "MonsterHead", "В ГОЛОВУ", UDim2.new(1, -256, 1, -62), 62, 9 },
		{ "MonsterPierce", "ПРОТКНУТЬ", UDim2.new(1, -256, 1, -62), 62, 9 }, { "MonsterRoar", "РЫК", UDim2.new(1, -252, 1, -132), 54, 11 },
		{ "MonsterCrouch", "ПРИСЕСТЬ", UDim2.new(1, -118, 1, -146), 54, 8 }, { "MonsterDash", "РЫВОК", UDim2.new(1, -118, 1, -146), 54, 10 }, { "MonsterHeavy", "О ЗЕМЛЮ", UDim2.new(1, -44, 1, -142), 54, 9 },
	} do
		local item = hit:Clone()
		item.Name, item.Text, item.Position, item.Size, item.TextSize = info[1], info[2], info[3], UDim2.fromOffset(info[4], info[4]), info[5]
		item.Parent = gui
	end
	relay:Clone().Parent, relay.Parent = gui.MonsterHeavy, hit
	api.add(gui, player:WaitForChild("PlayerGui"))
	refresh(player)
	-- Просьба о превращении из другого изменения (live/possess.luau): имя монстра или "human"
	api.connect(player:GetAttributeChangedSignal("Become"), function()
		local kind = player:GetAttribute("Become")
		if kind then
			player:SetAttribute("Become", nil)
			local ok, err = change(player, KINDS[kind] ~= nil, if KINDS[kind] then kind else nil)
			if not ok then
				warn("[Монстр]", err)
			end
		end
	end)
	api.connect(player:GetAttributeChangedSignal("MenuOpen"), function()
		refresh(player)
	end)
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
		info.active, info.acting, info.hidden, info.joints, info.skin, info.veiled, info.figure, info.crouch = false, false, false, {}, nil, nil, nil, false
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
		elseif value == "MonsterHead" then
			poke(player, true)
		elseif value == "MonsterFinish" then
			finish(player, true)
		elseif value == "MonsterPierce" then
			pierceAhead(player)
		elseif value == "MonsterDash" then
			special(player, "dash")
		elseif value == "MonsterRoar" then
			special(player, "roar")
		elseif value == "MonsterCrouch" then
			crouch(player)
		elseif value == "MonsterHide" then
			hide(player, not state[player].hidden)
		end
	elseif state[player] and kind == "key" and value == "F" then
		attack(player)
	elseif state[player] and kind == "key" and value == "G" then
		grab(player)
	elseif state[player] and kind == "key" and value == "H" then
		hide(player, not state[player].hidden)
	elseif state[player] and kind == "key" and value == "C" then
		crouch(player)
	end
end)

-- Ползунки размера и урона: действуют сразу и запоминаются
local store = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local unsaved, touched = {}, {}
local function resize(player, info)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not info.active or info.busy or info.kind ~= "wendigo" or not root or not humanoid then
		return
	end
	local goal = SCALE * sizeOf(info)
	if math.abs(character:GetScale() - goal) < 0.01 then
		return
	end
	local mist, stand = character:FindFirstChild("Mist"), humanoid.HipHeight + root.Size.Y / 2
	if mist then
		mist.Parent = nil
	end
	character:ScaleTo(goal)
	local rise = humanoid.HipHeight + root.Size.Y / 2 - stand
	if rise > 0 then -- вырос: поднимаем, чтобы не ушёл ногами в землю
		character:PivotTo(character:GetPivot() + Vector3.new(0, rise, 0))
	end
	if mist then
		mist.CFrame = root.CFrame * CFrame.new(0, 3, 0)
		mist.Parent = character
	end
	if info.held then
		info.held.weld.C0 = CFrame.new(GRIP * sizeOf(info)) * CFrame.Angles(0, math.pi, 0)
	end
end
api.onInput(function(player, kind, value)
	local name, amount = value:match("^(%a+)=(%d+)$")
	if state[player] and kind == "button" and name and TUNES[name] then
		unsaved[name], touched[name] = true, true
		workspace:SetAttribute(name, math.clamp(tonumber(amount) or 50, 0, 100))
	end
end)
-- ESP тоже помнится между серверами
local espWanted = true
api.onInput(function(player, kind, value)
	if state[player] and kind == "button" and value == "EspToggle" then
		touched.esp = true
		task.defer(function() -- после обработчика кнопки, который выше
			if state[player] then
				espWanted, unsaved.esp = state[player].esp, true
			end
		end)
	end
end)
api.spawn(function()
	local known, esp = pcall(store.GetAsync, store, "esp")
	if known and type(esp) == "boolean" and not touched.esp then
		espWanted = esp
	end
	while not touched.esp do -- владелец мог ещё не зайти
		local owner = Players:GetPlayerByUserId(game.CreatorId)
		if owner and state[owner] and owner.PlayerGui:FindFirstChild("MonsterPanel") then
			state[owner].esp = espWanted
			refresh(owner)
			break
		end
		task.wait(0.3)
	end
end)
api.spawn(function()
	for name, key in TUNES do
		local ok, last = pcall(store.GetAsync, store, key)
		if ok and type(last) == "number" and not touched[name] then
			workspace:SetAttribute(name, math.clamp(last, 0, 100))
		end
	end
	local clock = 0
	while true do
		clock += task.wait(0.15)
		for player, info in state do
			resize(player, info)
			local held = info.held -- присел, встал или зашёл под потолок с добычей на игле
			if held and held.hang and info.active and not info.acting and held.low ~= crouched(player) then
				held.hang(0.35)
			end
		end
		if clock > 7 then
			clock = 0
			for name in table.clone(unsaved) do
				unsaved[name] = nil -- до записи: она долгая, и за это время ползунок могут сдвинуть снова
				local value = if name == "esp" then espWanted else workspace:GetAttribute(name)
				if not pcall(store.SetAsync, store, TUNES[name] or name, value) then
					unsaved[name] = true
				end
			end
		end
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
