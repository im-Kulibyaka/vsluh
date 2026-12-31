-- Монстр «Жало»: маленькое летающее насекомое меньше игрока, спереди длинный шип. Превращает monster.luau (вид "stinger").
-- Полёт, наводку и рывок делает устройство владельца (src/client/Stinger), здесь тело, кнопка и урон.
local api = ...
local Players = game:GetService("Players")
local InsertService = game:GetService("InsertService")
local DAMAGE, PAUSE = 80, 0.9
local SCALE, SPIKE = 0.11, 3.6 -- размер тела и длина хоботка
local SPEED, DASH, TIP = 95, 240, 4.8 -- полёт, рывок, докуда от середины тела достаёт хоботок (читает src/client/Stinger)
local MOSQUITO = 70854377 -- Giant Mosquito, Hypermatter: без скриптов, взят владельцем в инвентарь, иначе не загрузится
local BUZZ = "rbxassetid://122874011826341"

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
	-- Глаза и тело лежат вдоль оси X модели, глаза впереди
	local eyes, bodies, spike = {}, {}, nil
	for _, part in source:GetDescendants() do
		local mesh = part:IsA("BasePart") and part:FindFirstChildOfClass("SpecialMesh")
		if not mesh then
			continue
		elseif part.Size == Vector3.new(3, 3, 3) then
			table.insert(eyes, part)
		elseif mesh.MeshType == Enum.MeshType.Sphere and part.Transparency == 0 then
			table.insert(bodies, part)
		elseif mesh.MeshType == Enum.MeshType.FileMesh and (not spike or part.Position.X > spike.Position.X) then
			spike = part -- самый передний конус, остальные - когти
		end
	end
	local face, middle = (eyes[1].Position + eyes[2].Position) / 2, Vector3.zero
	for _, part in bodies do
		middle += part.Position / #bodies
	end
	local center = CFrame.lookAlong(Vector3.new(middle.X, middle.Y, face.Z), Vector3.xAxis)
	local front = center:PointToObjectSpace(face) * SCALE
	for _, piece in source:GetDescendants() do
		if piece:IsA("BasePart") then
			local part = piece:Clone()
			local mesh = part:FindFirstChildOfClass("SpecialMesh")
			local at = center:ToObjectSpace(piece.CFrame)
			at = at.Rotation + at.Position * SCALE
			part.Name, part.Size = "Body", piece.Size * SCALE
			if mesh and mesh.MeshType == Enum.MeshType.FileMesh then
				mesh.Scale *= SCALE -- у чужой сетки размер свой, от детали не зависит
			end
			if piece == spike then
				part.Name, part.Size = "Spike", Vector3.new(0.2, SPIKE, 0.2)
				mesh.Scale = Vector3.new(mesh.Scale.X, SPIKE / 0.75, mesh.Scale.Z) -- высота этой сетки 0.75
				at = CFrame.new(0, front.Y - 0.2, front.Z - SPIKE / 2 + 0.1) * CFrame.Angles(-math.pi / 2, 0, 0)
			elseif piece.Transparency > 0 then -- крыло машет вокруг нижнего конца, он у спины
				local ends = { at * Vector3.new(0, 0, part.Size.Z / 2), at * Vector3.new(0, 0, -part.Size.Z / 2) }
				part.Name = "Wing"
				part:SetAttribute("Hinge", if ends[1].Y < ends[2].Y then ends[1] else ends[2])
			end
			part:SetAttribute("At", at)
			part.Parent = shape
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
