-- Монстр «Паук» для backrooms: невидимые палки-кости, на них цельная кожа (assets/spider). Превращает monster.luau (вид "spider"); ход по земле,
-- стенам и потолку и палки двигает src/client/Spider, позы в src/shared/Spider. Здесь тело, кнопки, урон, захват и когда какое движение.
local api = ...
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService, Debris = game:GetService("TweenService"), game:GetService("Debris")
local Spider = require(ReplicatedStorage:WaitForChild("Spider", 10))
local WALK, RUN = 14, 36
local DAMAGE = { stab = 60, impale = 35, toss = 25, shed = 20 } -- укус и разрыв убивают сразу
local SLOW = { alert = 2, light = 5, hit = 4, stab = 6, impale = 6, seize = 8, bite = 8, chew = 4, eat = 4, rip = 3, split = 3, toss = 6, shed = 6 } -- скорость, пока идёт движение

-- Шип - настоящий конус, разрезанный вдоль на три цельные доли. Долю вырезаем из бруска: лишнее снимают повёрнутые кубы.
-- shard: { деталь, место относительно оси конуса }
local shard
do
	local long, wide = Spider.PRONG, Spider.CONE
	local brick = Instance.new("Part")
	brick.Size, brick.CFrame = Vector3.new(wide * 2, Spider.PRONG, wide * 2), CFrame.new(0, long / 2, 0)
	local cuts = {}
	local function cut(normal, point) -- убрать всё, что снаружи плоскости
		local cube = Instance.new("Part")
		cube.Size, cube.CFrame = Vector3.one * 12, CFrame.lookAlong(point + normal * 6, normal)
		table.insert(cuts, cube)
	end
	local slope = math.atan2(wide * math.cos(math.rad(12)), long)
	for index = -2, 2 do -- бок: пять граней по 24 градуса
		local angle = math.rad(index * 24)
		cut(Vector3.new(math.cos(angle) * math.cos(slope), math.sin(slope), math.sin(angle) * math.cos(slope)), Vector3.new(0, long, 0))
	end
	for side = -1, 1, 2 do -- разрезы до оси
		local angle = math.rad(side * 150)
		cut(Vector3.new(math.cos(angle), 0, math.sin(angle)), Vector3.zero)
	end
	local ok, piece = pcall(function()
		return game:GetService("GeometryService"):SubtractAsync(brick, cuts, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise, SplitApart = false })[1]
	end)
	if ok then
		piece.UsePartColor = true
		shard = { piece, piece.CFrame }
	else
		warn("Шип не вырезался: " .. tostring(piece))
	end
end

-- Кожа с костями. Не загрузилась - паук остаётся из палок
local SKINS = { Skin = 136829629368948, Horn = 137790439636988 } -- кожа; когти, зубы, шипы и глаза
local hide
do
	local bind, got = ReplicatedStorage:FindFirstChild("SpiderBind"), {}
	for title, id in SKINS do
		local ok, pack
		for attempt = 1, 4 do -- Roblox иногда не отдаёт с первого раза
			ok, pack = pcall(function()
				return game:GetService("InsertService"):LoadAsset(id)
			end)
			if ok then
				break
			end
			task.wait(attempt)
		end
		local mesh = ok and bind and pack:FindFirstChildWhichIsA("MeshPart", true)
		if mesh then
			local place, _, count = Spider.skin(mesh, require(bind))
			if count > 0 then -- кости, которым нечего двигать, Roblox выбрасывает
				mesh:SetAttribute("Bones", count)
				mesh.Name, mesh.Anchored, mesh.CanCollide, mesh.CanTouch, mesh.CanQuery, mesh.Massless = title, false, false, false, false, true
				mesh.Parent = nil
				got[title] = { mesh, CFrame.new(0, -Spider.STAND, 0) * place }
			end
		end
		if not got[title] then
			warn("Сетка паука не загрузилась: " .. title .. " " .. tostring(pack))
		end
	end
	hide = got.Skin and got
end

local now -- { player, character, model, extras, gui, running, till, clip, hurt, lit, health, held }
local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function humanoidOf(session)
	return session.character:FindFirstChildOfClass("Humanoid")
end
local function pace(session)
	local motor = session.extras[2]
	motor:SetAttribute("Speed", if os.clock() < session.till then SLOW[session.clip] elseif session.running then RUN else WALK)
end
local function play(session, clip)
	session.clip, session.till = clip, os.clock() + Spider.length(clip) * 0.92
	session.model:SetAttribute("Clip", clip)
	session.model:SetAttribute("Began", workspace:GetServerTimeNow())
	pace(session)
	task.delay(Spider.length(clip) * 0.92 + 0.05, function()
		if now == session then
			pace(session)
		end
	end)
end
local function label(session)
	local gui, held = session.gui, session.held
	if not gui.Parent then
		return
	end
	gui.SpiderGrab.Text = if held then "РАЗОРВАТЬ" else "СХВАТИТЬ"
	gui.SpiderStab.Text = if not held then "ПРОТКНУТЬ" elseif held.mode == "arms" then "БРОСИТЬ" else "СБРОСИТЬ"
	gui.SpiderImpale.Visible = not held
end
local function around(except) -- всё твёрдое, кроме людей и монстров
	local params, people = RaycastParams.new(), {}
	for _, item in workspace:GetChildren() do
		if item:IsA("Model") and item:FindFirstChildOfClass("Humanoid") then
			table.insert(people, item)
		end
	end
	table.insert(people, except)
	params.FilterDescendantsInstances, params.RespectCanCollide = people, true
	return params
end
-- Отпустить добычу; push - скорость броска
local function release(session, push)
	local held = session.held
	if not held then
		return
	end
	session.held = nil
	session.model:SetAttribute("Hold", nil)
	if held.root.Parent then
		task.delay(if push and not held.dead then 0.9 else 0.45, function() -- тело ударилось о пол
			if held.root.Parent then
				Spider.hear(held.root, "fall", 1.1)
			end
		end)
	end
	for _, grip in held.grips do
		grip:Destroy()
	end
	for part in held.light do
		part.Massless = false
	end
	label(session)
	local root, humanoid = held.root, held.humanoid
	if not root.Parent or not humanoid.Parent then
		return
	end
	local owner = Players:GetPlayerFromCharacter(held.model)
	for _, part in held.model:GetDescendants() do -- пока летит, движение считает сервер
		if part:IsA("BasePart") and part:CanSetNetworkOwnership() then
			part:SetNetworkOwner(nil)
		end
	end
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = push or Vector3.zero, Vector3.zero
	if held.dead then
		local params = around()
		local from = session.character:GetPivot() * Vector3.new(0, 2, 0)
		for _, part in held.model:GetChildren() do -- ничто не остаётся в стене и не проваливается
			if part:IsA("BasePart") and part.Name ~= "Flesh" then
				part.CanCollide = part.Transparency < 1
				part.AssemblyLinearVelocity, part.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
				local way = part.Position - from
				local hit = workspace:Raycast(from, way + way.Unit * 1.2, params)
				if hit then
					part.CFrame += from + way.Unit * math.max(hit.Distance - 1.6, 0) - part.Position
				end
			end
		end
		return
	end
	local _, yaw = root.CFrame:ToOrientation()
	root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
	task.delay(if push then 1.1 else 0.15, function()
		if humanoid.Parent and root.Parent and humanoid.Health > 0 then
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
local function finish()
	local session = now
	now = nil
	if not session then
		return
	end
	release(session)
	for _, item in session.extras do
		if typeof(item) == "RBXScriptConnection" then
			item:Disconnect()
		else
			item:Destroy()
		end
	end
	session.model:Destroy()
	session.gui:Destroy()
	local humanoid = humanoidOf(session)
	local root = session.character:FindFirstChild("HumanoidRootPart")
	if root then -- мог висеть вниз головой
		local _, yaw = root.CFrame:ToOrientation()
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	if humanoid then
		humanoid.CameraOffset = Vector3.zero
		if humanoid.Health > 0 then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end
end
local function panel(player)
	local gui = make("ScreenGui", nil, { Name = "SpiderPanel", ResetOnSpawn = false })
	for _, info in { { "SpiderGrab", "СХВАТИТЬ", 110, 36, 76 }, { "SpiderStab", "ПРОТКНУТЬ", 194, 36, 66 }, { "SpiderImpale", "НАКОЛОТЬ", 268, 36, 66 }, { "SpiderBite", "УКУС", 110, 120, 66 }, { "SpiderRun", "БЕГ", 184, 110, 58 }, { "SpiderAlert", "КРИК", 250, 110, 58 }, { "SpiderFollow", if player:GetAttribute("SpiderFollow") then "КАМЕРА ВКЛ" else "КАМЕРА ВЫКЛ", 250, 176, 54 } } do
		local button = make("TextButton", gui, {
			Name = info[1], Text = info[2], Font = Enum.Font.GothamBold, TextScaled = true, TextWrapped = true, TextColor3 = Color3.fromHex("#F0F1F4"),
			BackgroundColor3 = Color3.fromHex("#6B6E75"), BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -info[3], 1, -info[4]), Size = UDim2.fromOffset(info[5], info[5]),
		})
		button:SetAttribute("Live", true)
		make("UITextSizeConstraint", button, { MaxTextSize = 12 })
		make("UIPadding", button, { PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5) })
		make("UICorner", button, { CornerRadius = UDim.new(1, 0) })
		make("UIStroke", button, { Color = Color3.fromHex("#C9CBD1"), Transparency = 0.5, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	end
	return api.add(gui, player:WaitForChild("PlayerGui"))
end
local start
function start(player)
	finish()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Spider"
	model:SetAttribute("MonsterPart", true) -- monster.luau уберёт вместе с превращением
	humanoid.PlatformStand = true
	local joint = make("Attachment", root, { Name = "SpiderJoint" })
	local runner = make("LinearVelocity", root, { Name = "SpiderRunner", Attachment0 = joint, MaxForce = math.huge, VectorVelocity = Vector3.zero, RelativeTo = Enum.ActuatorRelativeTo.World })
	local turn = make("AlignOrientation", root, { Name = "SpiderTurn", Attachment0 = joint, Mode = Enum.OrientationAlignmentMode.OneAttachment, MaxTorque = math.huge, Responsiveness = 60, CFrame = root.CFrame.Rotation })
	local base = CFrame.new(0, -Spider.STAND, 0)
	local feet = {}
	for index, info in Spider.LIMBS do
		feet[index] = base * (info.rest + Vector3.new(0, if index > 4 then 0 else Spider.ANKLE, 0))
	end
	local places = Spider.solve(base, feet, Spider.clip("idle", 0), 0)
	for _, stick in Spider.STICKS do
		local cone = shard and stick[1]:sub(1, 5) == "Prong"
		local at = places[stick[1]] * (if cone then shard[2] else CFrame.identity)
		local part = if cone then shard[1]:Clone() else Instance.new("Part")
		if not cone then
			part.Size, part.Shape = stick[2], if stick[4] then Enum.PartType.Ball else Enum.PartType.Block
		end
		for name, value in {
			Name = stick[1], Color = stick[3], Material = Enum.Material.SmoothPlastic, CanCollide = false, CanTouch = false, CanQuery = false, Anchored = false,
			Massless = true, CFrame = root.CFrame * at, CastShadow = not hide and stick[2].Y > 1, Transparency = if hide then 1 else 0,
		} do
			part[name] = value
		end
		part:SetAttribute("Offset", if cone then shard[2] else nil)
		make("Motor6D", part, { Name = "Hold", Part0 = root, Part1 = part, C0 = at })
		part.Parent = model
	end
	for _, item in hide or {} do
		local skin = item[1]:Clone()
		skin.CFrame = root.CFrame * item[2]
		make("Weld", skin, { Name = "Fit", Part0 = root, Part1 = skin, C0 = item[2] })
		skin.Parent = model
	end
	model.Parent = character
	make("ObjectValue", model, { Name = "Prey" }) -- к кому тянется шип
	-- Невидимый шар вокруг тела: в него попадают мечи и пистолеты
	local hull = make("Part", nil, { Name = "SpiderHull", Shape = Enum.PartType.Ball, Size = Vector3.one * 5.6, Transparency = 1, Massless = true, CanCollide = false, CFrame = root.CFrame * CFrame.new(0, 4, 0) })
	hull:SetAttribute("MonsterPart", true)
	make("Weld", hull, { Part0 = root, Part1 = hull, C0 = CFrame.new(0, 4, 0) })
	hull.CollisionGroup, hull.Parent = root.CollisionGroup, character
	humanoid.CameraOffset = Vector3.new(0, 5, 0)
	now = { player = player, character = character, model = model, extras = { hull, runner, turn, joint }, gui = panel(player), running = false, till = 0, clip = "alert", hurt = 0, lit = 0, health = humanoid.Health }
	local session = now
	play(session, "alert")
	-- Ранили: поджал ноги
	table.insert(session.extras, humanoid.HealthChanged:Connect(function(health)
		local lost = session.health - health
		session.health = health
		if lost > 2 and health > 0 and os.clock() - session.hurt > 2.5 and os.clock() > session.till and not session.held then
			session.hurt = os.clock()
			play(session, "hit")
		end
	end))
	task.spawn(function()
		local params = RaycastParams.new()
		while now == session and model:IsDescendantOf(workspace) do
			task.wait(0.25)
			if session.held and not session.held.dead and (session.held.humanoid.Health <= 0 or not session.held.root.Parent) then
				release(session)
			end
			-- Светят фонарём в глаза: закрывается
			for _, other in Players:GetPlayers() do
				local body = other ~= player and other.Character
				local tool, head = body and body:FindFirstChild("Фонарик"), body and body:FindFirstChild("HumanoidRootPart")
				local lens = tool and tool:FindFirstChild("Lens")
				local light = lens and lens:FindFirstChildOfClass("PointLight")
				if light and light.Enabled and light.Brightness > 0.05 and head and os.clock() - session.lit > 6 and os.clock() > session.till then
					local eye = root.CFrame * Vector3.new(0, 4.4, -1)
					local way = eye - head.Position
					params.FilterDescendantsInstances = { body, character }
					if way.Magnitude < 45 and way.Magnitude > 1 and ((way * Vector3.new(1, 0, 1)).Unit):Dot(head.CFrame.LookVector) > 0.9 and root.CFrame.LookVector:Dot(way) < 0
						and not session.held and not workspace:Raycast(head.Position, way, params) then
						session.lit = os.clock()
						play(session, "light")
					end
				end
			end
		end
		if now == session then
			finish()
			task.wait(1.5) -- превратили ещё раз поверх: тело убрано, а вид прежний
			if not now and player.Character == character and character.Parent and humanoid.Health > 0 and player:GetAttribute("MonsterKind") == "spider" then
				start(player)
			end
		end
	end)
end

-- КРОВЬ. Брызги из раны, пятна на полу, стенах и потолке вокруг, клочья, кровь на самом пауке
local BLOOD, DARKER = Color3.fromRGB(112, 5, 9), Color3.fromRGB(62, 2, 5)
local stains = {}
local function shade()
	return BLOOD:Lerp(DARKER, math.random())
end
local function blot(at, normal, wide, life)
	local part = make("Part", workspace, {
		Name = "SpiderBlood", Shape = Enum.PartType.Cylinder, Material = Enum.Material.SmoothPlastic, Color = shade(), Reflectance = 0.06, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Size = Vector3.new(0.05, 0.1, 0.1), CFrame = CFrame.lookAlong(at + normal * (0.02 + math.random() * 0.03), normal) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.random() * 6, 0, 0),
	})
	TweenService:Create(part, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.05, wide, wide * (0.55 + math.random() * 0.45)) }):Play()
	TweenService:Create(part, TweenInfo.new(5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, life - 5), { Transparency = 1 }):Play()
	Debris:AddItem(part, life)
	table.insert(stains, part)
	if #stains > 160 then
		stains[1]:Destroy()
		table.remove(stains, 1)
	end
end
-- Пятно неровное: большое, вокруг капли, а со стены ещё и стекает
local function stain(hit, wide)
	local normal = hit.Normal
	local side = if math.abs(normal.Y) < 0.9 then normal:Cross(Vector3.yAxis).Unit else Vector3.xAxis
	local other = normal:Cross(side)
	blot(hit.Position, normal, wide, 45)
	for _ = 1, math.random(2, 4) do
		local angle, far = math.random() * 6.28, wide * (0.45 + math.random() * 0.7)
		blot(hit.Position + side * math.cos(angle) * far + other * math.sin(angle) * far, normal, wide * (0.12 + math.random() * 0.3), 45)
	end
	if math.abs(normal.Y) < 0.5 and hit.Position.Y > 2 then
		for _ = 1, 2 do
			local long, thin = 1.5 + math.random() * 3.5, 0.08 + math.random() * 0.12
			local top = CFrame.lookAlong(hit.Position + side * (math.random() - 0.5) * wide * 0.7 + normal * 0.03, normal)
			local drip = make("Part", workspace, { Name = "SpiderBlood", Material = Enum.Material.SmoothPlastic, Color = shade(), Reflectance = 0.06, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = Vector3.new(thin, 0.05, 0.05), CFrame = top })
			TweenService:Create(drip, TweenInfo.new(3 + math.random() * 3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Size = Vector3.new(thin, long, 0.05), CFrame = top * CFrame.new(0, -long / 2, 0) }):Play()
			Debris:AddItem(drip, 42)
		end
	end
end
-- Разлетается во все стороны и остаётся там, куда долетело; way - куда сильнее
local function splash(center, count, far, way)
	local params = around()
	for index = 1, count do
		local angle, tall = math.random() * 6.28, math.random() * 2 - 1
		local flat = math.sqrt(1 - tall * tall)
		local to = Vector3.new(math.cos(angle) * flat, tall - 0.35, math.sin(angle) * flat) + (way or Vector3.zero)
		local hit = workspace:Raycast(center, if index <= 2 then Vector3.new(to.X, -6, to.Z).Unit * 30 else to.Unit * far, params)
		if hit then
			task.delay(hit.Distance / 55, stain, hit, if index <= 2 then 2.5 + math.random() * 2.5 else 0.7 + math.random() * 1.6)
		end
	end
end
-- Струи из раны толчками, всё слабее: at - место и направление (вверх по Y) относительно детали
local function gush(part, at, seconds, power)
	local spot = make("Attachment", part, { Name = "Wound", CFrame = at })
	local jet = make("ParticleEmitter", spot, {
		Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(BLOOD, DARKER), LightInfluence = 1, Rate = 0, EmissionDirection = Enum.NormalId.Top,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.12) }), Squash = NumberSequence.new(1.4), Orientation = Enum.ParticleOrientation.VelocityParallel,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(power * 0.5, power), SpreadAngle = Vector2.new(16, 16), Acceleration = Vector3.new(0, -70, 0),
	})
	local mist = make("ParticleEmitter", spot, {
		Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(BLOOD), LightInfluence = 1, Rate = 0, EmissionDirection = Enum.NormalId.Top,
		Size = NumberSequence.new(0.5, 2.2), Transparency = NumberSequence.new(0.45, 1), Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(2, power * 0.35), SpreadAngle = Vector2.new(70, 70), Drag = 4, RotSpeed = NumberRange.new(-90, 90), Rotation = NumberRange.new(0, 360),
	})
	Debris:AddItem(spot, seconds + 1.5)
	task.spawn(function()
		task.wait(0.05)
		local began = os.clock()
		while spot.Parent and os.clock() - began < seconds do
			local left = 1 - (os.clock() - began) / seconds
			jet.Speed = NumberRange.new(power * 0.3 * left, power * (0.35 + 0.65 * left))
			jet:Emit(math.ceil(34 * left))
			mist:Emit(math.ceil(8 * left))
			task.wait(0.28)
		end
	end)
	return spot
end
local function gibs(center, count, way)
	for _ = 1, count do
		local bit = make("Part", nil, { Name = "SpiderGib", Color = shade(), Material = Enum.Material.SmoothPlastic, Reflectance = 0.05, CanTouch = false, CanQuery = false, Size = Vector3.new(math.random(12, 42), math.random(10, 26), math.random(12, 42)) / 100, CFrame = CFrame.new(center) * CFrame.Angles(math.random() * 6, math.random() * 6, 0) })
		bit.Parent = workspace
		bit.AssemblyLinearVelocity = Vector3.new(math.random(-22, 22), math.random(4, 30), math.random(-22, 22)) + (way or Vector3.zero)
		Debris:AddItem(bit, 9)
	end
end
-- Кровь остаётся на шипе, челюстях или кистях и понемногу сходит
local function soak(session, prefix)
	for _, part in session.model:GetChildren() do
		if part:IsA("BasePart") and part.Name:match("^%a+") == prefix then
			for _ = 1, if hide then 3 else 0 do -- палки не видно: кровь пятнами на коже
				local size = part.Size
				local long, wide = math.random() - 0.5, math.max(size.X, size.Z) * 0.42
				local turn = CFrame.Angles(0, math.random() * 6.28, 0)
				if prefix == "Prong" then
					wide *= 0.55 - long * 0.9
				end
				local blot = make("Part", nil, { Name = "SpiderBlot", Shape = Enum.PartType.Ball, Color = shade(), Material = Enum.Material.SmoothPlastic, Reflectance = 0.05, Massless = true, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false, Size = Vector3.one * math.random(14, 34) / 100 })
				make("Weld", blot, { Part0 = part, Part1 = blot, C0 = CFrame.new(0, long * size.Y * 0.8, 0) * turn * CFrame.new(wide, 0, 0) })
				blot.Parent = part
				TweenService:Create(blot, TweenInfo.new(14, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 16), { Size = Vector3.one * 0.05 }):Play()
				Debris:AddItem(blot, 30)
			end
			local clean = part:GetAttribute("Clean") or part.Color
			part:SetAttribute("Clean", clean)
			part.Color = clean:Lerp(BLOOD, 0.75 + math.random() * 0.2)
			TweenService:Create(part, TweenInfo.new(14, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 16), { Color = clean }):Play()
		end
	end
end
-- Тело обмякает: конечности свободно гнутся, туловище цело. У новых фигур шаровые суставы уже есть под анимацией, а поясницу и
-- корень движок после смерти отключает - их сращиваем
local function limp(model)
	local ready = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BallSocketConstraint") and item.Attachment1 then
			ready[item.Attachment1.Parent], ready[item.Attachment0.Parent] = true, true
		end
	end
	for _, item in model:GetDescendants() do
		local rig = item:IsA("AnimationConstraint") and item.Attachment0 and item.Attachment1
		local name = item.Name
		if rig or item:IsA("Motor6D") and item.Part0 and item.Part1 then
			local a, b = if rig then item.Attachment0.Parent else item.Part0, if rig then item.Attachment1.Parent else item.Part1
			local trunk = name:find("Root") or name:find("Waist")
			if trunk and rig then
				make("WeldConstraint", b, { Name = name, Part0 = a, Part1 = b })
				item:Destroy()
			elseif not trunk and (rig or name:find("Shoulder") or name:find("Hip") or name:find("Elbow") or name:find("Knee") or name:find("Neck") or name:find("Wrist") or name:find("Ankle")) then
				if not (rig and ready[a] and ready[b]) then
					local stiff = name:find("Neck") or name:find("Wrist") or name:find("Ankle")
					make("BallSocketConstraint", a, {
						Name = "Limp", LimitsEnabled = true, UpperAngle = if stiff then 30 else 70, TwistLimitsEnabled = true, TwistLowerAngle = -30, TwistUpperAngle = 30, MaxFrictionTorque = 12,
						Attachment0 = if rig then item.Attachment0 else make("Attachment", a, { CFrame = item.C0 }), Attachment1 = if rig then item.Attachment1 else make("Attachment", b, { CFrame = item.C1 }),
					})
				end
				make("NoCollisionConstraint", a, { Part0 = a, Part1 = b })
				b.CanCollide = true
				item:Destroy()
			end
		end
	end
end
shared.Limp = limp -- и для live/bodies.luau
local function slay(humanoid, model)
	humanoid.BreakJointsOnDeath, humanoid.RequiresNeck = false, false
	humanoid.Health = 0
	limp(model)
end
local function wound(humanoid, model, amount)
	if humanoid.Health <= amount then
		slay(humanoid, model)
	else
		humanoid:TakeDamage(amount)
	end
end
-- Делит тело по поясу: верхняя и нижняя половины, на срезах рана
local function halve(model)
	local upper, lower = model:FindFirstChild("UpperTorso"), model:FindFirstChild("LowerTorso")
	local torso = model:FindFirstChild("Torso")
	if upper and lower then
		for _, item in model:GetDescendants() do
			if (item:IsA("JointInstance") or item:IsA("WeldConstraint") or item:IsA("AnimationConstraint")) and item.Name:find("Waist") then
				item:Destroy()
			elseif item:IsA("Constraint") and item.Attachment0 and item.Attachment1 then
				local a, b = item.Attachment0.Parent, item.Attachment1.Parent
				if a == upper and b == lower or a == lower and b == upper then
					item:Destroy()
				end
			end
		end
	elseif torso then -- у R6 туловище цельное: вместо него два куска
		local size = torso.Size
		local function piece(name, y)
			local part = make("Part", nil, { Name = name, Size = Vector3.new(size.X, size.Y / 2, size.Z), CFrame = torso.CFrame * CFrame.new(0, y * size.Y / 4, 0), Color = torso.Color, Material = torso.Material, CanCollide = true })
			part.CollisionGroup, part.Parent = torso.CollisionGroup, model
			return part
		end
		upper, lower = piece("TorsoTop", 1), piece("TorsoLow", -1)
		make("WeldConstraint", lower, { Part0 = lower, Part1 = torso })
		for _, item in model:GetDescendants() do
			if item:IsA("Attachment") and item.Parent == torso then
				local at = item.WorldCFrame
				item.Parent = if torso.CFrame:PointToObjectSpace(at.Position).Y > -0.2 then upper else lower
				item.WorldCFrame = at
			elseif item:IsA("NoCollisionConstraint") and item.Part0 == torso then
				item:Clone().Parent = item.Parent
				item.Part0 = upper
				make("NoCollisionConstraint", lower, { Part0 = lower, Part1 = item.Part1 })
			end
		end
		torso.Transparency, torso.CanCollide = 1, false
		for _, item in torso:GetChildren() do
			if item:IsA("Decal") then
				item.Transparency = 1
			end
		end
	else
		return nil
	end
	for part, sign in { [upper] = -1, [lower] = 1 } do
		local size = part.Size
		for index = 1, 6 do -- рваный край
			local wide = if index == 1 then Vector3.new(size.X * 0.92, 0.16, size.Z * 0.9) else Vector3.new(0.2 + math.random() * 0.4, 0.2 + math.random() * 0.5, 0.2 + math.random() * 0.35)
			local at = part.CFrame * CFrame.new(if index == 1 then 0 else (math.random() - 0.5) * size.X * 0.7, sign * size.Y / 2, if index == 1 then 0 else (math.random() - 0.5) * size.Z * 0.5)
			local flesh = make("Part", nil, { Name = "Flesh", Color = shade(), Material = Enum.Material.SmoothPlastic, Reflectance = 0.06, Massless = true, CanCollide = false, CanQuery = false, CanTouch = false, Size = wide, CFrame = at * CFrame.Angles(0, if index == 1 then 0 else math.random() * 6, if index == 1 then 0 else math.random() - 0.5) })
			make("WeldConstraint", flesh, { Part0 = part, Part1 = flesh })
			flesh.Parent = model
		end
		gush(part, CFrame.new(0, sign * size.Y / 2, 0) * CFrame.Angles(if sign < 0 then math.pi else 0, 0, 0), 4, 26)
	end
	return upper, lower
end

-- Кого можно ударить
local function soul(session, model)
	local humanoid, body = model:FindFirstChildOfClass("Humanoid"), model:FindFirstChild("HumanoidRootPart")
	if model ~= session.character and humanoid and body and humanoid.Health > 0 and body.AssemblyRootPart == body and not model:FindFirstChildOfClass("ForceField") and not model:GetAttribute("Pinned") then
		return humanoid, body
	end
	return nil
end
-- Ближайший, до кого дотянется, с любой стороны: шип достаёт и назад через спину, к остальным атакам паук поворачивается сам
local function prey(session, root, far)
	local middle = root.CFrame * Vector3.new(0, Spider.BODY - Spider.STAND, 0)
	local best, near = nil, far
	local params = RaycastParams.new()
	for _, model in workspace:GetChildren() do
		if model:IsA("Model") then
			local _, body = soul(session, model)
			local way = body and body.Position - middle
			if body and way.Magnitude < near then
				params.FilterDescendantsInstances, params.RespectCanCollide = { session.character, model }, true
				if not workspace:Raycast(middle, way, params) then
					best, near = body, way.Magnitude
				end
			end
		end
	end
	return best
end
local function shake(model, amount)
	local victim = Players:GetPlayerFromCharacter(model)
	if victim then
		api.camera(victim, { Shake = amount })
	end
end
-- Начать атаку по ближайшему и дождаться удара: корень паука, цель и её тело
local function lunge(session, clip, far)
	local root = session.character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local goal = prey(session, root, far)
	session.model.Prey.Value = goal
	play(session, clip)
	task.wait(Spider.HIT[clip])
	if now ~= session or session.clip ~= clip or not root.Parent then
		return nil
	end
	local model = goal and goal.Parent
	local humanoid, body
	if model then
		humanoid, body = soul(session, model)
	end
	if humanoid and (body.Position - root.Position).Magnitude > far + 7 then -- успел убежать
		humanoid = nil
	end
	return root, humanoid, body, model
end
-- Где добыча и её половины относительно корня паука в миг t движения: то же считает каждый экран
local function spots(mode, clip, t)
	local base, feet = CFrame.new(0, -Spider.STAND, 0), {}
	for index, info in Spider.LIMBS do
		feet[index] = base * info.rest
	end
	local pose = Spider.clip(clip or "idle", t or 0)
	if not clip and mode == "spike" then
		pose.w, pose.d = Spider.HOLD.w, Spider.HOLD.d
	end
	pose.mode = mode
	return Spider.solve(base, feet, pose, 0)
end
local function hold(session, mode, root, humanoid, body, model)
	local light = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and not part.Massless then
			part.Massless, light[part] = true, true
		end
	end
	humanoid.Sit, humanoid.PlatformStand = false, true
	root.RootPriority = 100
	session.model:SetAttribute("Hold", mode)
	-- Место добычи каждый кадр ставит src/client/Spider, у сервера - среднее
	local grip = make("Motor6D", nil, { Name = "SpiderGrip", Part0 = root, Part1 = body, C0 = root.CFrame:ToObjectSpace(body.CFrame) })
	grip.Parent = root
	if not root.Anchored then
		root:SetNetworkOwner(session.player)
	end
	local held = { model = model, root = body, humanoid = humanoid, grips = { grip }, light = light, mode = mode }
	session.held = held
	label(session)
	shake(model, 1.5)
	task.delay(0.5, function()
		if grip.Parent then
			grip.C0 = spots(mode).Grip
		end
	end)
	return held
end
-- Что делать с добычей: сыграть движение и дождаться удара
local function finisher(session, clip)
	local held = session.held
	play(session, clip)
	task.wait(Spider.HIT[clip])
	if now ~= session or not held or session.held ~= held or held.dead or not held.root.Parent or held.humanoid.Health <= 0 then
		return nil
	end
	held.grips[1].C0 = spots(held.mode, clip, Spider.HIT[clip]).Grip
	task.wait(0.03) -- тело перейдёт на новое место
	return held
end
local function drop(session, held, after, push) -- мёртвого выпускает чуть погодя
	task.delay(after, function()
		if now == session and session.held == held then
			release(session, push)
		end
	end)
end

-- ПРОТКНУТЬ: насквозь и обратно
local function stab(session)
	local root, humanoid, body, model = lunge(session, "stab", Spider.REACH + 2)
	if humanoid then
		local way = (body.Position - root.Position).Unit
		gush(body, body.CFrame:ToObjectSpace(CFrame.lookAlong(body.Position + way * 0.5, way) * CFrame.Angles(-math.pi / 2, 0, 0)), 2.2, 30)
		splash(body.Position, 7, 22, way)
		gibs(body.Position, 3, way * 16)
		soak(session, "Prong")
		wound(humanoid, model, DAMAGE.stab)
		Spider.hear(body, "stab", 2)
		Spider.hear(body, "splat", 0.9)
		shake(model, 2)
		api.camera(session.player, { Shake = 0.8 })
		task.wait(0.16) -- выдернул: кровь с другой стороны
		if body.Parent then
			Spider.hear(body, "squish", 1.1, 1.3)
			gush(body, body.CFrame:ToObjectSpace(CFrame.lookAlong(body.Position - way * 0.5, -way) * CFrame.Angles(-math.pi / 2, 0, 0)), 1.6, 22)
		end
	end
end
-- НАКОЛОТЬ: остаётся на шипе
local function impale(session)
	local root, humanoid, body, model = lunge(session, "impale", Spider.REACH + 2)
	if humanoid then
		local way = (body.Position - root.Position).Unit
		gush(body, CFrame.new(0, 0.2, 0.5) * CFrame.Angles(math.pi / 2, 0, 0), 2.5, 28)
		splash(body.Position, 7, 22, way)
		gibs(body.Position, 3, way * 14)
		soak(session, "Prong")
		Spider.hear(body, "stab", 2, 0.9)
		Spider.hear(body, "squish", 1.2)
		wound(humanoid, model, DAMAGE.impale)
		api.camera(session.player, { Shake = 0.8 })
		if humanoid.Health <= 0 then
			return
		end
		local held = hold(session, "spike", root, humanoid, body, model)
		task.spawn(function() -- пока висит, кровь капает на пол
			while session.held == held and not held.dead and body.Parent do
				task.wait(0.55)
				gush(body, CFrame.new(0, -1, 0) * CFrame.Angles(math.pi, 0, 0), 0.1, 6)
				Spider.hear(body, "drip", 0.35)
				local hit = workspace:Raycast(body.Position, Vector3.new(0, -40, 0), around())
				if hit then
					blot(hit.Position + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 1.6, hit.Normal, 0.3 + math.random() * 0.7, 30)
				end
			end
		end)
	end
end
-- СХВАТИТЬ: обеими руками
local function seize(session)
	local root, humanoid, body, model = lunge(session, "seize", 13)
	if humanoid then
		Spider.hear(body, "fall", 1, 1.3)
		hold(session, "arms", root, humanoid, body, model)
	end
end
-- РАЗОРВАТЬ: руками в стороны или раскрытием шипа внутри
local function tear(session)
	local arms = session.held.mode == "arms"
	local held = finisher(session, if arms then "rip" else "split")
	if not held then
		return
	end
	held.dead = true
	local root, body, model = session.character:FindFirstChild("HumanoidRootPart"), held.root, held.model
	local center = body.Position
	local middle = body.CFrame
	slay(held.humanoid, model)
	local upper, lower = halve(model)
	if upper and root then
		local apart = spots(held.mode, if arms then "rip" else "split", 0.9)
		for name, part in { SpiderHalfA = upper, SpiderHalfB = lower } do
			local grip = make("Motor6D", nil, { Name = name, Part0 = root, Part1 = part, C0 = apart[name:sub(7)], C1 = part.CFrame:ToObjectSpace(middle) })
			grip.Parent = root
			table.insert(held.grips, grip)
		end
		held.grips[1]:Destroy()
	end
	local heard = lower or body
	TweenService:Create(Spider.hear(heard, "rip", 2, 1.5), TweenInfo.new(0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 0.9), { Volume = 0 }):Play() -- запись длинная
	Spider.hear(heard, "crack", 2, 0.85)
	Spider.hear(heard, "splat", 1.8)
	splash(center, 22, 30)
	gibs(center, 14)
	soak(session, if arms then "Finger" else "Prong")
	soak(session, "Fang")
	shake(model, 3)
	api.camera(session.player, { Shake = 1.6 })
	drop(session, held, if arms then 0.5 else 0.42)
end
-- Перекушенный: рана на шее и плечах
local function bitten(session, humanoid, body, model, way)
	slay(humanoid, model)
	local chest = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or body
	gush(chest, CFrame.new(0, chest.Size.Y / 2, 0), 3.5, 32)
	gush(chest, CFrame.new(0, 0, -0.4) * CFrame.Angles(-math.pi / 2, 0, 0), 2.5, 20)
	Spider.hear(chest, "crack", 2)
	Spider.hear(chest, "splat", 1.5)
	splash(body.Position, 16, 26, way)
	gibs(body.Position + Vector3.yAxis, 9, way)
	soak(session, "Fang")
	soak(session, "Jaw")
	shake(model, 3)
end
-- УКУС: убивает сразу. Схваченного подносит к пасти, иначе бросается вперёд
local function bite(session)
	if not session.held then
		local root, humanoid, body, model = lunge(session, "bite", 15)
		if not root then
			return
		end
		api.camera(session.player, { Shake = 0.8 })
		if humanoid then
			bitten(session, humanoid, body, model, root.CFrame.LookVector)
			if not body.Anchored then
				body:SetNetworkOwner(nil)
				body.AssemblyLinearVelocity = root.CFrame.LookVector * 22 + Vector3.new(0, 16, 0)
			end
		end
		if shared.Barriers then
			for _, part in workspace:GetPartBoundsInBox(root.CFrame * CFrame.new(0, 1, -7), Vector3.new(7, 8, 9)) do
				local wall = part:FindFirstAncestorOfClass("Model")
				if wall and wall.Parent and wall.Parent.Name == "Barriers" then
					shared.Barriers.smash(wall, root.CFrame.LookVector, 150)
				end
			end
		end
		return
	end
	local held = finisher(session, if session.held.mode == "arms" then "chew" else "eat")
	if held then
		held.dead = true
		bitten(session, held.humanoid, held.root, held.model)
		api.camera(session.player, { Shake = 1 })
		task.wait(0.26) -- второй раз
		if held.root.Parent then
			Spider.hear(held.root, "crack", 1.6, 1.15)
			Spider.hear(session.model.Maw, "chew", 1.3)
			splash(held.root.Position, 7, 18)
			gibs(held.root.Position, 5)
		end
		drop(session, held, 0.3)
	end
end
-- Общее с другими монстрами: live/harken.luau
shared.Gore = { splash = splash, wound = wound, soul = soul, shake = shake }
-- БРОСИТЬ из рук туда, куда смотрит камера, или СБРОСИТЬ с шипа
local function throw(session)
	local arms = session.held.mode == "arms"
	local held = finisher(session, if arms then "toss" else "shed")
	local root = session.character:FindFirstChild("HumanoidRootPart")
	if held and root then
		local look = root.CFrame.LookVector
		release(session, if arms then look * 95 + Vector3.new(0, 28, 0) else look * 30 + Vector3.new(0, -12, 0))
		if not arms then
			gush(held.root, CFrame.new(0, 0.2, -0.5) * CFrame.Angles(-math.pi / 2, 0, 0), 2, 24)
			Spider.hear(held.root, "squish", 1.3)
			splash(held.root.Position, 8, 22, look)
		end
		wound(held.humanoid, held.model, if arms then DAMAGE.toss else DAMAGE.shed)
		shake(held.model, 2)
	end
end
api.onInput(function(player, kind, value, look)
	local session = now
	if kind == "gaze" then -- куда паук смотрит от первого лица: по атрибуту рука с шипом поворачивается на экранах у всех
		if session and session.player == player then
			session.model:SetAttribute("View", if look and look.Magnitude > 0.5 and look.Magnitude < 2 then look.Unit else nil)
		end
		return
	end
	if kind ~= "button" or not session or session.player ~= player then
		return
	elseif value == "SpiderRun" then
		session.running = not session.running
		session.gui.SpiderRun.Text = if session.running then "ШАГ" else "БЕГ"
		pace(session)
	elseif value == "SpiderFollow" then -- поворачиваться ли телом за камерой
		local on = not player:GetAttribute("SpiderFollow")
		player:SetAttribute("SpiderFollow", on)
		session.gui.SpiderFollow.Text = if on then "КАМЕРА ВКЛ" else "КАМЕРА ВЫКЛ"
	elseif os.clock() < session.till then
		return
	elseif session.held and session.held.dead then
		return
	elseif value == "SpiderGrab" then
		if session.held then
			tear(session)
		else
			seize(session)
		end
	elseif value == "SpiderStab" then
		if session.held then
			throw(session)
		else
			stab(session)
		end
	elseif value == "SpiderImpale" and not session.held then
		impale(session)
	elseif value == "SpiderBite" then
		bite(session)
	elseif value == "SpiderAlert" then
		play(session, "alert")
		api.camera(player, { Shake = 0.8 })
	end
end)

api.eachPlayer(function(player)
	local function check()
		if player:GetAttribute("MonsterKind") == "spider" then
			if not now or now.character ~= player.Character then
				start(player)
			end
		elseif now and now.player == player then
			finish()
		end
	end
	api.connect(player:GetAttributeChangedSignal("MonsterKind"), check)
	check()
end)
api.connect(Players.PlayerRemoving, function(player)
	if now and now.player == player then
		finish()
	end
end)
api.onStop(finish)
return "Паук готов"
