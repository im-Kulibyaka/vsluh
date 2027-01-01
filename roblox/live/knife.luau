-- «Нож» владельца: захват сзади, горло, бросок, метание ножа, катана и остановка времени. По мотивам Grab Knife V4
-- (scriptblox.com/script/Universal-Script-Grab-knife-V4-Clinet-230004). Оригинал работал только на устройстве хозяина, здесь
-- попадания, захват и движения считает сервер, их видят все, а вместо клавиш кнопки. Движения оригинала сделаны для тела R6,
-- поэтому с ножом у владельца тело R6, а без него обычное.
-- Не предмет: включает кнопка «Нож» в меню (live/menu.luau), рукоятка висит на поясе, меню «Customize V4» - из оригинала.
-- Из него же клинки и набор приёмов. Режим с непристойным содержанием не перенесён.
local api = ...
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local GRAB, SLASH, LUNGE, WAVE = 6.5, 8.5, 9, 26 -- дальность приёмов
local KNIFE_SPEED, KNIFE_REACH = 150, 220
local HOLD_TIME, FREEZE_TIME = 30, 20
local MONSTER = 0.05 -- чудовища теряют долю здоровья, их не схватить и не разрубить
-- Звуки и картинки оригинала. Три записи (музыка, голос, остановка времени) Roblox больше не отдаёт
local CUTS = { "rbxassetid://444667844", "rbxassetid://444667824", "rbxassetid://444667859" }
local BODY, WET, DRIP, CHOKE = "rbxassetid://150315649", "rbxassetid://162194585", "rbxassetid://685857471", "rbxassetid://2801263"
local THUNDER, HUM = "rbxassetid://358498516", "rbxassetid://138677306"
local DROP, CLOUD = "rbxassetid://867743272", "rbxassetid://244221440"
local SWISH, DRAW = "rbxasset://sounds/swordslash.wav", "rbxasset://sounds/unsheath.wav"
local DARK, WHITE = Color3.fromRGB(99, 95, 98), Color3.fromRGB(248, 248, 248)

-- Клинки оригинала вдоль +X рукоятки: вид, размер, место вдоль, сдвиг вбок и по толщине
local PARTS = {
	hilt = { { "ball", 0.3, 0, -0.35 }, { "ball", 0.3, 0, 0.35 } },
	knife = { { "ball", 0.3, 0, -0.35 }, { "ball", 0.3, 0, 0.35 }, { "blade", 1.19, 0, 1.1 }, { "tip", 0.3, 0, 1.845 } },
	katana = { { "guard", 0.1, 0, 0.6 }, { "blade", 1.17, 0, 1.25 }, { "blade", 1.17, -0.03, 2.39, 3 }, { "blade", 1.17, -0.12, 3.52, 6 }, { "blade", 0.7, -0.24, 4.43, 9 }, { "tip", 0.3, -0.33, 4.92, 9 } },
}
local function at(x, y, z, a, b, c)
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(a or 0), math.rad(b or 0), math.rad(c or 0))
end
-- Рукоятка в правой руке: обычный хват, у горла, колющий, за лезвие для броска
local HELD, THROAT, STAB, BLADE = at(0, -1, 0, 180, -90, 0), at(0, -1, 0, 0, 90, 0), at(0, -1, 0, 270, -90, 180), at(0, -2.5, 0, 90, 90, 0)
-- Движения оригинала: правая рука (R) и левая (L) от туловища, туловище (T) от корня
local REST = { R = at(1.5, 0, 0), L = at(-1.5, 0, 0), T = at(0, 0, 0) }
local POSES = {
	draw = { R = at(-1.3, -0.5, 0, 0, 0, 15):Inverse() },
	open = { R = at(2, 0.5, 0, 0, 0, 90), L = at(-2, 0.5, 0, 0, 0, -90) },
	hold = { R = at(1, 0.7, -0.75, 0, 95, 105), L = at(-1.25, 0.7, -0.75, 0, -140, -105) },
	press = { R = at(0.5, 0.7, -0.7, 0, 100, 105), L = at(-1.25, 0.7, -0.75, 0, -140, -105) },
	slit = { R = at(2, 0.5, 0, 0, 0, 90), L = at(-1.25, 0.7, -0.75, 0, -140, -105) },
	push = { R = at(1.5, 0.15, 0.4, 0, -30, 15), L = at(-1.3, 0.7, -1, 0, -70, -105), T = at(0, 0, 0, 0, -30, 0) },
	back = { R = at(1.75, 1, 0.25, 35, 0, 150), L = at(-1.75, 0.5, -0.5, 90, 0, -45), T = at(0, 0, 0, 0, -45, 0) },
	front = { R = at(1.5, 0.5, -0.5, 0, 60, 90), L = at(-1.5, 0, 0, 45, 0, 0), T = at(0, 0, 0, 0, 45, 0) },
	across = { R = at(1.35, 0.5, -1.2, 0, 110, 90), T = at(0, 0, 0, 0, 45, 0) },
	side = { R = at(2, 0.5, 0, 0, 0, 90), T = at(0, 0, 0, 0, -45, 0) },
	thrust = { R = at(1.35, 0.5, -1.2, 0, 90, 90) },
	charge = { R = at(1.5, 0, 0, 60, 0, 0), T = at(0, 0, 0, 0, -45, 0) },
	release = { R = at(2, 0.5, 0, 0, 0, 90), T = at(0, 0, 0, 0, 90, 0) },
}
local PINNED = POSES.thrust.R * STAB * at(0, 0, 2, 90, 0, -90):Inverse() -- тело на клинке

local BELT = at(1, -0.8, 0, 0, 90, 0) -- убран: рукоятка на поясе
local red = Color3.fromRGB(117, 0, 0) -- цвет крови, меняется в меню

local state = {} -- владелец -> что он сейчас делает
local frozen = {} -- тело -> true, пока время стоит
local stopped, tint = 0, nil

local function sound(parent, id, volume, speed)
	local item = Instance.new("Sound")
	item.SoundId, item.Volume, item.RollOffMaxDistance = id, volume, 140
	item.PlaybackSpeed = (speed or 1) * (0.94 + math.random() * 0.12)
	item.Parent = parent
	item:Play()
	Debris:AddItem(item, 4)
end

local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end

-- Лужа под раной: капли рядом её увеличивают, потом она высыхает
local puddles = {} -- лужа -> когда капнуло
local function drip(place)
	local params = RaycastParams.new()
	local skip = {}
	for _, model in workspace:GetChildren() do
		if model:IsA("Model") and model:FindFirstChildOfClass("Humanoid") then
			table.insert(skip, model)
		end
	end
	params.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(place, Vector3.new(0, -14, 0), params)
	if not hit then
		return
	end
	for puddle in puddles do
		if (puddle.Position - hit.Position).Magnitude < math.max(0.7, puddle.Size.Z / 2) then
			puddles[puddle] = os.clock()
			if puddle.Size.Z < 5 then
				local size = puddle.Size.Z + 0.35
				TweenService:Create(puddle, TweenInfo.new(0.3), { Size = Vector3.new(0.06, size, size) }):Play()
			end
			return
		end
	end
	local puddle = make("Part", workspace, {
		Name = "BloodPuddle", Shape = Enum.PartType.Cylinder, Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false,
		Color = red, Material = Enum.Material.SmoothPlastic, Reflectance = 0.06, Transparency = 0.1, Size = Vector3.new(0.06, 0.6, 0.6),
		CFrame = CFrame.lookAlong(hit.Position + hit.Normal * 0.03, hit.Normal) * CFrame.Angles(0, math.pi / 2, 0),
	})
	puddles[puddle] = os.clock()
	sound(puddle, DRIP, 0.25)
	task.spawn(function()
		while puddle.Parent and os.clock() - puddles[puddle] < 9 do
			task.wait(1)
		end
		TweenService:Create(puddle, TweenInfo.new(3), { Transparency = 1 }):Play()
		task.wait(3)
		puddles[puddle] = nil
		puddle:Destroy()
	end)
end
-- Кровь: брызги, а если задано seconds, ещё струя и лужи под ней
local function blood(part, offset, count, seconds)
	local spot = make("Attachment", part, { Position = offset or Vector3.zero })
	local function spray(rate, time, speed)
		local drops = make("ParticleEmitter", spot, {
			Texture = DROP, Color = ColorSequence.new(red), LightInfluence = 1, Size = NumberSequence.new(0.3, 0.12), Transparency = NumberSequence.new(0),
			Lifetime = NumberRange.new(0.4, 0.9), Speed = speed, SpreadAngle = Vector2.new(55, 55), Acceleration = Vector3.new(0, -50, 0), Rate = rate,
		})
		task.delay(time, function()
			drops.Enabled = false
		end)
	end
	spray(count / 0.15, 0.15, NumberRange.new(6, 16))
	if seconds then
		spray(70, seconds, NumberRange.new(3, 8))
		task.spawn(function()
			local limit = os.clock() + seconds
			while os.clock() < limit and spot:IsDescendantOf(workspace) do
				drip(spot.WorldPosition + Vector3.new(math.random() - 0.5, 0.5, math.random() - 0.5))
				task.wait(0.25)
			end
		end)
	else
		task.delay(0.3, function()
			if spot:IsDescendantOf(workspace) then
				drip(spot.WorldPosition)
			end
		end)
	end
	Debris:AddItem(spot, (seconds or 0) + 2)
end
local function splat(part)
	sound(part, CUTS[math.random(#CUTS)], 1.2)
end

local function rootOf(model)
	return model and model:FindFirstChild("HumanoidRootPart")
end
local function monster(model)
	local owner = Players:GetPlayerFromCharacter(model)
	return owner ~= nil and owner:GetAttribute("IsMonster") == true
end
-- Живые перед игроком, ближние первыми. arc - косинус половины угла
local function around(character, reach, arc)
	local root, found = rootOf(character), {}
	if not root then
		return found
	end
	local look = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local params = RaycastParams.new()
	for _, model in workspace:GetChildren() do
		local humanoid = model ~= character and model:IsA("Model") and model:FindFirstChildOfClass("Humanoid")
		local body = humanoid and humanoid.Health > 0 and rootOf(model)
		if not body then
			continue
		end
		local way = body.Position - root.Position
		local flat = way * Vector3.new(1, 0, 1)
		local extra = if monster(model) then 4.5 else 0
		if flat.Magnitude > reach + extra or math.abs(way.Y) > (if extra > 0 then 14 else math.max(6, reach * 0.4)) then
			continue
		elseif flat.Magnitude > 2 + extra and flat.Unit:Dot(look) < arc then
			continue
		end
		params.FilterDescendantsInstances = { character, model }
		local wall = workspace:Raycast(root.Position, way, params) -- сквозь стены и землю не достаёт
		if not (wall and wall.Instance.Anchored and wall.Instance.CanCollide) then
			table.insert(found, { model = model, root = body, humanoid = humanoid, far = flat.Magnitude })
		end
	end
	table.sort(found, function(a, b)
		return a.far < b.far
	end)
	return found
end

local function joint(model, name)
	for _, item in model:GetDescendants() do
		if item.Name == name and (item:IsA("Motor6D") or item:IsA("AnimationConstraint")) then
			return item
		end
	end
	return nil
end
-- Отделить часть тела: она падает сама по себе
local function cut(model, name)
	local item = joint(model, name)
	if not item then
		return false
	end
	local base, limb
	if item:IsA("Motor6D") then
		base, limb = item.Part0, item.Part1
	else
		base, limb = item.Attachment0 and item.Attachment0.Parent, item.Attachment1 and item.Attachment1.Parent
	end
	if not base or not limb then
		return false
	end
	for _, link in model:GetDescendants() do -- вместе с запасным шарниром, который Roblox кладёт рядом
		if link:IsA("BallSocketConstraint") and link.Attachment0 and link.Attachment1 then
			local a, b = link.Attachment0.Parent, link.Attachment1.Parent
			if a == base and b == limb or a == limb and b == base then
				link:Destroy()
			end
		end
	end
	item:Destroy()
	limb.CanCollide = true
	blood(base, base.CFrame:PointToObjectSpace(limb.Position):Min(base.Size / 2):Max(-base.Size / 2), 45, 4)
	blood(limb, limb.CFrame:PointToObjectSpace(base.Position):Min(limb.Size / 2):Max(-limb.Size / 2), 25, 3)
	sound(base, WET, 1)
	limb.AssemblyLinearVelocity = base.AssemblyLinearVelocity + Vector3.new(math.random(-9, 9), 16, math.random(-9, 9))
	limb.AssemblyAngularVelocity = Vector3.new(math.random(-8, 8), math.random(-8, 8), math.random(-8, 8))
	return true
end

-- Суставы тела становятся шарнирами: мёртвый обмякает, а не рассыпается
local function loosen(model)
	for _, item in model:GetDescendants() do
		if item:IsA("Motor6D") and item.Part0 and item.Part1 and item.Part0.Name ~= "HumanoidRootPart" then
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.CFrame, b.CFrame, a.Parent, b.Parent = item.C0, item.C1, item.Part0, item.Part1
			local ball = Instance.new("BallSocketConstraint")
			ball.Attachment0, ball.Attachment1 = a, b
			ball.LimitsEnabled, ball.UpperAngle = true, if item.Name == "Neck" or item.Name == "Waist" then 25 else 60
			ball.TwistLimitsEnabled, ball.TwistLowerAngle, ball.TwistUpperAngle = true, -25, 25
			local apart = Instance.new("NoCollisionConstraint")
			apart.Part0, apart.Part1, apart.Parent = item.Part0, item.Part1, ball
			ball.Parent = item.Part0
			item.Enabled = false
		elseif item:IsA("AnimationConstraint") and item.Attachment0 and item.Attachment0.Parent.Name ~= "HumanoidRootPart" then
			local ball = Instance.new("BallSocketConstraint")
			ball.Attachment0, ball.Attachment1, ball.LimitsEnabled, ball.UpperAngle = item.Attachment0, item.Attachment1, true, 50
			ball.Parent = item.Parent
			item.Enabled = false
		end
	end
end
local function die(target, push, lose)
	local model, humanoid, root = target.model, target.humanoid, target.root
	if not humanoid.Parent or humanoid.Health <= 0 then
		return
	end
	humanoid.BreakJointsOnDeath = false
	if lose then
		cut(model, lose)
	end
	loosen(model)
	humanoid.Health = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Parent == model and part ~= root then
			part.CanCollide = true
		end
	end
	if root.Parent and not root.Anchored then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
		root.AssemblyLinearVelocity = push or Vector3.zero
	end
end
local function thaw(target)
	if frozen[target.model] then
		frozen[target.model] = nil
		target.root.Anchored = false
	end
end

-- Оружие из частей оригинала. Рукоятка - Grip, всё остальное держится на ней
local function build(kind)
	local weapon = Instance.new("Model")
	weapon.Name = kind
	local look = { CanCollide = false, CanTouch = false, CanQuery = false, Massless = true, Material = Enum.Material.Metal, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }
	local function part(class, color, size, offset)
		local item = Instance.new(class)
		for name, value in look do
			item[name] = value
		end
		item.Color, item.Size, item.CFrame = color, size, offset
		item.Parent = weapon
		return item
	end
	local grip = part("Part", WHITE, Vector3.new(1.1, 0.3, 0.3), CFrame.identity)
	grip.Name, grip.Shape = "Grip", Enum.PartType.Cylinder
	weapon.PrimaryPart = grip
	local reach = 0
	for _, info in PARTS[kind] do
		local place = CFrame.new(info[4], 0, info[3]) * CFrame.Angles(0, math.rad(info[5] or 0), 0)
		reach = math.max(reach, info[4] + info[2] / 2)
		if info[1] == "ball" then
			part("Part", WHITE, Vector3.one * info[2], place).Shape = Enum.PartType.Ball
		elseif info[1] == "guard" then
			part("Part", WHITE, Vector3.new(0.1, 0.65, 0.65), place).Shape = Enum.PartType.Cylinder
		elseif info[1] == "blade" then -- тёмная спинка и светлая кромка
			part("Part", DARK, Vector3.new(info[2], 0.1, 0.23), place)
			part("Part", WHITE, Vector3.new(info[2], 0.05, 0.1), place * CFrame.new(0, 0, 0.11))
		else
			-- Клин: высота уходит вдоль клинка, скос к кромке
			part("WedgePart", DARK, Vector3.new(0.1, info[2], 0.23), place * CFrame.Angles(0, 0, -math.pi / 2) * CFrame.Angles(0, math.pi, 0))
		end
	end
	for _, item in weapon:GetChildren() do
		if item ~= grip then
			make("Weld", item, { Part0 = grip, Part1 = item, C0 = item.CFrame }) -- рукоятка пока в начале координат
		end
	end
	local low = make("Attachment", grip, { Position = Vector3.new(0.7, 0, 0) })
	local tip = make("Attachment", grip, { Position = Vector3.new(reach, 0, 0) })
	make("Trail", grip, {
		Name = "Trail", Attachment0 = low, Attachment1 = tip, Lifetime = 0.2, Enabled = false, LightEmission = 0.4,
		Transparency = NumberSequence.new(0.25, 1), Color = ColorSequence.new(Color3.fromRGB(225, 230, 240)),
	})
	return weapon
end

-- Движение: рука или туловище на время держится на своей сварке вместо сустава. Без имени возвращает всё суставам
local MOTORS = { R = "Right Shoulder", L = "Left Shoulder", T = "RootJoint" }
local function limbs(character)
	local root, torso = rootOf(character), character:FindFirstChild("Torso")
	return { R = { torso, character:FindFirstChild("Right Arm") }, L = { torso, character:FindFirstChild("Left Arm") }, T = { root, torso } }
end
local function pose(info, name, seconds)
	local character = info.player.Character
	if not character or not character:FindFirstChild("Torso") then
		return
	end
	local goal, mark = if name then POSES[name] else {}, {}
	info.posed = mark
	for key, pair in limbs(character) do
		local weld = pair[2] and pair[2]:FindFirstChild("KnifePose")
		local motor = character:FindFirstChild(MOTORS[key], true)
		if not weld and goal[key] and pair[1] and pair[2] and motor then
			motor.Enabled = false
			weld = make("Weld", pair[2], { Name = "KnifePose", Part0 = pair[1], Part1 = pair[2], C0 = REST[key] })
		end
		if weld then
			TweenService:Create(weld, TweenInfo.new(seconds or 0.25, Enum.EasingStyle.Quad), { C0 = goal[key] or REST[key] }):Play()
			if not name then
				task.delay(seconds or 0.25, function()
					if info.posed == mark and weld.Parent then
						weld:Destroy()
						motor.Enabled = true
					end
				end)
			end
		end
	end
end
local function trail(info, on)
	if info.weapon then
		info.weapon.Grip.Trail.Enabled = on
	end
end
local function turnGrip(info, goal, seconds)
	if info.weld and info.drawn then
		TweenService:Create(info.weld, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { C0 = goal }):Play()
	end
end
-- Клинок вырастает из рукоятки в искрах, как в оригинале
local function grow(weapon)
	local grip = weapon.Grip
	for _, item in weapon:GetChildren() do
		local weld = item:FindFirstChildOfClass("Weld")
		if item == grip or not weld then
			continue
		end
		local size, place = item.Size, weld.C0
		local wedge = item:IsA("WedgePart")
		item.Size = if wedge then Vector3.new(size.X, 0.05, size.Z) else Vector3.new(0.05, size.Y, size.Z)
		weld.C0 = CFrame.new(0.5, 0, 0) * place.Rotation
		local time = TweenInfo.new(0.1 + place.X * 0.05, Enum.EasingStyle.Quad)
		TweenService:Create(item, time, { Size = size }):Play()
		TweenService:Create(weld, time, { C0 = place }):Play()
		local sparks = make("ParticleEmitter", item, {
			LightEmission = 1, LightInfluence = 0, Rate = 45, Speed = NumberRange.new(0, 1.5), SpreadAngle = Vector2.new(90, 90), RotSpeed = NumberRange.new(300),
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(42, 0, 255)), ColorSequenceKeypoint.new(0.1, Color3.fromRGB(248, 153, 0)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 0)),
			}),
			Size = NumberSequence.new(0.8, 0), Lifetime = NumberRange.new(0.15, 0.7),
		})
		task.delay(0.35, function()
			sparks.Enabled = false
		end)
	end
end
-- Клинок растворяется дымкой
local function dissolve(weapon)
	for _, item in weapon:GetChildren() do
		if item.Name ~= "Grip" and item:IsDescendantOf(workspace) then
			local puff = make("Part", workspace, {
				Name = "KnifePuff", Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false, Transparency = 1, Size = item.Size, CFrame = item.CFrame,
			})
			local cloud = make("ParticleEmitter", puff, {
				Texture = CLOUD, Rate = 150, Speed = NumberRange.new(0.5), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.yAxis, Lifetime = NumberRange.new(0.25, 0.5),
				RotSpeed = NumberRange.new(-30, 30), Rotation = NumberRange.new(0, 360), Size = NumberSequence.new(0.5, 0.9), Transparency = NumberSequence.new(0.6, 1), ZOffset = 1,
			})
			task.delay(0.2, function()
				cloud.Enabled = false
			end)
			Debris:AddItem(puff, 1)
		end
	end
	weapon:Destroy()
end

-- Дать в руку нож или катану; "hilt" - рукоятка на поясе
local function arm(info, kind)
	if info.weapon then
		if info.weapon.Name == "hilt" then
			info.weapon:Destroy()
		else
			dissolve(info.weapon)
		end
		info.weapon, info.weld = nil, nil
	end
	local character = info.player.Character
	local part = character and character:FindFirstChild(if kind == "hilt" then "Torso" else "Right Arm")
	if not part or not info.on or info.player:GetAttribute("IsMonster") then
		return
	end
	local place = if kind == "hilt" then BELT else HELD
	local weapon = build(kind)
	weapon.Grip.CFrame = part.CFrame * place
	info.weapon, info.weld = weapon, make("Weld", weapon.Grip, { Part0 = part, Part1 = weapon.Grip, C0 = place })
	weapon.Parent = character
	if kind ~= "hilt" then
		info.kind = kind
		grow(weapon)
		sound(weapon.Grip, DRAW, 0.5)
	end
end

local function refresh(info)
	local held, drawn = info.held, info.drawn
	info.gui.Enabled = info.on and info.player:GetAttribute("IsMonster") ~= true
	local knife = info.kind == "knife"
	local show = {
		KnifeGrab = drawn and knife and not held, KnifeThrow = drawn and knife and not held, KnifeKill = knife and held ~= nil,
		KnifeToss = held ~= nil, KnifeFree = knife and held ~= nil,
		KnifeSlash = drawn and not knife and not held, KnifeLunge = drawn and not knife and not held, KnifeFlurry = drawn and not knife and not held,
		KnifeSwap = drawn and not held, KnifeWave = drawn and not held, KnifeTime = true, KnifeDraw = not held,
	}
	for name, on in show do
		info.gui[name].Visible = on
		info.gui[name].BackgroundTransparency = if info.busy then 0.8 else 0.5
	end
	info.gui.KnifeDraw.Text = if drawn then "УБРАТЬ" else "ДОСТАТЬ"
	info.gui.KnifeSwap.Text = if knife then "КАТАНА" else "НОЖ"
	info.gui.KnifeToss.Text = if knife then "БРОСИТЬ" else "СТРЯХНУТЬ"
	info.gui.KnifeTime.Text = if stopped > 0 then "ВРЕМЯ\nПУСТИТЬ" else "ВРЕМЯ\nСТОП"
end

-- Отпустить живого. push - скорость броска
local function drop(info, push)
	local held = info.held
	if not held then
		return nil
	end
	info.held = nil
	held.weld:Destroy()
	for part in held.light do
		part.Massless = false
	end
	local root, humanoid = held.root, held.humanoid
	if root.Parent and humanoid.Parent and humanoid.Health > 0 then
		if not root.Anchored then
			root:SetNetworkOwner(nil) -- на время полёта движение считает сервер
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = push or Vector3.zero, Vector3.zero
		end
		task.delay(if push then 1.6 else 0.15, function()
			if humanoid.Parent and root.Parent and humanoid.Health > 0 then
				humanoid.PlatformStand = false
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
				local owner = Players:GetPlayerFromCharacter(held.model)
				if not root.Anchored then
					if owner then
						root:SetNetworkOwner(owner)
					else
						root:SetNetworkOwnershipAuto()
					end
				end
			end
		end)
	end
	refresh(info)
	return held
end
local function seize(info, target, place, seconds)
	local root = rootOf(info.player.Character)
	thaw(target)
	local held = { model = target.model, root = target.root, humanoid = target.humanoid, light = {} }
	for _, part in target.model:GetDescendants() do
		if part:IsA("BasePart") and not part.Massless then
			part.Massless = true
			held.light[part] = true
		end
	end
	target.humanoid.Sit, target.humanoid.PlatformStand = false, true
	root.RootPriority = 100
	held.weld = make("Weld", root, { Name = "KnifeGrip", Part0 = root, Part1 = target.root, C0 = root.CFrame:ToObjectSpace(target.root.CFrame) })
	if not root.Anchored then
		root:SetNetworkOwner(info.player)
	end
	info.held = held
	TweenService:Create(held.weld, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { C0 = place }):Play()
	local limit = os.clock() + HOLD_TIME
	task.spawn(function() -- добыча погибла, вышла из игры или её слишком долго держат
		while info.held == held do
			if held.humanoid.Health <= 0 or not held.root:IsDescendantOf(workspace) or os.clock() > limit then
				drop(info)
				pose(info, nil, 0.3)
				turnGrip(info, HELD, 0.2)
			end
			task.wait(0.1)
		end
	end)
end

local function ahead(root, forward, up)
	return (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit * forward + Vector3.new(0, up, 0)
end
-- Удар по цели: человек теряет часть тела или погибает, чудовище теряет долю здоровья
local function wound(target, root, lose, deadly, damage)
	thaw(target)
	splat(target.root)
	if monster(target.model) then
		blood(target.root, nil, 40)
		target.humanoid:TakeDamage(target.humanoid.MaxHealth * MONSTER)
	elseif deadly or target.humanoid.Health <= damage then
		blood(target.model:FindFirstChild("UpperTorso") or target.root, Vector3.new(0, 0.3, -0.5), 50, 4)
		sound(target.root, BODY, 0.9)
		die(target, ahead(root, 16, 10), lose)
	else
		if not (lose and cut(target.model, lose)) then
			blood(target.root, nil, 30)
		end
		target.humanoid:TakeDamage(damage)
	end
end

-- Метание: летит по прямой, попадания считает сервер
local function fly(info, from, way)
	local character, root = info.player.Character, rootOf(info.player.Character)
	local knife = build("knife")
	knife.Name = "KnifeFlying"
	for _, item in knife:GetChildren() do
		item.Anchored = item == knife.PrimaryPart
	end
	local grip = knife.Grip
	grip.Trail.Enabled = true
	local function aim(place)
		return CFrame.lookAlong(place, way) * CFrame.Angles(0, math.pi / 2, 0) -- лезвие (+X) по ходу
	end
	grip.CFrame = aim(from)
	knife.Parent = workspace
	Debris:AddItem(knife, 12)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character, knife }
	local place, gone = from, 0
	while gone < KNIFE_REACH and knife.Parent do
		local step = KNIFE_SPEED * RunService.Heartbeat:Wait()
		local hit = workspace:Raycast(place, way * (step + 1.6), params)
		if not hit then
			place += way * step
			gone += step
			grip.CFrame = aim(place)
			continue
		end
		grip.CFrame = aim(hit.Position - way * 1.1)
		grip.Trail.Enabled = false
		local part = hit.Instance
		local model = part:FindFirstAncestorOfClass("Model")
		while model and not model:FindFirstChildOfClass("Humanoid") do
			model = model:FindFirstAncestorOfClass("Model")
		end
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if not humanoid or not rootOf(model) then
			sound(grip, DRAW, 0.6, 1.5)
			return
		end
		grip.Anchored = false
		make("WeldConstraint", grip, { Part0 = part, Part1 = grip })
		if humanoid.Health > 0 and root.Parent then
			local name = part.Name
			local limb = if name:find("Left") then "Left" elseif name:find("Right") then "Right" else nil
			if limb then
				limb ..= if name:find("Arm") or name:find("Hand") then "Elbow" else "Knee"
			end
			wound({ model = model, root = rootOf(model), humanoid = humanoid }, root, limb, limb == nil, 40)
		end
		return
	end
	knife:Destroy()
end

local function go()
	stopped = 0
	for model in frozen do
		local root = rootOf(model)
		if root then
			root.Anchored = false
		end
	end
	table.clear(frozen)
	if tint then
		local old = tint
		tint = nil
		TweenService:Create(old, TweenInfo.new(1), { Saturation = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }):Play()
		Debris:AddItem(old, 1.1)
	end
	for _, info in state do
		refresh(info)
	end
end
local function freeze(info)
	if stopped > 0 then
		go()
		return
	end
	local mark = os.clock()
	stopped = mark
	tint = make("ColorCorrectionEffect", Lighting, { Name = "KnifeTime" })
	TweenService:Create(tint, TweenInfo.new(1), { Saturation = -1, Contrast = 0.25, TintColor = Color3.fromRGB(205, 200, 255) }):Play()
	local root = rootOf(info.player.Character)
	if root then
		sound(root, THUNDER, 1, 0.6)
		for index = 1, 2 do
			local ball = make("Part", workspace, {
				Name = "KnifeWave", Shape = Enum.PartType.Ball, Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false,
				Color = WHITE, Material = Enum.Material.ForceField, Transparency = 0, Size = Vector3.one, Position = root.Position,
			})
			if index == 2 then
				ball.Material, ball.Transparency = Enum.Material.SmoothPlastic, 0.6
			end
			TweenService:Create(ball, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.one * 220, Transparency = 1 }):Play()
			Debris:AddItem(ball, 1.2)
		end
	end
	task.spawn(function()
		while stopped == mark do
			for _, model in workspace:GetChildren() do
				local root = model:IsA("Model") and model ~= info.player.Character and model:FindFirstChildOfClass("Humanoid") and rootOf(model)
				if root and not root.Anchored and not (info.held and info.held.model == model) then
					frozen[model], root.Anchored = true, true
				end
			end
			if os.clock() - mark > FREEZE_TIME then
				go()
			end
			task.wait(0.5)
		end
	end)
end

-- Приёмы. Пока идёт один, другие ждут
local moves = {}
local function spin(info)
	local weld = info.weld
	task.spawn(function()
		for index = 1, 3 do
			if info.weld == weld then
				turnGrip(info, HELD * CFrame.Angles(0, index * math.pi * 2 / 3, 0), 0.06)
				task.wait(0.06)
			end
		end
	end)
end
function moves.KnifeGrab(info, character, root)
	pose(info, "open", 0.14)
	spin(info)
	trail(info, true)
	sound(info.weapon.Grip, SWISH, 0.6)
	task.wait(0.16)
	local target
	for _, item in around(character, GRAB, 0.2) do
		if not monster(item.model) then
			target = item
			break
		end
	end
	pose(info, "hold", 0.14)
	trail(info, false)
	if target then
		task.wait(0.03)
		turnGrip(info, THROAT, 0.12)
		seize(info, target, CFrame.new(-0.45, 0, -1), 0.14) -- добыча спиной к нам
		task.wait(0.2)
	else
		task.wait(0.25)
		pose(info, nil, 0.25)
	end
end
function moves.KnifeKill(info, character, root)
	pose(info, "press", 0.16)
	task.wait(0.34)
	trail(info, true)
	pose(info, "slit", 0.09)
	local held = info.held
	if held then
		sound(held.root, BODY, 1, 0.9 + math.random() * 0.3)
		sound(held.root, WET, 1, 1.1)
		sound(held.root, CHOKE, 1.5, 1.2)
		local head = held.model:FindFirstChild("Head")
		blood(head or held.root, if head then Vector3.new(0, -head.Size.Y / 2, -head.Size.Z * 0.4) else nil, 70, 5)
		held.humanoid:TakeDamage(20)
		task.wait(0.55)
		pose(info, "push", 0.12)
		task.wait(0.06)
		if info.held == held then
			drop(info)
			die(held, ahead(root, 20, 9))
		end
	end
	trail(info, false)
	turnGrip(info, HELD, 0.2)
	task.wait(0.25)
	pose(info, nil, 0.3)
end
function moves.KnifeToss(info, character, root)
	local pinned = info.kind == "katana"
	pose(info, if pinned then "across" else "push", 0.14)
	task.wait(0.1)
	sound(root, SWISH, 0.7, 0.8)
	if pinned then
		task.wait(0.06)
		pose(info, "side", 0.1)
		task.wait(0.08)
	end
	local held = drop(info, if pinned then nil else ahead(root, 62, 30))
	if held and pinned then
		splat(held.root)
		die(held, ahead(root, 45, 18))
	end
	turnGrip(info, HELD, 0.2)
	task.wait(0.25)
	pose(info, nil, 0.3)
end
function moves.KnifeFree(info)
	drop(info)
	turnGrip(info, HELD, 0.2)
	pose(info, nil, 0.3)
	task.wait(0.2)
end
function moves.KnifeThrow(info, character, root)
	pose(info, "back", 0.14)
	turnGrip(info, BLADE, 0.12)
	task.wait(0.3)
	pose(info, "front", 0.06)
	sound(root, SWISH, 0.8, 1.2)
	task.wait(0.06)
	local from = root.Position + root.CFrame.LookVector * 1.5 + Vector3.new(0, 1.2, 0)
	local way = ahead(root, 1, 0)
	local target = around(character, 130, 0.9)[1] -- на телефоне целиться некогда: берёт ближнего из тех, кто впереди
	if target then
		local body = target.model:FindFirstChild("UpperTorso") or target.root
		local far = (body.Position - from).Magnitude
		way = (body.Position + target.root.AssemblyLinearVelocity * (far / KNIFE_SPEED) - from).Unit
	end
	info.weapon:Destroy()
	info.weapon, info.weld = nil, nil
	task.spawn(fly, info, from, way)
	task.wait(0.2)
	pose(info, nil, 0.25)
	task.wait(0.3)
	if info.drawn then
		arm(info, "knife") -- достаёт следующий
	end
end
function moves.KnifeSlash(info, character, root)
	pose(info, "across", 0.1)
	task.wait(0.2)
	trail(info, true)
	pose(info, "side", 0.07)
	sound(root, SWISH, 0.8)
	task.wait(0.06)
	for _, target in around(character, SLASH, 0.35) do
		wound(target, root, "Neck", true, 100)
	end
	task.wait(0.2)
	trail(info, false)
	pose(info, nil, 0.2)
	task.wait(0.1)
end
function moves.KnifeLunge(info, character, root, humanoid)
	pose(info, "thrust", 0.12)
	turnGrip(info, STAB, 0.1)
	trail(info, true)
	local speed = humanoid.WalkSpeed
	humanoid.WalkSpeed = 70
	sound(root, SWISH, 0.8, 0.85)
	local limit, target = os.clock() + 0.9, nil
	while os.clock() < limit and not target and root.Parent do
		for _, item in around(character, LUNGE - 2, 0.75) do
			target = item
			break
		end
		task.wait()
	end
	humanoid.WalkSpeed = speed
	trail(info, false)
	if target and monster(target.model) then
		wound(target, root, nil, false, 0)
		target = nil
	end
	if target then
		splat(target.root)
		blood(target.root, Vector3.new(0, 0.3, 0.5), 50, 3)
		seize(info, target, PINNED, 0.12) -- висит на клинке
		target.humanoid:TakeDamage(math.min(30, target.humanoid.Health - 1))
	else
		turnGrip(info, HELD, 0.15)
		pose(info, nil, 0.25)
	end
	task.wait(0.15)
end
function moves.KnifeFlurry(info, character, root, humanoid)
	local speed = humanoid.WalkSpeed
	humanoid.WalkSpeed = 60
	trail(info, true)
	local last = {} -- одно тело не чаще раза в треть секунды
	for index = 1, 8 do
		pose(info, if index % 2 == 1 then "across" else "side", 0.1)
		sound(root, SWISH, 0.5, 1.1)
		task.wait(0.13)
		for _, target in if root.Parent then around(character, SLASH, 0) else {} do
			if os.clock() - (last[target.model] or 0) > 0.33 then
				last[target.model] = os.clock()
				local limbs = {}
				for _, name in { "LeftElbow", "RightElbow", "LeftShoulder", "RightShoulder" } do
					if joint(target.model, name) then
						table.insert(limbs, name)
					end
				end
				wound(target, root, limbs[math.random(math.max(#limbs, 1))], false, 34)
			end
		end
	end
	humanoid.WalkSpeed = speed
	trail(info, false)
	pose(info, nil, 0.3)
end
function moves.KnifeWave(info, character, root)
	pose(info, "charge", 0.25)
	task.wait(0.4)
	pose(info, "release", 0.07)
	sound(root, THUNDER, 1)
	local way = ahead(root, 1, 0)
	local ring = make("Part", workspace, {
		Name = "KnifeWave", Shape = Enum.PartType.Cylinder, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Material = Enum.Material.Neon, Color = Color3.fromRGB(180, 210, 255), Transparency = 0.75, Size = Vector3.new(0.5, 2, 2),
		CFrame = CFrame.lookAlong(root.Position + way * 2, way) * CFrame.Angles(0, math.pi / 2, 0),
	})
	sound(ring, HUM, 1)
	Debris:AddItem(ring, 1)
	TweenService:Create(ring, TweenInfo.new(0.55, Enum.EasingStyle.Linear), { Size = Vector3.new(0.5, 18, 18), Transparency = 1, CFrame = ring.CFrame + way * WAVE }):Play()
	task.wait(0.15)
	for _, target in around(character, WAVE, 0.8) do
		thaw(target)
		if monster(target.model) then
			wound(target, root, nil, false, 0)
		else
			die(target, way * 75 + Vector3.new(0, 35, 0))
		end
	end
	task.wait(0.3)
	pose(info, nil, 0.3)
end
function moves.KnifeSwap(info)
	arm(info, if info.kind == "knife" then "katana" else "knife")
	task.wait(0.15)
end

-- Убрать оружие на пояс
local function sheathe(info)
	drop(info)
	info.drawn = false
	arm(info, "hilt")
	pose(info, nil, 0.1)
	refresh(info)
end
function moves.KnifeDraw(info, _, _, humanoid)
	if info.drawn then
		sheathe(info)
	else
		humanoid:UnequipTools() -- рука одна
		pose(info, "draw", 0.12)
		task.wait(0.16)
		info.drawn = true
		arm(info, info.kind)
		pose(info, nil, 0.1)
		task.wait(0.25)
		if info.kind == "knife" then
			spin(info)
		end
	end
	task.wait(0.15)
end
-- Сменить тело владельца: внешность, место, здоровье и предметы остаются
local R6, R15 = Enum.HumanoidRigType.R6, Enum.HumanoidRigType.R15
local function height(humanoid, root)
	return if humanoid.RigType == R6 then root.Size.Y * 1.5 else humanoid.HipHeight + root.Size.Y / 2
end
local function swap(info, rig)
	local player = info.player
	local old = player.Character
	local humanoid, root = old and old:FindFirstChildOfClass("Humanoid"), rootOf(old)
	if not humanoid or not root or humanoid.Health <= 0 or humanoid.RigType == rig or player:GetAttribute("IsMonster") then
		return
	end
	info.look = info.look or Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
	local model = Players:CreateHumanoidModelFromDescriptionAsync(info.look, rig)
	local body = model:FindFirstChildOfClass("Humanoid")
	if player.Character ~= old or humanoid.Health <= 0 then -- погиб, пока тело готовилось
		model:Destroy()
		return
	end
	humanoid:UnequipTools()
	info.swapping = true
	model.Name = player.Name
	body.MaxHealth, body.Health = humanoid.MaxHealth, humanoid.Health
	body.WalkSpeed, body.UseJumpPower, body.JumpPower, body.JumpHeight = humanoid.WalkSpeed, humanoid.UseJumpPower, humanoid.JumpPower, humanoid.JumpHeight
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local spot = root.Position + Vector3.new(0, height(body, rootOf(model)) - height(humanoid, root) + 0.1, 0)
	local goal = CFrame.lookAlong(spot, if look.Magnitude > 0.1 then look.Unit else -Vector3.zAxis)
	model:PivotTo(goal * rootOf(model).CFrame:ToObjectSpace(model:GetPivot())) -- у тела R6 точка отсчёта в голове
	player:SetAttribute("StayPut", true) -- live/cave.luau не переносит к костру
	player.Character = model -- прежнее тело Roblox уничтожает сам
	model.Parent = workspace
	task.spawn(function() -- раны заживают, как у обычного тела
		while body.Health > 0 and model.Parent do
			body.Health = math.min(body.Health + body.MaxHealth * 0.01, body.MaxHealth)
			task.wait(1)
		end
	end)
	task.wait(0.3)
	player:SetAttribute("StayPut", nil)
	info.swapping = false
end
local function switch(info, on)
	if info.swapping then
		return
	end
	if not on then
		go()
	end
	sheathe(info)
	info.on = on
	swap(info, if on then R6 else R15)
	info.on = on and not info.player:GetAttribute("IsMonster")
	info.player:SetAttribute("KnifeOn", info.on) -- подсветка кнопки в меню
	sheathe(info)
end

local function act(player, name)
	local info = state[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = rootOf(character)
	if not info or not humanoid or not root or humanoid.Health <= 0 or player:GetAttribute("IsMonster") then
		return
	elseif not info.on or info.swapping then
		return
	elseif name == "KnifeTime" then
		freeze(info)
		refresh(info)
		return
	elseif not moves[name] or not info.gui[name].Visible or info.busy or not info.weapon then -- оружие в этот миг меняется
		return
	end
	info.busy = true
	refresh(info)
	local speed = humanoid.WalkSpeed
	local ok, problem = xpcall(moves[name], debug.traceback, info, character, root, humanoid)
	if not ok then
		warn("[Нож]", name, problem)
		humanoid.WalkSpeed = speed
		drop(info)
		pose(info, nil, 0.2)
	end
	info.busy = false
	refresh(info)
end

local function panel()
	local gui = make("ScreenGui", nil, { Name = "KnifePanel", ResetOnSpawn = false, Enabled = false })
	-- Там же, где кнопки монстра: вместе их не бывает. Места повторяются, видна всегда одна из них
	local A, B, C = UDim2.new(1, -104, 1, -62), UDim2.new(1, -186, 1, -62), UDim2.new(1, -256, 1, -62)
	local D, E, F, G = UDim2.new(1, -190, 1, -132), UDim2.new(1, -252, 1, -132), UDim2.new(1, -118, 1, -146), UDim2.new(1, -44, 1, -142)
	for name, item in {
		KnifeGrab = { "СХВАТИТЬ", A, 74, 12 }, KnifeKill = { "ГОРЛО", A, 74, 14 }, KnifeSlash = { "УДАР", A, 74, 16 },
		KnifeThrow = { "МЕТНУТЬ", B, 62, 11 }, KnifeToss = { "БРОСИТЬ", B, 62, 10 }, KnifeLunge = { "ВЫПАД", B, 62, 12 },
		KnifeFree = { "ОТПУСТИТЬ", C, 62, 9 }, KnifeFlurry = { "ШКВАЛ", C, 62, 12 },
		KnifeWave = { "ВОЛНА", D, 54, 11 }, KnifeDraw = { "ДОСТАТЬ", E, 54, 9 }, KnifeSwap = { "КАТАНА", F, 54, 10 }, KnifeTime = { "ВРЕМЯ\nСТОП", G, 54, 9 },
	} do
		local button = Instance.new("TextButton")
		button.Name, button.Text, button.Position, button.Size, button.TextSize = name, item[1], item[2], UDim2.fromOffset(item[3], item[3]), item[4]
		button.Font, button.TextColor3 = Enum.Font.GothamBold, Color3.new(1, 1, 1)
		button.BackgroundColor3, button.BackgroundTransparency = Color3.fromHex("#6B6E75"), 0.5
		button.AnchorPoint = Vector2.new(1, 1)
		button:SetAttribute("Live", true)
		make("UICorner", button, { CornerRadius = UDim.new(1, 0) })
		make("UIStroke", button, { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Color3.fromHex("#C9CBD1"), Thickness = 2, Transparency = 0.6 })
		button.Parent = gui
	end

	-- Меню оригинала: полоса «Customize V4», под ней цвет крови. Здесь полоса сверху, потому что снизу у телефона набор предметов
	local GREY, TEXT = Color3.fromHex("#3A3C42"), Color3.fromRGB(235, 236, 240)
	local function round(item, radius)
		make("UICorner", item, { CornerRadius = UDim.new(0, radius) })
	end
	local bar = make("TextButton", nil, {
		Name = "KnifeMenu", Text = "Customize V4", Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = TEXT, AutoButtonColor = false,
		BackgroundColor3 = GREY, BackgroundTransparency = 0.35, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 110, 0, 6), Size = UDim2.fromOffset(230, 26),
	})
	bar:SetAttribute("Live", true)
	round(bar, 8)
	local card = make("Frame", bar, {
		Name = "Card", Visible = false, Active = true, BackgroundColor3 = GREY, BackgroundTransparency = 0.35, BorderSizePixel = 0, Position = UDim2.new(0, 0, 1, 4), Size = UDim2.fromOffset(230, 132),
	})
	round(card, 8)
	make("TextLabel", card, {
		Name = "Label", Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 4), Size = UDim2.fromOffset(180, 20),
	})
	round(make("Frame", card, { Name = "Swatch", BackgroundColor3 = red, BorderSizePixel = 0, Position = UDim2.new(1, -28, 0, 6), Size = UDim2.fromOffset(18, 16) }), 4)
	-- Поле оттенков: картинка оригинала, сверху сетка невидимых кнопок
	local field = make("ImageLabel", card, { Name = "Field", Image = "rbxassetid://328298876", BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 28), Size = UDim2.fromOffset(210, 66) })
	for x = 0, 14 do
		for y = 0, 4 do
			local cell = make("TextButton", nil, {
				Name = `KnifeHue_{x}_{y}`, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromScale(x / 15, y / 5), Size = UDim2.fromScale(1 / 15, 1 / 5),
			})
			cell:SetAttribute("Live", true)
			cell.Parent = field
		end
	end
	-- Яркость: ползунок тянет src/client/Sliders
	local light = make("TextButton", nil, { Name = "KnifeLight", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 98), Size = UDim2.fromOffset(210, 28) })
	make("TextLabel", light, {
		Name = "Amount", Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = TEXT, BackgroundTransparency = 1, Position = UDim2.new(1, -34, 0, 0), Size = UDim2.new(0, 34, 1, 0),
	})
	local line = make("Frame", light, { Name = "Bar", BackgroundColor3 = Color3.fromRGB(25, 26, 30), BorderSizePixel = 0, Position = UDim2.new(0, 6, 0.5, -3), Size = UDim2.new(1, -52, 0, 6) })
	round(line, 3)
	round(make("Frame", line, { Name = "Fill", BackgroundColor3 = Color3.fromHex("#C9CBD1"), BorderSizePixel = 0, Size = UDim2.fromScale(0.5, 1) }), 3)
	round(make("Frame", line, { Name = "Knob", BackgroundColor3 = TEXT, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(14, 14) }), 7)
	light:SetAttribute("Slider", "KnifeLight")
	light:SetAttribute("Value", 46)
	light.Parent = card
	bar.Parent = gui
	return gui
end

local function paint(info)
	local hue, soft, bright = info.hue, info.soft, info.bright
	red = Color3.fromHSV(hue, soft, bright)
	local card = info.gui.KnifeMenu.Card
	card.Swatch.BackgroundColor3 = red
	card.Label.Text = `Blood Color: [{math.round(red.R * 255)}, {math.round(red.G * 255)}, {math.round(red.B * 255)}]`
end

local function wear(info, character)
	info.held, info.busy, info.drawn, info.posed = nil, false, false, nil
	local humanoid = character:WaitForChild("Humanoid", 10)
	character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or info.player.Character ~= character then
		return
	end
	api.connect(character.ChildAdded, function(item) -- взят другой предмет: рука занята
		if item:IsA("Tool") and info.drawn then
			sheathe(info)
		end
	end)
	if info.on and not info.swapping and humanoid.RigType ~= R6 then -- возродился
		task.wait(1)
		if info.on and info.player.Character == character then
			swap(info, R6)
		end
	end
	sheathe(info)
end
api.eachPlayer(function(player)
	if player.UserId ~= game.CreatorId then
		return
	end
	local info: any = { player = player, gui = panel(), kind = "knife", on = false, drawn = false, busy = false, hue = 0, soft = 1, bright = 0.46 }
	state[player] = info
	paint(info)
	api.add(info.gui, player:WaitForChild("PlayerGui"))
	api.connect(player.CharacterAdded, function(character)
		wear(info, character)
	end)
	api.connect(player.CharacterRemoving, function()
		drop(info)
	end)
	api.connect(player:GetAttributeChangedSignal("IsMonster"), function()
		sheathe(info)
	end)
	-- Монстру нужно обычное тело: live/monster.luau просит убрать нож и ждёт
	api.connect(player:GetAttributeChangedSignal("KnifeOff"), function()
		if player:GetAttribute("KnifeOff") then
			while info.swapping do
				task.wait()
			end
			if info.on then
				switch(info, false)
			end
			player:SetAttribute("KnifeOff", nil)
		end
	end)
	if player.Character then
		wear(info, player.Character)
	end
	switch(info, player:GetAttribute("KnifeOn") == true) -- код могли обновить во время игры
end)
api.connect(Players.PlayerRemoving, function(player)
	if state[player] then
		drop(state[player])
		state[player] = nil
		go()
	end
end)
api.onInput(function(player, kind, value)
	local info = state[player]
	if kind ~= "button" or not info or value:sub(1, 5) ~= "Knife" then
		return
	end
	local x, y = value:match("^KnifeHue_(%d+)_(%d+)$")
	local light = tonumber(value:match("^KnifeLight=(%d+)$"))
	if value == "KnifeToggle" then
		switch(info, not info.on)
	elseif value == "KnifeMenu" then
		info.gui.KnifeMenu.Card.Visible = not info.gui.KnifeMenu.Card.Visible
	elseif x then -- в картинке оттенок идёт справа налево, насыщенность снизу вверх
		info.hue, info.soft = 1 - (math.min(tonumber(x) or 0, 14) + 0.5) / 15, 1 - math.min(tonumber(y) or 0, 4) / 5
		paint(info)
	elseif light then
		info.bright = math.clamp(light, 0, 100) / 100
		info.gui.KnifeMenu.Card.KnifeLight:SetAttribute("Value", math.clamp(light, 0, 100))
		paint(info)
	else
		act(player, value)
	end
end)
api.onStop(function()
	for _, info in state do
		drop(info)
		if info.weapon then
			info.weapon:Destroy()
		end
		pose(info, nil, 0)
	end
	go()
	if tint then
		tint:Destroy()
	end
	for puddle in puddles do
		puddle:Destroy()
	end
end)
return "Нож готов"
