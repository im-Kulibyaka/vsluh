-- Монстр «Жало»: маленькое летающее насекомое меньше игрока, спереди длинный шип. Превращает monster.luau (вид "stinger").
-- Полёт, наводку и рывок делает устройство владельца (src/client/Stinger), здесь тело, кнопка и урон.
local api = ...
local Players = game:GetService("Players")
local InsertService = game:GetService("InsertService")
local DAMAGE, PAUSE, SCALE = 40, 0.9, 0.34
local LONG, SPIKE = 1.6, 3.2 -- во сколько раз вытянуто тело, длина шипа
local SPEED, DASH, TIP = 95, 240, 4.2 -- полёт, рывок, докуда от середины тела достаёт шип (читает src/client/Stinger)
local BEE = 3126989769 -- BeeMount, Roblox: тело и два отдельных крыла
local BUZZ = "rbxassetid://122874011826341"
local BLACK = Color3.fromRGB(24, 20, 24)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
	local ok, result = pcall(InsertService.LoadAsset, InsertService, BEE)
	if ok then
		source = result:FindFirstChild("BeeMount")
		break
	elseif attempt == 4 then
		error(`Тело не загрузилось: {result}`, 0)
	end
	task.wait(attempt)
end
local shape = Instance.new("Model")
shape.Name = "Stinger"
do
	local trunk, face = source.Torso, source.Head
	-- у этой модели голова впереди: по ней узнаём, куда она смотрит
	local ahead = (face.Position - trunk.Position) * Vector3.new(1, 0, 1)
	local center = CFrame.lookAlong(trunk.Position, ahead.Unit)
	for _, name in { "Torso", "LeftWing", "RightWing" } do
		local part = source[name]:Clone()
		for _, item in part:GetChildren() do
			item:Destroy()
		end
		local at = center:ToObjectSpace(source[name].CFrame)
		part.Name = if name == "Torso" then "Trunk" else name
		part.Size *= if name == "Torso" then Vector3.new(SCALE, SCALE, SCALE * LONG) else Vector3.one * SCALE
		part.TextureID = "" -- без весёлой раскраски
		part.Color = if name == "Torso" then BLACK else Color3.fromRGB(120, 60, 60)
		part.Material = if name == "Torso" then Enum.Material.Slate else Enum.Material.Glass
		part.Transparency = if name == "Torso" then 0 else 0.45
		part:SetAttribute("At", at.Rotation + at.Position * SCALE)
		part.Parent = shape
	end
	local length = trunk.Size.Z * SCALE * LONG
	local function add(name, size, at, color, material)
		local part = Instance.new("Part")
		part.Name, part.Size, part.Color, part.Material = name, size, color, material
		part:SetAttribute("At", at)
		part.Parent = shape
		return part
	end
	local spike = add("Spike", Vector3.new(0.2, SPIKE, 0.2), CFrame.new(0, -0.1, -length / 2 - SPIKE / 2 + 0.35) * CFrame.Angles(-math.pi / 2, 0, 0), Color3.fromRGB(150, 145, 150), Enum.Material.Metal)
	local mesh = Instance.new("SpecialMesh") -- тот же острый конус, что у игл головы
	mesh.MeshType, mesh.MeshId, mesh.Scale, mesh.Parent = Enum.MeshType.FileMesh, "rbxassetid://1033714", Vector3.new(0.24, SPIKE / 0.75, 0.24), spike
	for _, side in { -1, 1 } do
		local eye = add("Eye", Vector3.one * 0.28, CFrame.new(side * 0.34, 0.2, -length / 2 + 0.25), Color3.fromRGB(255, 30, 20), Enum.Material.Neon)
		eye.Shape = Enum.PartType.Ball
	end
end
source.Parent:Destroy()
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
	extras[2]:SetAttribute("Dash", DASH)
	extras[2]:SetAttribute("Tip", TIP)
	extras[4]:Play()
	local model = shape:Clone()
	model:SetAttribute("MonsterPart", true) -- monster.luau уберёт вместе с превращением
	for _, part in model:GetChildren() do
		part.CFrame = root.CFrame * part:GetAttribute("At")
		make("Weld", part, { Name = "Hold", Part0 = root, Part1 = part, C0 = part:GetAttribute("At") })
	end
	model.Parent = character
	now = { player = player, character = character, model = model, extras = extras, gui = panel(player), last = 0 }
	local session = now
	task.spawn(function() -- снято превращение или вышел из игры
		while now == session and model:IsDescendantOf(workspace) do
			extras[4].Volume = if character:GetAttribute("Invisible") then 0 else 0.5
			task.wait(0.4)
		end
		if now == session then
			finish()
		end
	end)
end

-- Шип вошёл в цель: об этом сообщает устройство, здесь проверка и урон
api.connect(remote.OnServerEvent, function(player, model)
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
