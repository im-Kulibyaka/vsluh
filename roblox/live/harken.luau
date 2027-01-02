-- Монстр «Harken»: высокий, с головой-киркой и рукой до земли (модель assets/harken). Превращает monster.luau (вид "harken"), ходит как обычный
-- персонаж; кости двигает src/client/Harken. Здесь тело, кнопки и урон. Атаки, позы, рык и эффект
-- убийства - от Organator (shared.MonsterFx.poses, shared.KillFx), без захвата и протыкания.
local api = ...
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService, Debris = game:GetService("HttpService"), game:GetService("Debris")
local Harken = require(ReplicatedStorage:WaitForChild("Harken", 10))
local SIZE = Harken.SIZE
local WALK, RUN = 22, 50
local DAMAGE = 100 -- удар и удар о землю, как у Organator: человека насмерть, монстра на треть
local REST = { HarkenDash = 2.5, HarkenAlert = 4 } -- сколько секунд до следующего раза
-- Звуки Organator: номер, громкость, скорость
local SOUNDS = { bark1 = { 7048639810, 2.2, 1 }, bark2 = { 7048641905, 2.2, 1 }, Roar1 = { 557015737, 3, 1 }, Roar2 = { 106179592807464, 3, 1 }, Roar3 = { 2670211312, 3, 0.8 }, dash = { 91804726042928, 3, 0.6 }, thump = { 365001429, 3, 0.8 } }

local SKINS = { Skin = 70897243528065, Horn = 108305169703273 } -- кожа; рога, шипы, лицо и когти
local meshes = {}
for title, id in SKINS do
	local ok, pack = pcall(function()
		return game:GetService("InsertService"):LoadAsset(id)
	end)
	local mesh = ok and pack:FindFirstChildWhichIsA("MeshPart", true)
	if mesh then
		local whole = Instance.new("Model")
		mesh.Parent = whole
		whole:ScaleTo(SIZE) -- вместе с костями
		local place, _, count = Harken.skin(mesh)
		if count > 0 then
			mesh:SetAttribute("Bones", count)
			mesh.Name, mesh.Anchored, mesh.CanCollide, mesh.CanTouch, mesh.CanQuery, mesh.Massless = title, false, false, false, false, true
			mesh.Parent = nil
			meshes[title] = { mesh, CFrame.new(0, -Harken.STAND, 0) * place }
		end
	end
	if not meshes[title] then
		warn("Сетка Harken не загрузилась: " .. title .. " " .. tostring(pack))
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
		humanoid.WalkSpeed = if session.running then RUN else WALK
	end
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
	sound(root, "Roar" .. math.random(3))
	for _, other in Players:GetPlayers() do -- дрожит у всех, кто рядом
		local near = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if near and (near.Position - root.Position).Magnitude < 140 then
			api.camera(other, { Shake = 3 })
		end
	end
	task.wait(1.5)
	if now == session then
		pose(session, {}, 0.4)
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
	local humanoid = session.character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.CameraOffset = Vector3.zero
	end
end
local function panel(player)
	local gui = make("ScreenGui", nil, { Name = "HarkenPanel", ResetOnSpawn = false })
	for _, info in { { "HarkenSwipe", "УДАР", 110, 36, 76 }, { "HarkenPound", "О ЗЕМЛЮ", 194, 36, 66 }, { "HarkenDash", "РЫВОК", 110, 120, 66 }, { "HarkenRun", "БЕГ", 184, 110, 58 }, { "HarkenAlert", "РЫК", 250, 110, 58 } } do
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
	for _, item in meshes do
		local skin = item[1]:Clone()
		skin.CFrame = root.CFrame * item[2]
		make("Weld", skin, { Name = "Fit", Part0 = root, Part1 = skin, C0 = item[2] })
		skin.Parent = model
	end
	local eye = make("Part", nil, { Name = "Eye", Size = Vector3.one * 0.2, Transparency = 1, Massless = true, CanCollide = false, CanTouch = false, CanQuery = false, CFrame = root.CFrame * CFrame.new(0, 34, -8) })
	make("Motor6D", eye, { Name = "Hold", Part0 = root, Part1 = eye, C0 = CFrame.new(0, 34, -8) })
	eye.Parent = model
	model.Parent = character
	-- Невидимое тело: в него попадают мечи и пистолеты
	local hull = make("Part", nil, { Name = "HarkenHull", Size = Vector3.new(7, 28, 7), Transparency = 1, Massless = true, CanCollide = false, CFrame = root.CFrame * CFrame.new(0, 14, 0) })
	hull:SetAttribute("MonsterPart", true)
	make("Weld", hull, { Part0 = root, Part1 = hull, C0 = CFrame.new(0, 14, 0) })
	hull.CollisionGroup, hull.Parent = root.CollisionGroup, character
	humanoid.CameraOffset = Vector3.new(0, 22, 0)
	local session: any = { player = player, character = character, model = model, extras = { hull }, gui = panel(player), running = false, till = 0, combo = 2, last = 0, rest = {} }
	now = session
	pace(session)
	task.spawn(roar, session)
	task.spawn(function()
		while now == session and model:IsDescendantOf(workspace) do
			task.wait(0.25)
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
	for _, part in workspace:GetPartBoundsInBox(root.CFrame * CFrame.new(0, 5, -far / 2 - 1), Vector3.new(wide, 20, far + 6), params) do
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
	sound(root, if heavy then (if math.random() < 0.5 then "Roar1" else "Roar3") else "bark" .. math.random(2))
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
		shared.MonsterFx.dust(root)
		sound(root, "thump")
	end
	local look = root.CFrame.LookVector
	blow(session, root, if heavy then 36 else 30, if heavy then 38 else 28, look)
	task.wait(if heavy then 0.15 else 0.2)
	if now == session and session.last == mark and os.clock() > session.till - 0.3 then
		pose(session, {}, if heavy then 0.3 else 0.4)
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
	elseif os.clock() < session.till or os.clock() < (session.rest[value] or 0) then
		return
	elseif value == "HarkenSwipe" then
		strike(session, false)
	elseif value == "HarkenPound" then
		strike(session, true)
	elseif value == "HarkenDash" or value == "HarkenAlert" then
		local root = session.character:FindFirstChild("HumanoidRootPart")
		session.rest[value] = os.clock() + REST[value]
		if value == "HarkenAlert" then
			roar(session)
		elseif root and shared.MonsterFx then
			session.till = os.clock() + 0.7
			pose(session, shared.MonsterFx.poses.dash, 0.15, "Quad", HIT)
			sound(root, "dash")
			shared.MonsterFx.lunge(root, 150, 0.4)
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
api.onStop(finish)
return "Harken готов"
