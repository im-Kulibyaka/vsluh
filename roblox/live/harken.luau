-- Монстр «Harken»: высокий, вместо головы кирка, и рукой до земли (модель assets/harken). Превращает monster.luau (вид "harken"), ходит как обычный
-- персонаж; кости двигает src/client/Harken. Здесь тело, кнопки, размер и урон. Вместо рыка щелчки, их и шаги играет устройство. Атаки, позы и эффект
-- убийства - от Organator (shared.MonsterFx.poses, shared.KillFx). Свои: захват длинной рукой (бросить, сжать), топот, взрыв и
-- дальняя - иглы с неба по видео владельца (счёт в src/shared/Lance, движение в src/client/Lance).
local api = ...
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService, Debris = game:GetService("HttpService"), game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Lance = require(ReplicatedStorage:WaitForChild("Lance", 10))
local Harken = require(ReplicatedStorage:WaitForChild("Harken", 10))
local scale = 1 -- ползунок размера: во сколько раз крупнее обычного (Harken.SIZE)
local WALK, RUN = 22, 50
local DAMAGE = 100 -- удар и удар о землю, как у Organator: человека насмерть, монстра на треть
local REST = { HarkenDash = 2.5, HarkenAlert = 4, HarkenGrab = 1, HarkenStomp = 1, HarkenBlast = 7, HarkenFar = 6 } -- сколько секунд до следующего раза
-- Звуки Organator: номер, громкость, скорость
local SOUNDS = { dash = { 91804726042928, 3, 0.6 }, thump = { 365001429, 3, 0.8 } }

local SKINS = { Skin = 72213047861815, Horn = 104599818675822 } -- кожа; кирка, шипы и когти
local meshes = {}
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
	local mesh = ok and pack:FindFirstChildWhichIsA("MeshPart", true)
	if mesh then
		local whole = Instance.new("Model")
		mesh.Parent = whole
		whole:ScaleTo(Harken.SIZE) -- вместе с костями
		local _, _, count = Harken.skin(mesh)
		if count > 0 then
			mesh:SetAttribute("Bones", count)
			mesh.Name, mesh.Anchored, mesh.CanCollide, mesh.CanTouch, mesh.CanQuery, mesh.Massless = title, false, false, false, false, true
			mesh.Parent = nil
			meshes[title] = mesh
		end
	end
	if not meshes[title] then
		warn("Сетка Harken не загрузилась: " .. title .. " " .. tostring(pack))
	end
end

-- Игла дальней атаки: остриё сетки внизу, её середина на половине длины
local spear
do
	local ok, pack = pcall(function()
		return game:GetService("InsertService"):LoadAsset(75687306756004)
	end)
	spear = ok and pack:FindFirstChildWhichIsA("MeshPart", true)
	if spear then
		spear.Size *= Lance.LENGTH / spear.Size.Y
		spear:SetAttribute("Seat", CFrame.new(0, Lance.LENGTH / 2, 0))
		spear.Color, spear.Material, spear.TextureID = Color3.fromRGB(38, 34, 40), Enum.Material.Metal, ""
		spear.Anchored, spear.CanCollide, spear.CanQuery, spear.CanTouch = true, false, false, false
		spear.Parent = nil
	else
		warn("Игла Harken не загрузилась: " .. tostring(pack))
	end
end

local now -- { player, character, model, extras, gui, running, till, combo, last, rest }
local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function gore()
	return shared.Gore
end
local function pace(session)
	local humanoid = session.character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = (if session.running then RUN else WALK) * math.sqrt(scale)
	end
end
-- Щелчки: сколько подряд и какой высоты. Играет src/client/Harken
local function click(session, count, pitch)
	session.clicks = (session.clicks or 0) + 1
	session.model:SetAttribute("Click", `{count} {math.round((pitch or 1) * 100) / 100} {session.clicks}`)
end
-- Тело нужного размера: сетки, невидимая мишень, камера, скорость и прыжок
local function dress(session)
	local character, model = session.character, session.model
	local root, humanoid = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	local size, fresh = Harken.SIZE * scale, {}
	for title, mesh in meshes do
		local whole, skin = Instance.new("Model"), mesh:Clone()
		skin.Parent = whole
		whole:ScaleTo(scale) -- вместе с костями
		local place = CFrame.new(0, -Harken.STAND, 0) * Harken.skin(skin, size)
		skin:SetAttribute("Size", size)
		skin.CFrame = root.CFrame * place
		make("Weld", skin, { Name = "Fit", Part0 = root, Part1 = skin, C0 = place })
		fresh[title] = skin
	end
	for title, skin in fresh do
		local old = model:FindFirstChild(title)
		if old then
			old:Destroy()
		end
		skin.Parent = model
	end
	session.hull.Size = Vector3.new(7, 28, 7) * scale
	session.hull.Seat.C0 = CFrame.new(0, 14 * scale, 0)
	humanoid.CameraOffset = Vector3.new(0, 22 * scale, 0)
	humanoid.JumpPower = session.jump * math.max(math.sqrt(scale), 0.8)
	local most = game:GetService("StarterPlayer").CameraMaxZoomDistance * math.max(scale, 1) -- великана видно целиком
	session.player.CameraMaxZoomDistance = most
	api.camera(session.player, { MaxZoom = most })
	pace(session)
end
local function sound(root, name)
	local info = SOUNDS[name]
	local item = make("Sound", root, { SoundId = "rbxassetid://" .. info[1], Volume = info[2], PlaybackSpeed = info[3] * (0.9 + math.random() * 0.15), RollOffMaxDistance = 260 })
	item:Play()
	Debris:AddItem(item, 8)
end
-- Поза поверх хода: extra - пасть (градусы) и когти { сжаты, растопырены }
local function pose(session, angles, seconds, style, extra)
	local all = table.clone(angles)
	for role, value in extra or {} do
		all[role] = value
	end
	session.model:SetAttribute("Pose", HttpService:JSONEncode({ angles = all, seconds = seconds, style = style }))
end
local BACK, HIT, AFTER = { Mouth = { 20, 0, 0 }, Claw = { 0.2, 0.3, 0 } }, { Mouth = { 44, 0, 0 }, Claw = { 0, 1, 0 } }, { Mouth = { 30, 0, 0 }, Claw = { 0, 0.5, 0 } }
-- Второй взмах у Organator левой лапой; здесь тот же разворот тела, а бьёт правая, обратным ходом
local ARM = {
	back = { RightShoulder = { 58, 0, -58 }, RightElbow = { 46, 0, 0 }, RightWrist = { 24, 0, 0 } },
	hit = { RightShoulder = { 82, 0, 24 }, RightElbow = { 8, 0, 0 }, RightWrist = { -18, 0, 0 } },
	after = { RightShoulder = { 62, 0, 82 }, RightElbow = { 22, 0, 0 }, RightWrist = { -26, 0, 0 } },
}
local function roar(session)
	local root = session.character:FindFirstChild("HumanoidRootPart")
	local poses = shared.MonsterFx and shared.MonsterFx.poses
	if not root or not poses then
		return
	end
	session.till = os.clock() + 2.1
	pose(session, poses.gather, 0.35, "Quad", BACK)
	task.wait(0.35)
	if now ~= session then
		return
	end
	pose(session, poses.roar, 0.25, "Quad", { Mouth = { 62, 0, 0 }, Claw = { 0, 1, 0 } })
	click(session, 22, 0.8)
	for _, other in Players:GetPlayers() do -- дрожит у всех, кто рядом
		local near = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if near and (near.Position - root.Position).Magnitude < 140 * scale then
			api.camera(other, { Shake = 3 })
		end
	end
	task.wait(1.5)
	if now == session then
		pose(session, {}, 0.4)
	end
end
local letgo
local function finish()
	local session = now
	if session then
		letgo(session)
	end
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
	if humanoid then
		humanoid.CameraOffset = Vector3.zero
	end
	local most = game:GetService("StarterPlayer").CameraMaxZoomDistance
	session.player.CameraMaxZoomDistance = most
	api.camera(session.player, { MaxZoom = most })
end
local function panel(player)
	local gui = make("ScreenGui", nil, { Name = "HarkenPanel", ResetOnSpawn = false })
	for _, info in {
		{ "HarkenSwipe", "УДАР", 110, 36, 76 }, { "HarkenPound", "О ЗЕМЛЮ", 194, 36, 66 }, { "HarkenStomp", "НАСТУПИТЬ", 268, 36, 62 }, { "HarkenBlast", "ВЗРЫВ", 338, 36, 58 },
		{ "HarkenDash", "РЫВОК", 110, 120, 66 }, { "HarkenRun", "БЕГ", 184, 110, 58 }, { "HarkenAlert", "ЩЕЛЧКИ", 250, 110, 58 }, { "HarkenFar", "ДАЛЬНЯЯ", 316, 106, 58 }, { "HarkenGrab", "СХВАТИТЬ", 110, 194, 62 },
		{ "HarkenThrow", "БРОСИТЬ", 110, 36, 76 }, { "HarkenCrush", "СЖАТЬ", 194, 36, 66 },
	} do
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
	gui.HarkenThrow.Visible, gui.HarkenCrush.Visible = false, false
	-- Список для дальней атаки
	local card = make("Frame", gui, {
		Name = "Targets", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -196, 0, 60), Size = UDim2.fromOffset(150, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromHex("#5E6169"), BackgroundTransparency = 0.45, Visible = false,
	})
	make("UICorner", card, { CornerRadius = UDim.new(0, 12) })
	local gap = UDim.new(0, 6)
	make("UIPadding", card, { PaddingLeft = gap, PaddingRight = gap, PaddingTop = gap, PaddingBottom = gap })
	make("UIListLayout", card, { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder })
	local function veil()
		gui.Enabled = player:GetAttribute("MenuOpen") ~= true
	end
	veil()
	local link = player:GetAttributeChangedSignal("MenuOpen"):Connect(veil)
	gui.Destroying:Once(function()
		link:Disconnect()
	end)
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
	local model = Instance.new("Model")
	model.Name = "Harken"
	model:SetAttribute("MonsterPart", true) -- monster.luau уберёт вместе с превращением
	local eye = make("Part", nil, { Name = "Eye", Size = Vector3.one * 0.2, Transparency = 1, Massless = true, CanCollide = false, CanTouch = false, CanQuery = false, CFrame = root.CFrame * CFrame.new(0, 34, -8) })
	make("Motor6D", eye, { Name = "Hold", Part0 = root, Part1 = eye, C0 = CFrame.new(0, 34, -8) })
	eye.Parent = model
	make("ObjectValue", model, { Name = "Prey" })
	model.Parent = character
	-- Невидимое тело: в него попадают мечи и пистолеты
	local hull = make("Part", nil, { Name = "HarkenHull", Size = Vector3.new(7, 28, 7), Transparency = 1, Massless = true, CanCollide = false, CFrame = root.CFrame * CFrame.new(0, 14, 0) })
	hull:SetAttribute("MonsterPart", true)
	make("Weld", hull, { Name = "Seat", Part0 = root, Part1 = hull, C0 = CFrame.new(0, 14, 0) })
	hull.CollisionGroup, hull.Parent = root.CollisionGroup, character
	local session: any = { player = player, character = character, model = model, extras = { hull }, gui = panel(player), running = false, till = 0, combo = 2, last = 0, rest = {}, hull = hull, jump = humanoid.JumpPower }
	now = session
	dress(session)
	task.spawn(roar, session)
	task.spawn(function()
		while now == session and model:IsDescendantOf(workspace) do
			task.wait(0.25)
			if os.clock() > (session.idle or os.clock() + 1) and os.clock() > session.till then -- сам по себе пощёлкивает
				click(session, math.random(2, 7), 0.9 + math.random() * 0.2)
			end
			if os.clock() > (session.idle or 0) then
				session.idle = os.clock() + 4 + math.random() * 5
			end
		end
		if now == session then
			finish()
			task.wait(1.5) -- превратили ещё раз поверх: тело убрано, а вид прежний
			if not now and player.Character == character and character.Parent and humanoid.Health > 0 and player:GetAttribute("MonsterKind") == "harken" then
				start(player)
			end
		end
	end)
end

-- Ударить всех впереди от земли до пояса: far - докуда достаёт, wide - ширина, way - куда отлетают
local function blow(session, root, far, wide, way)
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = { session.character }
	local seen = {}
	for _, part in workspace:GetPartBoundsInBox(root.CFrame * CFrame.new(0, 5 * scale, -far / 2 - 1), Vector3.new(wide, 20 * scale, far + 6), params) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and not seen[model] then
			seen[model] = true
			local humanoid, body = gore().soul(session, model)
			if humanoid then
				gore().wound(humanoid, model, DAMAGE)
				if shared.KillFx then
					shared.KillFx(body, way)
				end
				gore().shake(model, 2.5)
			end
		end
	end
end
-- Замах, удар и проводка с теми же временами, что у Organator
local STANCE = { Root = { 0, 0, 0 }, LeftHip = { 16, 0, 0 }, LeftKnee = { -26, 0, 0 }, RightHip = { 4, 0, 0 }, RightKnee = { -18, 0, 0 }, Waist = { -15, 0, 0 }, Neck = { 12, 0, 0 } }
local function palm(angles) -- где ладонь относительно корня в этой позе
	local all = table.clone(STANCE)
	for role, value in angles do
		all[role] = value
	end
	local size = Harken.SIZE * scale
	return CFrame.new(Harken.palm(Harken.solve(CFrame.new(0, -Harken.STAND, 0), all, { 0, 0, 0 }, 0, size), size)) * CFrame.Angles(0, math.pi, 0)
end
-- Удар о землю, как у Organator: волна, столб ветра и дым там, куда пришёлся удар
local function slam(session, root, spot, size)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances, params.RespectCanCollide = { session.character }, true
	local from = Vector3.new(spot.X, root.Position.Y + 2, spot.Z)
	local hit = workspace:Raycast(from, Vector3.new(0, -50, 0), params)
	local point = if hit then hit.Position else from - Vector3.new(0, root.Size.Y / 2 + 2, 0)
	shared.SlamFx(point, size * scale)
	sound(root, "thump")
	return point
end
local function strike(session, heavy)
	local root = session.character:FindFirstChild("HumanoidRootPart")
	local poses = shared.MonsterFx and shared.MonsterFx.poses
	if not root or not poses then
		return
	end
	local wait = if heavy then 0.75 else 0.38
	session.till = os.clock() + wait + 0.17 + (if heavy then 0 else 0.4)
	session.combo = if os.clock() - session.last > 3 then 1 else session.combo % 2 + 1
	local move, arm = poses.strikes[if heavy then 3 else session.combo], if not heavy and session.combo == 2 then ARM else nil
	local function show(name, seconds, style, extra)
		local angles = table.clone(move[name])
		for role, value in if arm then arm[name] else {} do
			angles[role] = value
		end
		pose(session, angles, seconds, style, extra)
	end
	click(session, if heavy then 9 else 4, if heavy then 0.8 else 1.1)
	show("back", wait - 0.04, "Quad", BACK)
	task.wait(wait)
	if now ~= session then
		return
	end
	show("hit", 0.16, "Quad", HIT)
	task.wait(0.17)
	if now ~= session or not root.Parent then
		return
	end
	session.last = os.clock()
	local mark = session.last
	show("after", 0.18, nil, AFTER)
	api.camera(session.player, { Shake = if heavy then 3 else 0.8 })
	if heavy then
		slam(session, root, root.CFrame * palm(move.hit).Position, 1.2)
	end
	local look = root.CFrame.LookVector
	blow(session, root, (if heavy then 36 else 30) * scale, (if heavy then 38 else 28) * scale, look)
	task.wait(if heavy then 0.15 else 0.2)
	if now == session and session.last == mark and os.clock() > session.till - 0.3 then
		pose(session, {}, if heavy then 0.3 else 0.4)
	end
end
-- Захват. Рука тянется к добыче и держит её в ладони на каждом устройстве (src/client/Harken), у сервера - место из той же позы
local REACH_SPEED, HOLD_TIME = 0.34, 15
local GRIP, CRUSH, OPEN = { Claw = { 0.5, 0, 0 } }, { Claw = { 1, 0, 0 } }, { Claw = { 0, 1, 0 } }
local HOLD = { Waist = { -12, 6, 0 }, Neck = { -6, -6, 0 }, RightShoulder = { 34, 0, 4 }, RightElbow = { 78, 0, 0 }, RightWrist = { -6, 0, 0 } }
local SHOW = { Waist = { -4, 10, 0 }, Neck = { -14, -4, 0 }, RightShoulder = { 46, 0, -10 }, RightElbow = { 92, 0, 0 }, RightWrist = { -4, 0, 0 } }
local SWING = { Root = { 6, -16, 0 }, Waist = { 22, -34, 0 }, Neck = { 4, 34, 0 }, RightShoulder = { 150, 0, 26 }, RightElbow = { 70, 0, 0 }, RightWrist = { 20, 0, 0 } }
local TOSS = { Root = { -14, 12, 0 }, Waist = { -38, 24, 0 }, Neck = { 30, -24, 0 }, RightShoulder = { 96, 0, -6 }, RightElbow = { 4, 0, 0 }, RightWrist = { -14, 0, 0 } }
local function buttons(session)
	local held = session.held ~= nil
	for name, free in { HarkenSwipe = true, HarkenPound = true, HarkenFar = true, HarkenThrow = false, HarkenCrush = false } do
		session.gui[name].Visible = free ~= held
	end
	session.gui.HarkenGrab.Text = if held then "ОТПУСТИТЬ" else "СХВАТИТЬ"
end
function letgo(session, push)
	local held = session.held
	session.held = nil
	local prey = session.model:FindFirstChild("Prey")
	if prey then
		prey.Value = nil
	end
	if not held then
		return nil
	end
	buttons(session)
	local root, humanoid, body = session.character:FindFirstChild("HumanoidRootPart"), held.humanoid, held.body
	local place = root and root.CFrame * held.grip.C0
	held.grip:Destroy()
	for part in held.light do
		part.Massless = false
	end
	if not body.Parent or not humanoid.Parent then
		return nil
	end
	local owner = Players:GetPlayerFromCharacter(held.model)
	if not body.Anchored then
		body:SetNetworkOwner(nil) -- пока летит, движение считает сервер
	end
	body.CFrame = if place then CFrame.new(place.Position) * root.CFrame.Rotation * CFrame.Angles(0, math.pi, 0) else body.CFrame
	body.AssemblyLinearVelocity, body.AssemblyAngularVelocity = push or Vector3.zero, if push then push:Cross(Vector3.yAxis).Unit * -7 else Vector3.zero
	if humanoid.Health > 0 then
		task.spawn(function()
			local began = os.clock()
			local params = RaycastParams.new()
			params.FilterDescendantsInstances, params.RespectCanCollide = { held.model, session.character }, true
			repeat -- летит до земли
				task.wait(0.05)
			until not body.Parent or os.clock() - began > 7 or os.clock() - began > 0.35 and body.AssemblyLinearVelocity.Y < 25 and workspace:Raycast(body.Position, Vector3.new(0, -4.5, 0), params)
			if not body.Parent or humanoid.Health <= 0 then
				return
			end
			if push then
				shared.MonsterFx.dust(body)
				sound(body, "thump")
				gore().shake(held.model, 3)
				gore().wound(humanoid, held.model, 70)
				task.wait(1)
			end
			if humanoid.Parent and body.Parent and humanoid.Health > 0 then
				local _, yaw = body.CFrame:ToOrientation()
				body.CFrame = CFrame.new(body.Position + Vector3.yAxis) * CFrame.Angles(0, yaw, 0)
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
	return held
end
-- Ближайший перед монстром, кого не закрывает стена
local function prey(session, root, far)
	local best, near = nil, far
	local params = RaycastParams.new()
	local high = Vector3.new(0, 3 + 20 * math.max(scale - 1, 0), 0) -- великан смотрит поверх холмов
	for _, model in workspace:GetChildren() do
		local humanoid, body = nil, nil
		if model:IsA("Model") then
			humanoid, body = gore().soul(session, model)
		end
		local way = body and (body.Position - root.Position)
		local flat = way and way * Vector3.new(1, 0, 1)
		if flat and math.abs(way.Y) < 30 * math.max(scale, 1) and flat.Magnitude < near and (flat.Magnitude < 9 * scale or flat.Unit:Dot(root.CFrame.LookVector) > 0.35) then
			params.FilterDescendantsInstances, params.RespectCanCollide = { session.character, model }, true
			if not workspace:Raycast(root.Position + high, way - high, params) then
				best, near = { model = model, humanoid = humanoid, body = body }, flat.Magnitude
			end
		end
	end
	return best, near
end
-- Повернуться к цели и подступить, чтобы до неё осталось stop
local function approach(session, root, target, gap, stop, seconds)
	local flat = (target.body.Position - root.Position) * Vector3.new(1, 0, 1)
	if flat.Magnitude > 1 then
		session.character:PivotTo(CFrame.lookAlong(root.Position, flat.Unit) * root.CFrame:ToObjectSpace(session.character:GetPivot()))
	end
	if gap > stop + 2 then
		shared.MonsterFx.lunge(root, math.min((gap - stop) / seconds, 110 * math.max(scale, 1)), seconds)
	end
end
local function grab(session, root)
	local poses = shared.MonsterFx.poses
	local target, gap = prey(session, root, 48 * scale)
	session.till = os.clock() + 0.9
	click(session, 5, 1.1)
	pose(session, poses.strikes[3].hit, REACH_SPEED, "Quad", OPEN)
	if target then
		approach(session, root, target, gap, 20 * scale, 0.25)
		session.model.Prey.Value = target.body
	end
	task.wait(REACH_SPEED)
	if now ~= session then
		return
	end
	local humanoid, body = nil, nil
	if target and target.body.Parent then
		humanoid, body = gore().soul(session, target.model)
	end
	if not humanoid or ((body.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude > 36 * scale then
		session.model.Prey.Value = nil
		pose(session, {}, 0.4)
		return
	end
	local light = {}
	for _, part in target.model:GetDescendants() do
		if part:IsA("BasePart") and not part.Massless then
			part.Massless, light[part] = true, true
		end
	end
	humanoid.Sit, humanoid.PlatformStand = false, true
	root.RootPriority = 100
	local grip = make("Motor6D", nil, { Name = "HarkenGrip", Part0 = root, Part1 = body, C0 = root.CFrame:ToObjectSpace(body.CFrame) })
	grip.Parent = root
	if not root.Anchored then
		root:SetNetworkOwner(session.player)
	end
	local held: any = { model = target.model, humanoid = humanoid, body = body, grip = grip, light = light }
	session.held = held
	buttons(session)
	shared.MonsterFx.sound(body, shared.MonsterFx.splat(), 1.2)
	gore().shake(held.model, 2)
	pose(session, poses.strikes[3].hit, 0.12, "Quad", GRIP)
	task.wait(0.22)
	if now == session and session.held == held then
		pose(session, HOLD, 0.45, "Quad", GRIP)
		task.wait(0.4)
		if grip.Parent then
			grip.C0 = palm(HOLD)
		end
	end
	while now == session and session.held == held do -- погиб, вышел или висит слишком долго
		task.wait(0.2)
		if session.held == held and not held.busy and (not body:IsDescendantOf(workspace) or humanoid.Health <= 0 or os.clock() - session.till > HOLD_TIME) then
			letgo(session)
			pose(session, {}, 0.4)
		end
	end
end
-- БРОСИТЬ: замах из-за спины и далеко вперёд
local function throw(session, root)
	local held = session.held
	held.busy, session.till = true, os.clock() + 1
	click(session, 5, 0.9)
	pose(session, SWING, 0.36, "Quad", GRIP)
	task.wait(0.4)
	if now ~= session or session.held ~= held then
		return
	end
	pose(session, TOSS, 0.15, "Quad", GRIP)
	sound(root, "dash")
	task.wait(0.11)
	if now == session and session.held == held then
		held.grip.C0 = palm(TOSS)
		letgo(session, root.CFrame.LookVector * 250 * math.clamp(math.sqrt(scale), 0.8, 1.5) + Vector3.new(0, 95, 0))
		api.camera(session.player, { Shake = 1.5 })
		pose(session, TOSS, 0.1, nil, OPEN)
		task.wait(0.35)
	end
	if now == session then
		pose(session, {}, 0.45)
	end
end
-- СЖАТЬ: подносит к себе, стискивает кулак - и тело разрывает
local function crush(session, root)
	local held = session.held
	held.busy, session.till = true, os.clock() + 2.2
	pose(session, SHOW, 0.4, "Quad", GRIP)
	click(session, 12, 0.9)
	task.wait(0.45)
	if now ~= session or session.held ~= held then
		return
	end
	held.grip.C0 = palm(SHOW)
	held.grip:SetAttribute("Squeeze", true)
	pose(session, SHOW, 0.95, "Quad", CRUSH)
	for step = 1, 4 do
		shared.MonsterFx.sound(held.body, shared.MonsterFx.splat(), 0.8 + step * 0.4)
		shared.MonsterFx.bleed(held.body, 12 * step)
		gore().shake(held.model, step * 0.7)
		task.wait(0.24)
		if now ~= session or session.held ~= held then
			return
		end
	end
	local body, model, humanoid = held.body, held.model, held.humanoid
	if body.Parent and humanoid.Health > 0 then
		shared.KillFx(body, Vector3.yAxis, true)
		shared.KillRings(body.CFrame, 2)
		shared.MonsterFx.bleed(body, 180)
		gore().splash(body.Position, 26, 45)
		model:SetAttribute("Left", true) -- тела не остаётся: live/bodies.luau
		humanoid.BreakJointsOnDeath = false
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") or item:IsA("Decal") then
				item.Transparency = 1
			end
		end
		humanoid.Health = 0
		gore().shake(model, 4)
		api.camera(session.player, { Shake = 2.5 })
	end
	letgo(session)
	pose(session, SHOW, 0.1, nil, OPEN)
	task.wait(0.5)
	if now == session then
		pose(session, {}, 0.45)
	end
end
-- НАСТУПИТЬ: правая нога высоко вверх и на ближайшего
local LIFT = { Root = { 6, 8, 0 }, LeftHip = { 2, 0, -4 }, LeftKnee = { -14, 0, 0 }, RightHip = { 98, 0, 0 }, RightKnee = { -104, 0, 0 }, Waist = { -6, -8, 0 }, Neck = { -24, 0, 0 } }
local STAMP = { Root = { -10, -6, 0 }, LeftHip = { -12, 0, -4 }, LeftKnee = { -34, 0, 0 }, RightHip = { 46, 0, 0 }, RightKnee = { -38, 0, 0 }, Waist = { -26, 6, 0 }, Neck = { -4, 0, 0 } }
local function stomp(session, root)
	session.till = os.clock() + 1
	local held = session.held
	local function step(angles, seconds)
		local all = table.clone(angles)
		if held and session.held == held then -- добыча остаётся в руке
			for role, value in HOLD do
				all[role] = all[role] or value
			end
		end
		pose(session, all, seconds, "Quad", if session.held then GRIP else BACK)
	end
	step(LIFT, 0.36)
	local target, gap = prey(session, root, 42 * scale)
	if target then
		approach(session, root, target, gap, 7 * scale, 0.3)
	end
	task.wait(0.45)
	if now ~= session then
		return
	end
	step(STAMP, 0.11)
	task.wait(0.12)
	if now ~= session or not root.Parent then
		return
	end
	local foot = slam(session, root, root.CFrame * (Vector3.new(1.4, 0, -7) * scale), 1.1)
	api.camera(session.player, { Shake = 2.5 })
	for _, model in workspace:GetChildren() do
		if model:IsA("Model") and not (held and held.model == model) then
			local humanoid, body = gore().soul(session, model)
			local gap = body and body.Position - foot
			if gap and math.abs(gap.Y) < 12 * math.max(scale, 1) and (gap * Vector3.new(1, 0, 1)).Magnitude < math.max(11 * scale, 7) then
				shared.KillFx(body, -Vector3.yAxis, true)
				gore().splash(body.Position, 16, 22)
				gore().wound(humanoid, model, DAMAGE)
				gore().shake(model, 3)
				body.AssemblyLinearVelocity = Vector3.new(0, -60, 0)
			end
		end
	end
	task.wait(0.35)
	if now == session then
		pose(session, if session.held then HOLD else {}, 0.35, "Quad", if session.held then GRIP else nil)
	end
end
-- ВЗРЫВ: сжимается, копит силу и выпускает волну вокруг себя
local NEAR, WIDE = 48, 85 -- внутри первого - насмерть, до второго - ранит и отбрасывает
local function blast(session, root)
	local poses = shared.MonsterFx.poses
	session.till = os.clock() + 2.4
	local near, wide = NEAR * scale, WIDE * scale
	local heart = CFrame.new(0, 22 * scale, -5 * scale)
	if session.held then
		letgo(session)
	end
	pose(session, poses.gather, 0.5, "Quad", CRUSH)
	click(session, 16, 1)
	local core = make("Part", nil, { Name = "HarkenCore", Shape = Enum.PartType.Ball, Size = Vector3.one, Color = Color3.fromRGB(190, 26, 20), Material = Enum.Material.Neon, Transparency = 0.35, Massless = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, CFrame = root.CFrame * heart })
	make("Weld", core, { Part0 = root, Part1 = core, C0 = heart })
	local light = make("PointLight", core, { Color = Color3.fromRGB(255, 70, 40), Range = 60, Brightness = 0 })
	core.Parent = session.model
	TweenService:Create(core, TweenInfo.new(1.05, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.one * 10 * scale }):Play()
	TweenService:Create(light, TweenInfo.new(1.05), { Brightness = 6 }):Play()
	Debris:AddItem(core, 3)
	task.wait(1.1)
	core:Destroy()
	if now ~= session or not root.Parent then
		return
	end
	pose(session, poses.roar, 0.14, "Quad", OPEN)
	local center = root.Position + Vector3.new(0, 3, 0)
	click(session, 10, 0.7)
	sound(root, "thump")
	shared.MonsterFx.dust(root)
	shared.KillRings(CFrame.new(center) * CFrame.Angles(math.pi / 2, 0, 0), 5 * scale)
	for _, info in { { wide * 2, 0.55, 0.45 }, { near * 2, 0.4, 0.25 } } do -- две волны, вторая плотнее
		local wave = make("Part", workspace, { Name = "HarkenWave", Shape = Enum.PartType.Ball, Size = Vector3.one * 8, Color = Color3.fromRGB(205, 52, 30), Material = Enum.Material.ForceField, Transparency = info[3], Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Position = center })
		TweenService:Create(wave, TweenInfo.new(info[2], Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * info[1], Transparency = 1 }):Play()
		Debris:AddItem(wave, 1)
	end
	for index = 0, 8 do -- готовые взрывы Roblox: один в середине и кольцом, без своего урона
		local turn = index / 8 * math.pi * 2
		task.delay(if index == 0 then 0 else 0.12, function()
			make("Explosion", workspace, { BlastPressure = 0, DestroyJointRadiusPercent = 0, ExplosionType = Enum.ExplosionType.NoCraters, BlastRadius = (if index == 0 then 30 else 18) * scale, Position = center + (if index == 0 then Vector3.zero else Vector3.new(math.cos(turn), 0, math.sin(turn)) * 32 * scale) })
		end)
	end
	for _, other in Players:GetPlayers() do
		local body = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if body and (body.Position - center).Magnitude < 200 * math.max(scale, 1) then
			api.camera(other, { Shake = 4 })
		end
	end
	for _, model in workspace:GetChildren() do
		if model:IsA("Model") then
			local humanoid, body = gore().soul(session, model)
			local gap = body and body.Position - center
			if gap and gap.Magnitude < wide then
				local way = gap * Vector3.new(1, 0, 1)
				way = if way.Magnitude > 0.5 then way.Unit else root.CFrame.LookVector
				if gap.Magnitude < near then
					gore().wound(humanoid, model, DAMAGE)
					shared.KillFx(body, way)
				else
					shared.MonsterFx.knock(model, humanoid, body, way, 45, 110)
				end
			end
		end
	end
	local walls = shared.Barriers
	for _, model in if walls then walls.home:GetChildren() else {} do
		local part = model.PrimaryPart
		if part and (part.Position - center).Magnitude < wide then
			walls.smash(model, (part.Position - center).Unit, 150)
		end
	end
	task.wait(1)
	if now == session then
		pose(session, {}, 0.5)
	end
end
-- ДАЛЬНЯЯ: выбранного на любом расстоянии накалывают иглы с неба
local scenes = {}
local CALL = { Root = { 6, 0, 0 }, Waist = { 14, -8, 0 }, Neck = { 26, 0, 0 }, RightShoulder = { 172, 0, 6 }, RightElbow = { 6, 0, 0 }, RightWrist = { 0, 0, 0 } }
local function list(session, show)
	local card = session.gui.Targets
	for _, item in card:GetChildren() do
		if item:IsA("TextButton") then
			item:Destroy()
		end
	end
	card.Visible = show
	local rows = {}
	for _, other in if show then Players:GetPlayers() else {} do
		if other ~= session.player then
			table.insert(rows, { other.UserId, other.DisplayName })
		end
	end
	if show and workspace:FindFirstChild("Мишень") then
		table.insert(rows, { 0, "Мишень (проба)" })
	end
	for index, info in rows do
		local item = make("TextButton", nil, {
			Name = `HarkenPick_{info[1]}`, Text = info[2], Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromHex("#F0F1F4"), TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = index, Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = Color3.fromHex("#282A2F"), BackgroundTransparency = 0.5,
		})
		item:SetAttribute("Live", true)
		make("UICorner", item, { CornerRadius = UDim.new(0, 8) })
		item.Parent = card
	end
end
local function impale(session, model)
	local humanoid, root = gore().soul(session, model)
	local joints = if humanoid then Lance.joints(model) else {}
	if not humanoid or not joints[1][1] or not spear then
		return false
	end
	local fx, trunk, victim = shared.MonsterFx, joints[1][1], Players:GetPlayerFromCharacter(model)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances, params.RespectCanCollide = { model, session.character }, true
	local hit = workspace:Raycast(trunk.Position, Vector3.new(0, -60, 0), params)
	local floor = if hit then hit.Position else trunk.Position - Vector3.new(0, 2.4, 0)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local base = CFrame.lookAlong(floor, if look.Magnitude > 0.1 then look.Unit else -Vector3.zAxis)
	local tall = math.clamp(trunk.Position.Y - floor.Y, 1.8, 4)
	-- Тело ведёт сцена: суставы отпущены, каждая часть стоит сама
	model:SetAttribute("Pinned", true)
	humanoid.BreakJointsOnDeath, humanoid.RequiresNeck = false, false
	humanoid.PlatformStand, humanoid.AutoRotate = true, false
	humanoid:UnequipTools()
	root.Anchored = true
	for _, item in joints do
		item[1].Anchored, item[1].CanCollide = true, false
	end
	for _, item in model:GetDescendants() do
		if item:IsA("Motor6D") or item:IsA("AnimationConstraint") or item:IsA("BallSocketConstraint") then
			item.Enabled = false
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "HarkenLance"
	folder:SetAttribute("Base", base)
	folder:SetAttribute("Tall", tall)
	folder:SetAttribute("Began", workspace:GetServerTimeNow() + 0.1)
	make("ObjectValue", folder, { Name = "Target", Value = model })
	for index in Lance.SPEARS do
		local item = spear:Clone()
		item.Name = tostring(index)
		item.CFrame = base * Lance.spear(index, 0) * spear:GetAttribute("Seat")
		item.Parent = folder
	end
	api.add(folder, workspace)
	table.insert(scenes, folder)
	if #scenes > 5 then
		table.remove(scenes, 1):Destroy()
	end
	Debris:AddItem(folder, 180) -- столько же лежит тело: live/bodies.luau
	if victim then -- камера жертвы отъезжает вбок, чтобы было видно всю сцену: src/client/Pinned
		local middle = floor + Vector3.new(0, 2, 0)
		local way = base:VectorToWorldSpace(Vector3.new(19, 5, -4))
		local wall = workspace:Raycast(middle, way, params)
		victim:SetAttribute("PinnedFrom", middle + (if wall then way.Unit * math.max(wall.Distance - 1, 2) else way))
		victim:SetAttribute("PinnedAt", middle)
		task.delay(9, function()
			victim:SetAttribute("PinnedFrom", nil)
			victim:SetAttribute("PinnedAt", nil)
		end)
	end
	local spot = make("Part", folder, { Name = "Wound", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one, CFrame = base * CFrame.new(0, 2, 1) })
	for index, info in Lance.SPEARS do
		task.delay(0.1 + info[1], function()
			if spot.Parent then
				spot.CFrame = base * CFrame.new(info[2] + Vector3.new(0, 2, 0))
				fx.sound(spot, fx.splat(), if index <= 2 then 2.5 else 1.3)
				fx.bleed(spot, if index <= 2 then 110 else 45)
				if index <= 4 or index == #Lance.SPEARS then
					sound(spot, "thump")
					gore().splash(spot.Position, 8, 16)
				end
				gore().shake(model, if index <= 2 then 3 else 1.6)
			end
		end)
	end
	task.delay(0.1 + Lance.DEATH, function()
		if humanoid.Parent then
			humanoid.Health = 0
		end
	end)
	task.delay(0.1 + Lance.LONG, function() -- всё застывает так, как доиграли устройства
		for part, place in Lance.body(joints, tall, Lance.LONG) do
			if part.Parent then
				part.CFrame = base * place
			end
		end
		if root.Parent and trunk.Parent then
			root.CFrame = trunk.CFrame
		end
		for index in Lance.SPEARS do
			local item = folder:FindFirstChild(tostring(index))
			if item then
				item.CFrame = base * Lance.spear(index, Lance.LONG) * spear:GetAttribute("Seat")
			end
		end
		folder:SetAttribute("Done", true)
	end)
	return true
end
local function far(session, root, id)
	local target = Players:GetPlayerByUserId(id)
	local model = target and target.Character
	local best = math.huge
	for _, item in if id == 0 then workspace:GetChildren() else {} do
		local body = item.Name == "Мишень" and select(2, gore().soul(session, item))
		if body and (body.Position - root.Position).Magnitude < best then
			model, best = item, (body.Position - root.Position).Magnitude
		end
	end
	if not model or os.clock() < (session.rest.HarkenFar or 0) or os.clock() < session.till or session.held then
		return
	end
	session.rest.HarkenFar, session.till = os.clock() + REST.HarkenFar, os.clock() + 0.9
	pose(session, CALL, 0.4, "Quad", OPEN) -- рука к небу
	click(session, 14, 0.85)
	task.wait(0.45)
	if now ~= session then
		return
	end
	local done = impale(session, model)
	task.wait(if done then Lance.SALVO - 0.25 else 0.2)
	if now == session and os.clock() > session.till then -- на залп рука падает вниз
		session.till = os.clock() + 0.5
		if done then
			pose(session, shared.MonsterFx.poses.strikes[3].hit, 0.2, "Quad", CRUSH)
			task.wait(0.5)
		end
		if now == session then
			pose(session, {}, 0.45)
		end
	end
end
local function act(player, value)
	local session = now
	if not session or session.player ~= player or not gore() then
		return
	elseif value == "HarkenRun" then
		session.running = not session.running
		session.gui.HarkenRun.Text = if session.running then "ШАГ" else "БЕГ"
		pace(session)
		return
	end
	local root = session.character:FindFirstChild("HumanoidRootPart")
	if not root or not shared.MonsterFx or not shared.SlamFx then
		return
	elseif value == "HarkenFar" then
		list(session, not session.gui.Targets.Visible)
		return
	elseif value:find("^HarkenPick_") then
		list(session, false)
		far(session, root, tonumber(value:match("%d+$")))
		return
	elseif os.clock() < session.till or os.clock() < (session.rest[value] or 0) then
		return
	end
	local held = session.held
	if value == "HarkenGrab" or value == "HarkenStomp" or value == "HarkenBlast" then
		session.rest[value] = os.clock() + REST[value]
	end
	if value == "HarkenGrab" then
		if held then
			letgo(session)
			pose(session, {}, 0.4, nil, OPEN)
		else
			grab(session, root)
		end
	elseif value == "HarkenThrow" or value == "HarkenCrush" then
		if held and not held.busy then
			local finisher: any = if value == "HarkenThrow" then throw else crush
			finisher(session, root)
		end
	elseif value == "HarkenStomp" then
		stomp(session, root)
	elseif value == "HarkenBlast" then
		blast(session, root)
	elseif held then
		return -- рука занята
	elseif value == "HarkenSwipe" then
		strike(session, false)
	elseif value == "HarkenPound" then
		strike(session, true)
	elseif value == "HarkenDash" or value == "HarkenAlert" then
		session.rest[value] = os.clock() + REST[value]
		if value == "HarkenAlert" then
			roar(session)
		else
			session.till = os.clock() + 0.7
			pose(session, shared.MonsterFx.poses.dash, 0.15, "Quad", HIT)
			sound(root, "dash")
			shared.MonsterFx.lunge(root, 150 * math.max(math.sqrt(scale), 0.8), 0.4)
			task.wait(0.5)
			if now == session then
				pose(session, {}, 0.4)
			end
		end
	end
end
api.onInput(function(player, kind, value)
	if kind == "button" then
		act(player, value)
	end
end)

api.eachPlayer(function(player)
	api.connect(player:GetAttributeChangedSignal("HarkenNow"), function() -- для проверок: нажать кнопку с сервера
		if player:GetAttribute("HarkenNow") then
			act(player, player:GetAttribute("HarkenNow"))
		end
	end)
	local function check()
		if player:GetAttribute("MonsterKind") == "harken" then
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
api.onStop(function()
	finish()
	shared.HarkenScale = nil
end)

-- Ползунок размера: помнится между серверами
local store = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local value, touched, unsaved, due = Harken.USUAL, false, false, false
local function tune()
	workspace:SetAttribute("HarkenSize", value)
	if due then
		return
	end
	due = true
	task.delay(0.25, function() -- пока палец ведёт, тело меняется не чаще четырёх раз в секунду
		due = false
		scale = Harken.sized(value) / Harken.SIZE
		shared.HarkenScale = scale
		if now and now.character.Parent then
			dress(now)
		end
	end)
end
local function amount(number)
	if number and number == number then
		value, touched, unsaved = math.clamp(number, 0, 100), true, true
		tune()
	end
end
api.onInput(function(player, kind, text)
	if player.UserId == game.CreatorId and kind == "button" then
		amount(tonumber(text:match("^HarkenSize=([%d.]+)$")))
	end
end)
api.connect(workspace:GetAttributeChangedSignal("HarkenSizeNow"), function() -- для проверок
	amount(workspace:GetAttribute("HarkenSizeNow"))
end)
tune()
api.spawn(function()
	local ok, last = pcall(store.GetAsync, store, "harkenSize")
	if ok and type(last) == "number" and not touched then
		value = math.clamp(last, 0, 100)
		tune()
	end
	while true do
		task.wait(6)
		if unsaved then
			unsaved = false
			if not pcall(store.SetAsync, store, "harkenSize", value) then
				unsaved = true
			end
		end
	end
end)
return "Harken готов"
