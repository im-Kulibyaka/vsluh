-- Монстр «Жало»: маленькое летающее насекомое меньше игрока, спереди длинный шип. Превращает monster.luau (вид "stinger").
-- Полёт, бег, наводку, рывок и анимацию делает устройство (src/client/Stinger, поза в src/shared/Mosquito), здесь тело, кнопки и урон.
local api = ...
local Players = game:GetService("Players")
local InsertService = game:GetService("InsertService")
local DAMAGE, PAUSE = 80, 0.9
local SPIKE = 3.6 -- длина хоботка
local SPEED, RUN, DASH, TIP = 95, 60, 240, 4.8 -- полёт, бег, рывок, докуда от середины тела достаёт хоботок (читает src/client/Stinger)
local MOSQUITO = 70854377 -- Giant Mosquito, Hypermatter: без скриптов, взят владельцем в инвентарь, иначе не загрузится
local BUZZ = "rbxassetid://122874011826341"

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Mosquito = require(ReplicatedStorage:WaitForChild("Mosquito", 10))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local old = remotes:FindFirstChild("Sting")
if old then
	old:Destroy()
end
local remote = Instance.new("RemoteEvent")
remote.Name = "Sting"
api.add(remote, remotes)

-- Заготовка тела: смотрит вперёд (-Z), середина в начале координат
local source
for attempt = 1, 4 do
	local ok, result = pcall(InsertService.LoadAsset, InsertService, MOSQUITO)
	if ok then
		source = result
		break
	elseif attempt == 4 then
		error(`Комар не загрузился: {result}`, 0)
	end
	task.wait(attempt)
end
local shape = Instance.new("Model")
shape.Name = "Stinger"
do
	-- Берём из модели её детали (шар, конус, крыло, глаз) и собираем тоньше и подробнее: с суставами, чтобы ожила.
	-- Role говорит src/client/Stinger, что двигать; без Role деталь держится на теле
	local ball, cone, wing, eye
	for _, piece in source:GetDescendants() do
		local mesh = piece:IsA("BasePart") and piece:FindFirstChildOfClass("SpecialMesh")
		if not mesh then
			continue
		elseif piece.Size == Vector3.new(3, 3, 3) then
			eye = piece
		elseif piece.Transparency > 0 then
			wing = piece
		elseif mesh.MeshType == Enum.MeshType.Sphere then
			ball = piece
		elseif mesh.MeshType == Enum.MeshType.FileMesh then
			cone = piece
		end
	end
	local DARK, PALE, BLOOD = Color3.fromRGB(58, 43, 34), Color3.fromRGB(168, 150, 122), Color3.fromRGB(112, 22, 18)
	local function add(from, role, size, at, color, values)
		local part = from:Clone()
		part.Name, part.Size, part.Color = role or "Body", size, color
		part.Material = if from == ball then Enum.Material.Leather else Enum.Material.SmoothPlastic
		if from == cone then -- у этой сетки размер свой: высота 0.75, от детали не зависит
			part:FindFirstChildOfClass("SpecialMesh").Scale = Vector3.new(size.X, size.Y / 0.75, size.Z)
		end
		part:SetAttribute("At", at)
		part:SetAttribute("Role", role)
		for name, value in values or {} do
			part:SetAttribute(name, value)
		end
		part.Parent = shape
		return part
	end
	local V, rod = Vector3.new, Mosquito.rod
	-- Горбатая грудь, шея, голова
	add(ball, nil, V(1.02, 1.12, 1.35), CFrame.new(0, 0.12, 0), DARK)
	add(ball, nil, V(0.7, 0.5, 0.95), CFrame.new(0, 0.55, 0.05), PALE:Lerp(DARK, 0.45))
	add(ball, nil, V(0.4, 0.4, 0.5), CFrame.new(0, -0.02, -0.72), PALE)
	add(ball, nil, V(0.62, 0.6, 0.62), CFrame.new(0, -0.08, -1.05), DARK)
	for _, side in { -1, 1 } do
		add(eye, nil, V(0.42, 0.5, 0.46), CFrame.new(side * 0.23, 0, -1.14), Color3.fromRGB(150, 12, 8)).Reflectance = 0.12
		local root = V(side * 0.12, 0.08, -1.3)
		add(cone, "Feeler", V(0.07, 1.5, 0.07), rod(root, root + V(side * 0.55, 0.5, -1.3)), DARK, { Hinge = root, Side = side })
		for index = 1, 3 do -- волоски усиков
			local from = root + V(side * 0.55, 0.5, -1.3) * (0.15 + index * 0.2)
			for _, way in { V(side * 0.35, 0.05, -0.18), V(-side * 0.1, 0.32, -0.18) } do
				add(cone, "Feeler", V(0.03, 0.4, 0.03), rod(from, from + way), DARK, { Hinge = root, Side = side })
			end
		end
		add(cone, nil, V(0.09, 0.8, 0.09), rod(V(side * 0.12, -0.2, -1.25), V(side * 0.2, -0.3, -2)), PALE)
	end
	add(cone, "Spike", V(0.2, SPIKE, 0.2), rod(V(0, -0.18, -1.2), V(0, -0.22, -1.2 - SPIKE)), Color3.fromRGB(44, 28, 24))
	-- Брюшко: тёмные членики, светлые пояски, к концу наливается кровью
	for index = 1, 7 do
		local wide = 0.74 - math.abs(index - 3) * 0.075
		local at = CFrame.new(0, -0.02 - index * 0.035, 0.45 + index * 0.4) * CFrame.Angles(0.08, 0, 0)
		add(ball, "Tail", V(wide, wide * 0.95, 0.62), at, DARK:Lerp(BLOOD, math.clamp((index - 1) / 4, 0, 0.85)), { Order = index })
		if index < 7 then
			add(ball, "Tail", V(wide * 0.98, wide * 0.93, 0.16), at * CFrame.new(0, -0.015, 0.2), PALE, { Order = index + 0.5 })
		end
	end
	-- Шесть лап: бедро, голень, коготь и светлое колено
	for leg = 1, 6 do
		local thigh, shin, claw, knee = Mosquito.leg(leg, Mosquito.stand(leg))
		add(ball, "Thigh", V(0.24, Mosquito.THIGH + 0.1, 0.24), thigh, DARK, { Leg = leg })
		add(ball, "Shin", V(0.16, Mosquito.SHIN + 0.12, 0.16), shin, DARK:Lerp(PALE, 0.25), { Leg = leg })
		add(cone, "Claw", V(0.11, Mosquito.CLAW, 0.11), claw, DARK, { Leg = leg })
		add(ball, "Knee", V(0.24, 0.24, 0.24), knee, PALE, { Leg = leg })
	end
	-- Крылья узкие и длинные, на больших прожилки
	for _, side in { -1, 1 } do
		for _, hind in { false, true } do
			local long, wide = if hind then 2 else 3.7, if hind then 0.8 else 1.15
			local at = Mosquito.wing(side, hind, 0, 0)
			local function on(from, size, rest, color)
				local part = add(from, "Wing", size, at * rest, color, { Side = side, Hind = hind, Rest = rest })
				part.CastShadow = false
				return part
			end
			on(wing, V(wide, 0.05, long), CFrame.new(0, 0, -long / 2), Color3.fromRGB(205, 200, 178)).Transparency = 0.45
			if not hind then
				for _, lane in { -0.3, 0, 0.3 } do
					on(cone, V(0.05, long * 0.88, 0.05), rod(V(lane * 0.35, 0.02, -0.1), V(lane, 0.02, -long * 0.9)), DARK)
				end
			end
		end
	end
end
source:Destroy()
for _, part in shape:GetChildren() do
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless, part.CastShadow = false, false, false, false, true, false
end

local now -- { player, character, model, extras, gui, last }
local function fx()
	return shared.MonsterFx
end
local function finish()
	local session = now
	now = nil
	if not session then
		return
	end
	for _, item in session.extras do
		item:Destroy()
	end
	session.model:Destroy()
	session.gui:Destroy()
	local humanoid = session.character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end
local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function panel(player)
	local gui = make("ScreenGui", nil, { Name = "StingerPanel", ResetOnSpawn = false })
	local button = make("TextButton", gui, { -- нажимает само устройство (src/client/Stinger)
		Name = "StingerStab", Text = "ПРОНЗИТЬ", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromHex("#F0F1F4"),
		BackgroundColor3 = Color3.fromHex("#6B6E75"), BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -100, 1, -36), Size = UDim2.fromOffset(84, 84),
	})
	make("UICorner", button, { CornerRadius = UDim.new(1, 0) })
	local land = make("TextButton", gui, {
		Name = "StingerLand", Text = "БЕЖАТЬ", Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = Color3.fromHex("#F0F1F4"),
		BackgroundColor3 = Color3.fromHex("#6B6E75"), BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -194, 1, -36), Size = UDim2.fromOffset(66, 66),
	})
	land:SetAttribute("Live", true)
	make("UICorner", land, { CornerRadius = UDim.new(1, 0) })
	make("UIStroke", land, { Color = Color3.fromHex("#C9CBD1"), Transparency = 0.5, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	make("UIStroke", button, { Color = Color3.fromHex("#C9CBD1"), Transparency = 0.5, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	return api.add(gui, player:WaitForChild("PlayerGui"))
end
local function start(player)
	finish()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	humanoid.PlatformStand = true
	character:PivotTo(character:GetPivot() + Vector3.new(0, 4, 0))
	local grip = make("Attachment", root, { Name = "StingGrip" })
	local extras = {
		grip,
		make("LinearVelocity", root, { Name = "StingFly", Attachment0 = grip, MaxForce = math.huge, VectorVelocity = Vector3.zero, RelativeTo = Enum.ActuatorRelativeTo.World }),
		make("AlignOrientation", root, { Name = "StingTurn", Attachment0 = grip, Mode = Enum.OrientationAlignmentMode.OneAttachment, MaxTorque = math.huge, Responsiveness = 60, CFrame = root.CFrame.Rotation }),
		make("Sound", root, { Name = "StingBuzz", SoundId = BUZZ, Looped = true, Volume = 0.5, PlaybackSpeed = 1.25, RollOffMaxDistance = 90 }),
	}
	extras[2]:SetAttribute("Speed", SPEED)
	extras[2]:SetAttribute("Run", RUN)
	extras[2]:SetAttribute("Dash", DASH)
	extras[2]:SetAttribute("Tip", TIP)
	extras[4]:Play()
	local model = shape:Clone()
	model:SetAttribute("MonsterPart", true) -- monster.luau уберёт вместе с превращением
	for _, part in model:GetChildren() do
		part.CFrame = root.CFrame * part:GetAttribute("At")
		make("Motor6D", part, { Name = "Hold", Part0 = root, Part1 = part, C0 = part:GetAttribute("At") })
	end
	model.Parent = character
	now = { player = player, character = character, model = model, extras = extras, gui = panel(player), last = 0 }
	local session = now
	task.spawn(function() -- снято превращение или вышел из игры
		while now == session and model:IsDescendantOf(workspace) do
			extras[4].Volume = if character:GetAttribute("Invisible") then 0 elseif model:GetAttribute("Walking") then 0.12 else 0.5
			task.wait(0.4)
		end
		if now == session then
			finish()
		end
	end)
end

-- На землю и обратно: кнопкой или прыжком
local function walk(player, on)
	if now and now.player == player then
		now.model:SetAttribute("Walking", on)
		local land = now.gui:FindFirstChild("StingerLand")
		if land then
			land.Text = if on then "ЛЕТЕТЬ" else "БЕЖАТЬ"
		end
	end
end
api.onInput(function(player, kind, value)
	if kind == "button" and value == "StingerLand" and now and now.player == player then
		walk(player, not now.model:GetAttribute("Walking"))
	end
end)

-- Шип вошёл в цель: об этом сообщает устройство, здесь проверка и урон
api.connect(remote.OnServerEvent, function(player, model)
	if model == false then
		walk(player, false)
		return
	end
	local session = now
	if not session or player ~= session.player or typeof(model) ~= "Instance" or not model:IsA("Model") or model == session.character or model.Parent ~= workspace then
		return
	end
	local humanoid, root = model:FindFirstChildOfClass("Humanoid"), model:FindFirstChild("HumanoidRootPart")
	local mine = session.character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not mine or model:FindFirstChildOfClass("ForceField") or model:GetAttribute("Pinned") then
		return
	elseif (root.Position - mine.Position).Magnitude > 50 or os.clock() - session.last < PAUSE * 0.8 then
		return
	end
	session.last = os.clock()
	local part = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or root
	if fx() then
		fx().bleed(part, 70)
		fx().sound(part, fx().splat(), 2)
	end
	api.camera(player, { Shake = 1 })
	local victim = Players:GetPlayerFromCharacter(model)
	if victim then
		api.camera(victim, { Shake = 1.5 })
	end
	humanoid:TakeDamage(DAMAGE)
end)

api.eachPlayer(function(player)
	local function check()
		if player:GetAttribute("MonsterKind") == "stinger" then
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
return "Жало готово"
