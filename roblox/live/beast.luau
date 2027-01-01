-- Монстр «Гончая»: большой зверь на четырёх лапах. Превращает monster.luau (вид "beast"), бег до 10000, прыжки и таран
-- считает устройство (src/client/Beast, поза в src/shared/Beast); здесь тело, кнопка удара, урон и ползунок скорости.
local api = ...
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Beast = require(ReplicatedStorage:WaitForChild("Beast", 10))
local DAMAGE, STRIKE = 15, 30 -- таран (растёт со скоростью до 60) и удар лапой

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local old = remotes:FindFirstChild("Beast")
if old then
	old:Destroy()
end
local remote = Instance.new("RemoteEvent")
remote.Name = "Beast"
api.add(remote, remotes)

-- Тело. Role говорит src/client/Beast, за чем деталь двигается; At - место в покое (у лап - вдоль своей кости)
local shape = Instance.new("Model")
shape.Name = "Hound"
do
	local V, C, rod = Vector3.new, CFrame.new, Beast.rod
	local SKIN, DARK, BONE, RED = Color3.fromRGB(38, 35, 38), Color3.fromRGB(22, 20, 23), Color3.fromRGB(196, 186, 164), Color3.fromRGB(255, 34, 20)
	local function add(form, role, size, at, color, values)
		local part = Instance.new("Part")
		part.Name, part.Size, part.Color = role, size, color
		part.Material = if color == RED then Enum.Material.Neon else Enum.Material.Slate
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
		local mesh = Instance.new("SpecialMesh")
		if form == "cone" then -- ось Y, остриё вверх
			mesh.MeshType, mesh.MeshId, mesh.Scale = Enum.MeshType.FileMesh, "rbxassetid://1033714", V(size.X, size.Y / 0.75, size.Z)
			part.Material = Enum.Material.SmoothPlastic
		else
			mesh.MeshType = Enum.MeshType.Sphere
		end
		mesh.Parent = part
		part:SetAttribute("At", at)
		part:SetAttribute("Role", role)
		for name, value in values or {} do
			part:SetAttribute(name, value)
		end
		part.Parent = shape
		return part
	end
	-- Грудь, горб, живот, таз
	add("ball", "Front", V(3, 3.5, 4.6), C(0, 0.1, -1.9), SKIN)
	add("ball", "Front", V(2.3, 1.9, 3.2), C(0, 1.25, -2.2) * CFrame.Angles(0.15, 0, 0), DARK)
	add("ball", "Middle", V(2.1, 2.2, 4.4), C(0, 0.15, 0.9), DARK)
	add("ball", "Back", V(2.3, 2.5, 3.2), C(0, 0.2, 2.9), SKIN)
	for side = -1, 1, 2 do
		add("ball", "Front", V(1.3, 2.4, 1.9), C(side * 1.1, 0, -2.6), SKIN)
		add("ball", "Back", V(1.1, 2.2, 2), C(side * 0.9, 0, 2.9), SKIN)
		for rib = 1, 4 do
			add("ball", "Front", V(0.16, 2.3 - rib * 0.15, 0.24), C(side * (1.48 - rib * 0.06), -0.05, -1.9 + rib * 0.55) * CFrame.Angles(0.25, 0, side * 0.12), BONE)
		end
	end
	-- Шипы вдоль хребта
	for index = 1, 9 do
		local z = -3.3 + index * 0.72
		local tall = 1.5 - math.abs(index - 3.5) * 0.14
		local role = if index <= 4 then "Front" elseif index <= 6 then "Middle" else "Back"
		local base = V(0, ({ 1.95, 1.95, 1.8, 1.4, 1.15, 1.1, 1.2, 1.35, 1.3 })[index], z)
		add("cone", role, V(0.42, tall, 0.42), rod(base, base + V(0, tall, tall * 0.55)), BONE)
	end
	-- Шея и череп
	add("ball", "Head", V(1.7, 1.9, 2.4), C(0, 0.75, -3.9) * CFrame.Angles(-0.2, 0, 0), SKIN)
	add("ball", "Head", V(1.65, 1.5, 2.1), C(0, 1.15, -5.3), DARK)
	add("ball", "Head", V(1.05, 0.85, 2.4), C(0, 0.95, -6.5), BONE)
	add("ball", "Jaw", V(0.95, 0.42, 2.6), C(0, 0.35, -6.2), BONE)
	add("ball", "Jaw", V(0.5, 0.2, 1.8), C(0, 0.56, -6.3), Color3.fromRGB(120, 24, 24))
	for side = -1, 1, 2 do
		add("ball", "Head", V(0.34, 0.26, 0.42), C(side * 0.55, 1.45, -6.05), RED)
		local horn = V(side * 0.55, 1.65, -5)
		add("cone", "Head", V(0.4, 2, 0.4), rod(horn, horn + V(side * 0.6, 0.9, 1.7)), BONE)
		for index = 0, 4 do -- зубы
			local z = -7.5 + index * 0.42
			local wide = 0.25 + index * 0.05
			add("cone", "Head", V(0.15, 0.62 - index * 0.06, 0.15), rod(V(side * wide, 0.72, z), V(side * wide, 0.1 + index * 0.06, z)), BONE)
			add("cone", "Jaw", V(0.13, 0.5 - index * 0.05, 0.13), rod(V(side * (wide - 0.04), 0.42, z + 0.2), V(side * (wide - 0.04), 0.9 - index * 0.05, z + 0.2)), BONE)
		end
	end
	-- Хвост
	for index = 1, 8 do
		local wide = 0.95 - index * 0.09
		add("ball", "Tail", V(wide, wide, 1.3), C(0, 0.35, 4.25 + (index - 1) * 0.85), if index % 2 == 0 then DARK else SKIN, { Order = index })
	end
	add("cone", "Tail", V(0.4, 1.7, 0.4), rod(V(0, 0.35, 10.5), V(0, 0.55, 12.2)), BONE, { Order = 8 })
	-- Лапы: деталь лежит вдоль кости (ось Y), колено в своей точке
	for leg = 1, 4 do
		local hind, set = leg > 2, { Leg = leg }
		add("ball", "Thigh", V(if hind then 1.15 else 0.95, Beast.THIGH + 0.7, if hind then 1.5 else 1.15), CFrame.identity, SKIN, set)
		add("ball", "Shin", V(0.62, Beast.SHIN + 0.35, 0.7), CFrame.identity, DARK, set)
		add("ball", "Knee", V(0.75, 0.75, 0.75), CFrame.identity, BONE, set)
		local long = Beast.LEGS[leg].ankle.Magnitude
		add("ball", "Foot", V(0.5, long + 0.35, 0.55), CFrame.identity, DARK, set)
		-- Ступня: ось Y идёт от пятки к пальцам; когти вперёд считаем от обратного поворота кости
		local flat = rod(Beast.LEGS[leg].ankle, V(0, 0, 0))
		local toe = flat:Inverse()
		add("ball", "Foot", V(0.95, 0.5, 1.25), toe * C(0, 0.2, -0.3), SKIN, set)
		for claw = -1, 1 do
			local from = V(claw * 0.3, 0.22, -0.75)
			add("cone", "Foot", V(0.2, 0.85, 0.2), toe * rod(from, from + V(claw * 0.08, -0.22, -0.8)), BONE, set)
		end
	end
end

local now -- { player, character, model, extras, gui, struck }
local speed = 30 -- ползунок
local function fx()
	return shared.MonsterFx
end
local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function tune()
	workspace:SetAttribute("BeastSpeed", speed)
	if now then
		now.extras[2]:SetAttribute("Speed", Beast.speed(speed))
	end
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
	local root = session.character:FindFirstChild("HumanoidRootPart")
	if root then
		root.AssemblyLinearVelocity = Vector3.zero -- человеком на такой скорости не летит
	end
	local humanoid = session.character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end
local function panel(player)
	local gui = make("ScreenGui", nil, { Name = "BeastPanel", ResetOnSpawn = false })
	local button = make("TextButton", gui, {
		Name = "BeastStrike", Text = "УДАР", Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Color3.fromHex("#F0F1F4"),
		BackgroundColor3 = Color3.fromHex("#6B6E75"), BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -110, 1, -36), Size = UDim2.fromOffset(76, 76),
	})
	button:SetAttribute("Live", true)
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
	local grip = make("Attachment", root, { Name = "BeastGrip" })
	local extras = {
		grip,
		make("LinearVelocity", root, { Name = "BeastRun", Attachment0 = grip, MaxForce = math.huge, VectorVelocity = Vector3.zero, RelativeTo = Enum.ActuatorRelativeTo.World }),
		make("AlignOrientation", root, { Name = "BeastTurn", Attachment0 = grip, Mode = Enum.OrientationAlignmentMode.OneAttachment, MaxTorque = math.huge, Responsiveness = 60, CFrame = root.CFrame.Rotation }),
	}
	local model = shape:Clone()
	model:SetAttribute("MonsterPart", true) -- monster.luau уберёт вместе с превращением
	for _, part in model:GetChildren() do
		part.CFrame = root.CFrame
		make("Motor6D", part, { Name = "Hold", Part0 = root, Part1 = part, C0 = part:GetAttribute("At") })
	end
	model.Parent = character
	now = { player = player, character = character, model = model, extras = extras, gui = panel(player), struck = 0 }
	tune()
	local session = now
	task.spawn(function() -- снято превращение или вышел из игры
		while now == session and model:IsDescendantOf(workspace) do
			task.wait(0.4)
		end
		if now == session then
			finish()
		end
	end)
end

-- Сбить: чем быстрее, тем дальше улетает
local function throw(model, way, pace, amount)
	local humanoid, root = model:FindFirstChildOfClass("Humanoid"), model:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or root.AssemblyRootPart ~= root or model:FindFirstChildOfClass("ForceField") or model:GetAttribute("Pinned") then
		return false
	end
	local force = math.clamp(pace * 0.9, 80, 340)
	fx().sound(root, "rbxassetid://365001429", 1)
	fx().knock(model, humanoid, root, way, amount, force)
	local victim = Players:GetPlayerFromCharacter(model)
	if victim then
		api.camera(victim, { Shake = 2 })
	end
	api.camera(now.player, { Shake = 0.9 })
	return true
end
api.connect(remote.OnServerEvent, function(player, what, model, pace, way)
	local session = now
	local mine = session and session.character:FindFirstChild("HumanoidRootPart")
	if not session or player ~= session.player or not mine then
		return
	elseif what == "jump" then
		session.model:SetAttribute("Flying", true)
		fx().sound(mine, fx().roar(), 1.2)
		return
	elseif what == "land" then
		session.model:SetAttribute("Flying", nil)
		fx().dust(mine)
		fx().sound(mine, "rbxassetid://365001429", 1.3)
		api.camera(player, { Shake = 1.5 })
		return
	end
	if typeof(model) ~= "Instance" or not model:IsA("Model") or type(pace) ~= "number" or pace ~= pace then
		return
	end
	pace = math.clamp(pace, 0, Beast.TOP * 1.5)
	if (model:GetPivot().Position - mine.Position).Magnitude > 60 + pace * 1.5 then
		return
	elseif what == "break" and shared.Barriers then
		local run = mine.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		if shared.Barriers.smash(model, if run.Magnitude > 1 then run.Unit else mine.CFrame.LookVector, pace) then
			api.camera(player, { Shake = 1 })
		end
	elseif what == "ram" and model ~= session.character and typeof(way) == "Vector3" and way.Magnitude > 0.5 and way.Magnitude < 2 then
		throw(model, way.Unit, pace, math.clamp(DAMAGE + pace / 20, DAMAGE, 60))
	end
end)
-- Удар лапой: всех перед мордой, стоя на месте тоже
local function strike(player)
	local session = now
	local root = session and session.player == player and session.character:FindFirstChild("HumanoidRootPart")
	if not root or os.clock() - session.struck < 0.7 then
		return
	end
	session.struck = os.clock()
	session.model:SetAttribute("Bite", workspace:GetServerTimeNow())
	fx().sound(root, fx().roar(), 1)
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = { session.character }
	local seen = {}
	local look = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	for _, part in workspace:GetPartBoundsInBox(CFrame.lookAlong(root.Position + look * 9, look), Vector3.new(11, 13, 13), params) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and not seen[model] and model:FindFirstChildOfClass("Humanoid") then
			seen[model] = true
			throw(model, look, 110, STRIKE)
		end
	end
end
api.onInput(function(player, kind, value)
	if kind == "button" and value == "BeastStrike" then
		strike(player)
	end
end)

-- Ползунок скорости: помнится между серверами
local store = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local touched, unsaved = false, false
api.onInput(function(player, kind, value)
	local amount = player.UserId == game.CreatorId and kind == "button" and tonumber(value:match("^BeastSpeed=(%d+)$"))
	if amount then
		speed, touched, unsaved = math.clamp(amount, 0, 100), true, true
		tune()
	end
end)
tune()
api.spawn(function()
	local ok, last = pcall(store.GetAsync, store, "beastSpeed")
	if ok and type(last) == "number" and not touched then
		speed = math.clamp(last, 0, 100)
		tune()
	end
	while true do
		task.wait(7)
		if unsaved then
			unsaved = not pcall(store.SetAsync, store, "beastSpeed", speed)
		end
	end
end)

api.eachPlayer(function(player)
	local function check()
		if player:GetAttribute("MonsterKind") == "beast" then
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
return "Гончая готова"
