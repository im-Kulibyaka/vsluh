-- «Крюкомёт» у всех на полях: выстрел сам наводится на гончую не дальше RANGE. Крюк вонзается в тело, и стрелка волочит
-- за ней на жёсткой штанге длины LENGTH: она не тянется и не провисает. Гончая постоянно теряет здоровье, пока не разгонится
-- до SHAKE: тогда всех срывает и раскидывает. Отпустить самому - коснуться ещё раз, прыгнуть или убрать предмет.
-- Штанга - это Motor6D HookPole между телом гончей и стрелком (одно целое, поэтому на всех экранах длина одна), а как стрелок
-- тащится и поворачивает следом, считает каждое устройство: src/client/HookGun.
-- Переключатель «КРЮК / ПИСТОЛЕТ» виден, пока предмет в руках. Пистолет бьёт пулями: сам наводится на гончую, а если её рядом
-- нет - на другого монстра или мишень перед игроком. Людей не ранит, барьеры и холмы пулю останавливают.
-- Стрелять может и мишень: shared.HookGun.arm(модель) даёт ей крюкомёт, стреляет она сама.
local api = ...
local Players, RunService, Debris = game:GetService("Players"), game:GetService("RunService"), game:GetService("Debris")
local NAME, RANGE, SHAKE, PAUSE = "Крюкомёт", 300, 400, 1.2
local LENGTH, REEL = 24, 260 -- длина штанги (хвост не достаёт) и с какой скоростью сначала подтягивает
local HURT = 0.03 -- какую долю здоровья гончей забирает один крюк за секунду
local BULLET, QUICK, AIM = 0.02, 0.3, math.cos(math.rad(50)) -- пистолет: доля здоровья за попадание, пауза, угол наводки на остальных
local FLY = 700 -- скорость крюка
local GLOW, DARK, STEEL = Color3.fromRGB(70, 225, 255), Color3.fromRGB(34, 37, 44), Color3.fromRGB(92, 99, 112)
local FLAT = Vector3.new(1, 0, 1)
local SHOT, BITE, SNAP = "rbxassetid://9117406326", "rbxassetid://9114592245", "rbxassetid://9117406326"

local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function sound(part, id, volume, speed)
	local item = make("Sound", part, { SoundId = id, Volume = volume, PlaybackSpeed = speed, RollOffMaxDistance = 250 })
	item:Play()
	Debris:AddItem(item, 5)
end

-- Пистолет: корпус, рукоять, светящиеся катушки, в стволе сложенный крюк
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local METAL, SMOOTH, NEON = Enum.Material.Metal, Enum.Material.SmoothPlastic, Enum.Material.Neon
local BODY = {
	{ V(0.3, 0.75, 0.38), C(0, 0, 0) * A(-0.25, 0, 0), DARK, SMOOTH },
	{ V(0.34, 0.42, 1.5), C(0, 0.5, -0.45), DARK, METAL }, { V(0.38, 0.14, 1.1), C(0, 0.74, -0.35), STEEL, METAL },
	{ V(0.24, 0.24, 0.9), C(0, 0.5, -1.55), STEEL, METAL }, { V(0.36, 0.36, 0.14), C(0, 0.5, -1.25), DARK, METAL },
	{ V(0.34, 0.34, 0.12), C(0, 0.5, -1.95), DARK, METAL }, { V(0.06, 0.1, 1.2), C(0.18, 0.56, -0.45), GLOW, NEON },
	{ V(0.06, 0.1, 1.2), C(-0.18, 0.56, -0.45), GLOW, NEON }, { V(0.3, 0.3, 0.06), C(0, 0.5, -1.5), GLOW, NEON },
	{ V(0.3, 0.3, 0.06), C(0, 0.5, -1.7), GLOW, NEON }, { V(0.1, 0.12, 0.3), C(0, 0.86, -0.1), GLOW, NEON },
	{ V(0.44, 0.44, 0.34), C(0, 0.46, 0.2), STEEL, METAL }, { V(0.46, 0.2, 0.2), C(0, 0.46, 0.2), GLOW, NEON },
	{ V(0.08, 0.3, 0.1), C(0, 0.18, -0.32) * A(0.3, 0, 0), STEEL, METAL },
}
local function claw(parent, root, size) -- крюк: стержень и три лапы
	for index = 0, 2 do
		local part = make("Part", parent, {
			Name = "Prong", Size = V(0.1, 0.1, 0.7) * size, Color = STEEL, Material = METAL, CanCollide = false, CanQuery = false, CanTouch = false, Massless = true,
			CFrame = root.CFrame * A(0, 0, index * math.pi * 2 / 3) * C(0, 0.2 * size, -0.3 * size) * A(-0.5, 0, 0),
		})
		make("WeldConstraint", part, { Part0 = root, Part1 = part })
	end
end
local hooks = {} -- игрок или мишень -> { root, tip, rope, fly, pole.. }
local function bodyOf(who)
	return if who:IsA("Player") then who.Character else who
end
local floor = RaycastParams.new()
floor.FilterType, floor.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain, workspace.Baseplate }
local function low(at)
	local hit = workspace:Raycast(Vector3.new(at.X, at.Y + 120, at.Z), Vector3.new(0, -3000, 0), floor)
	return if hit then hit.Position.Y else 20
end
-- Вонзить: крюк приварен к телу, стрелок на штанге
local function latch(hook)
	local prey, body, humanoid = hook.root, hook.character:FindFirstChild("HumanoidRootPart"), hook.character:FindFirstChildOfClass("Humanoid")
	local bone = prey.Parent.Hound:FindFirstChild("BoneBack") or prey
	hook.tip.Anchored, hook.tip.Massless = false, true
	hook.tip.CFrame = bone.CFrame * hook.stuck
	make("Weld", hook.tip, { Part0 = bone, Part1 = hook.tip, C0 = hook.stuck })
	humanoid.Sit, humanoid.PlatformStand = false, true
	local owner = Players:GetPlayerFromCharacter(prey.Parent)
	prey.RootPriority = 100 -- всё вместе движет тот, кто управляет гончей
	hook.spot, hook.long = body.Position, math.max((body.Position - prey.Position).Magnitude, LENGTH)
	local pole = make("Motor6D", nil, { Name = "HookPole", Part0 = prey, Part1 = body, C0 = prey.CFrame:Inverse() * body.CFrame })
	pole:SetAttribute("Near", hook.near)
	pole:SetAttribute("Length", LENGTH)
	pole:SetAttribute("Reel", REEL)
	pole.Parent = body
	pole:AddTag("HookPole")
	hook.pole = pole
	if prey:CanSetNetworkOwnership() then
		prey:SetNetworkOwner(owner)
	end
end
local function loose(player, tossed)
	local hook = hooks[player]
	if not hook then
		return
	end
	hooks[player] = nil
	hook.rope:Destroy()
	if not hook.pole then
		return
	end
	hook.pole:Destroy()
	local body, humanoid = hook.character:FindFirstChild("HumanoidRootPart"), hook.character:FindFirstChildOfClass("Humanoid")
	if not body or not humanoid or humanoid.Health <= 0 or not hook.character:IsDescendantOf(workspace) then
		return
	end
	local way = (hook.root.Position - hook.spot) * FLAT
	way = if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis
	body.CFrame = CFrame.lookAlong(Vector3.new(hook.spot.X, low(hook.spot) + (if tossed then 5 else 3.5), hook.spot.Z), way)
	if tossed then -- летит кубарем и потом встаёт: monster.luau
		local side = way:Cross(Vector3.yAxis) * (math.random() - 0.5)
		shared.MonsterFx.knock(hook.character, humanoid, body, (way + side).Unit, 0, 150)
	else
		body.AssemblyLinearVelocity, body.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		if player:IsA("Player") and player.Parent and body:CanSetNetworkOwnership() then
			body:SetNetworkOwner(player)
		end
	end
end
local function hound(at) -- тело ближайшей гончей: персонаж, внутри которого модель Hound
	local best, victim
	for _, model in workspace:GetChildren() do
		local root, humanoid = model:FindFirstChild("Hound") and model:FindFirstChild("HumanoidRootPart"), model:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 and not (best and (best.Position - at).Magnitude < (root.Position - at).Magnitude) then
			best, victim = root, humanoid
		end
	end
	return best, victim
end
-- Цель пистолета: гончая с любой стороны, остальные монстры и мишени только перед игроком
local function foe(character, root)
	local best, victim = hound(root.Position)
	if best and best.Parent ~= character and (best.Position - root.Position).Magnitude <= RANGE then
		return best, victim
	end
	best, victim = nil, nil
	local near = RANGE
	for _, model in workspace:GetChildren() do
		local owner = model ~= character and Players:GetPlayerFromCharacter(model)
		local humanoid = model ~= character and model:IsA("Model") and (model.Name == "Мишень" or owner and owner:GetAttribute("IsMonster")) and model:FindFirstChildOfClass("Humanoid")
		local body = humanoid and humanoid.Health > 0 and model:FindFirstChild("HumanoidRootPart")
		local gap = body and body.Position - root.Position
		if gap and gap.Magnitude < near and gap.Magnitude > 0.1 and gap.Unit:Dot(root.CFrame.LookVector) > AIM then
			best, victim, near = body, humanoid, gap.Magnitude
		end
	end
	return best, victim
end
local modes, last = {}, {} -- modes: игрок -> true, если выбран пистолет
local function shoot(player, tool, character, root)
	if os.clock() - (last[player] or 0) < QUICK then
		return
	end
	last[player] = os.clock()
	local goal, victim = foe(character, root)
	local from = root.Position + V(0, 1.2, 0)
	local way = if goal then goal.Position - from else root.CFrame.LookVector * RANGE
	local params = RaycastParams.new()
	params.FilterDescendantsInstances, params.RespectCanCollide = { character, if goal then goal.Parent else nil }, true
	local wall = workspace:Raycast(from, way, params)
	local finish = if wall then wall.Position else from + way
	local muzzle = tool.Handle.Muzzle.WorldPosition
	local long = (finish - muzzle).Magnitude
	local flash = make("Part", nil, {
		Name = "HookShot", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = NEON, Color = GLOW,
		Size = V(0.14, 0.14, math.max(long, 0.1)), CFrame = CFrame.lookAt(muzzle, finish + V(0, 0.001, 0)) * C(0, 0, -long / 2), Transparency = 0.15,
	})
	api.add(flash, workspace)
	game:GetService("TweenService"):Create(flash, TweenInfo.new(0.16), { Transparency = 1, Size = V(0.02, 0.02, flash.Size.Z) }):Play()
	Debris:AddItem(flash, 0.2)
	sound(tool.Handle, SHOT, 0.6, 2.6)
	if victim and not wall then
		victim:TakeDamage(victim.MaxHealth * BULLET * (if goal.Parent.Name == "Мишень" then 10 else 1))
		sound(goal, BITE, 0.35, 2.4)
	end
end
local function fire(player, tool)
	local character = bodyOf(player)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or player:GetAttribute("IsMonster") or tool.Parent ~= character then
		return
	elseif modes[player] then
		shoot(player, tool, character, root)
		return
	elseif hooks[player] then
		loose(player)
		return
	elseif os.clock() - (last[player] or 0) < PAUSE then
		return
	end
	last[player] = os.clock()
	local goal, victim = hound(root.Position)
	local muzzle = tool.Handle.Muzzle
	if not goal or goal.Parent == character or (goal.Position - root.Position).Magnitude > RANGE then
		sound(tool.Handle, SHOT, 0.3, 2.2) -- цели рядом нет
		return
	end
	sound(tool.Handle, SHOT, 0.9, 0.8)
	local rope = make("Model", nil, { Name = "HookRope" })
	local tip = make("Part", rope, {
		Name = "Hook", Size = V(0.35, 0.35, 0.9), Color = DARK, Material = METAL, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CFrame = CFrame.lookAt(muzzle.WorldPosition, goal.Position),
	})
	claw(rope, tip, 2)
	for _, part in rope:GetChildren() do -- лапы держит сварка, закреплён только стержень
		part.Anchored = part == tip
	end
	local far = make("Attachment", tip, { Position = V(0, 0, 0.45) })
	make("Beam", tip, { Attachment0 = muzzle, Attachment1 = far, FaceCamera = true, Segments = 1, Width0 = 0.28, Width1 = 0.28, LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(GLOW), Transparency = NumberSequence.new(0.1) })
	make("Beam", tip, { Attachment0 = muzzle, Attachment1 = far, FaceCamera = true, Segments = 1, Width0 = 0.9, Width1 = 0.9, LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(GLOW), Transparency = NumberSequence.new(0.8) })
	make("PointLight", tip, { Color = GLOW, Range = 12, Brightness = 2 })
	local near = V(math.random(-11, 11) / 10, 1.1, math.random(24, 34) / 10) -- место на крупе
	hooks[player] = { root = goal, victim = victim, tip = tip, rope = rope, fly = true, speed = 0, character = character, tool = tool, near = near, stuck = CFrame.lookAlong(near, V(-near.X * 0.5, -0.5, -1)) }
	api.add(rope, workspace)
end
local hud -- подсказка гончей: сколько человек на ней висит
local function count(number)
	local owner = Players:GetPlayerByUserId(game.CreatorId)
	local gui = owner and owner:FindFirstChildOfClass("PlayerGui")
	if number > 0 and gui and not hud then
		hud = make("ScreenGui", nil, { Name = "HookHud", ResetOnSpawn = false })
		local text = make("TextLabel", hud, {
			Name = "Text", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(250, 30), Font = Enum.Font.GothamBold, TextSize = 13,
			TextColor3 = Color3.fromHex("#F0F1F4"), BackgroundColor3 = Color3.fromHex("#5E6169"), BackgroundTransparency = 0.35,
		})
		make("UICorner", text, { CornerRadius = UDim.new(0, 10) })
		api.add(hud, gui)
	elseif number == 0 and hud then
		hud:Destroy()
		hud = nil
	end
	if hud then
		hud.Text.Text = `На крюках: {number}. Сбросить - разгон до {SHAKE}`
	end
end
api.connect(RunService.Heartbeat, function(delta)
	local number = 0
	for player, hook in table.clone(hooks) do
		local root, character = hook.root, hook.character
		if not root:IsDescendantOf(workspace) or hook.victim.Health <= 0 or not root.Parent:FindFirstChild("Hound") or bodyOf(player) ~= character or not character:IsDescendantOf(workspace) or hook.tool.Parent ~= character
			or not hook.rope.Parent or character.Humanoid.Health <= 0 then
			loose(player)
			continue
		end
		if hook.fly then -- летит и доворачивает за целью
			local goal = root.CFrame * hook.near
			local gap = goal - hook.tip.Position
			local step = (FLY + root.AssemblyLinearVelocity.Magnitude) * delta
			if gap.Magnitude > step then
				hook.tip.CFrame = CFrame.lookAlong(hook.tip.Position + gap.Unit * step, gap.Unit)
				continue
			end
			hook.fly = false
			latch(hook)
			sound(hook.tip, BITE, 0.8, 1.5)
		end
		-- Где стрелок сейчас на экранах: сервер саму штангу не двигает
		local anchor = root.CFrame * hook.near
		local away = (hook.spot - anchor) * FLAT
		hook.long = math.max(LENGTH, hook.long - REEL * delta)
		hook.spot = anchor + (if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis) * hook.long
		hook.speed = (root.AssemblyLinearVelocity * FLAT).Magnitude
		number += 1
		if hook.speed >= SHAKE then
			sound(root, SNAP, 1, 1.8)
			loose(player, true)
		else
			hook.victim:TakeDamage(hook.victim.MaxHealth * HURT * delta)
		end
	end
	count(number)
end)

local function gun()
	local tool = make("Tool", nil, { Name = NAME, ToolTip = "Коснитесь, чтобы выстрелить", CanBeDropped = false })
	local handle
	for index, info in BODY do
		local part = make("Part", tool, {
			Name = if index == 1 then "Handle" else "Detail", Size = info[1], CFrame = info[2], Color = info[3], Material = info[4],
			CanCollide = false, CanQuery = false, CanTouch = false, Massless = true, CastShadow = index == 2,
		})
		handle = handle or part
		if part ~= handle then
			make("WeldConstraint", part, { Part0 = handle, Part1 = part })
		end
	end
	local muzzle = make("Attachment", handle, { Name = "Muzzle" })
	muzzle.WorldPosition = V(0, 0.5, -2.05)
	tool.Grip = BODY[1][2]:Inverse() * C(0, -0.05, 0)
	return tool
end
-- Мишень стреляет сама, пока гончая рядом; после срыва через несколько секунд снова
shared.HookGun = {
	arm = function(model)
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if model:FindFirstChild(NAME) or not humanoid then
			return
		end
		model:SetAttribute("Possessed", true) -- targets.luau не возвращает её на место
		local tool = api.add(gun(), model)
		humanoid:EquipTool(tool)
		api.spawn(function()
			while tool:IsDescendantOf(workspace) and humanoid.Health > 0 do
				task.wait(1)
				local goal = not hooks[model] and not humanoid.PlatformStand and hound(model:GetPivot().Position)
				local root = model:FindFirstChild("HumanoidRootPart")
				if goal and root and (goal.Position - root.Position).Magnitude > RANGE and (goal.AssemblyLinearVelocity * FLAT).Magnitude < 40 then -- гончая убежала и остановилась: мишень встаёт неподалёку
					local spot = goal.Position + (goal.CFrame.LookVector * FLAT).Unit * 60
					model:PivotTo(CFrame.new(spot.X, low(spot) + 4, spot.Z))
					task.wait(1)
				elseif goal and root and (goal.Position - root.Position).Magnitude <= RANGE then
					model:PivotTo(CFrame.lookAt(root.Position, Vector3.new(goal.Position.X, root.Position.Y, goal.Position.Z)))
					task.wait(0.4)
					fire(model, tool)
				end
			end
			loose(model)
		end)
	end,
}
-- Переключатель над предметами: одна кнопка из двух половин, выбранная светлее
local menus = {}
local function show(player)
	local gui = menus[player]
	if gui and gui.Parent then
		local character = player.Character
		gui.Enabled = character ~= nil and character:FindFirstChild(NAME) ~= nil and not player:GetAttribute("IsMonster")
		for name, on in { HookModeHook = not modes[player], HookModeGun = modes[player] == true } do
			gui.Card[name].BackgroundTransparency = if on then 0.25 else 1
			gui.Card[name].TextTransparency = if on then 0 else 0.35
		end
	end
end
local function menu(player)
	local gui = make("ScreenGui", nil, { Name = "HookMode", ResetOnSpawn = false, Enabled = false })
	local card = make("Frame", gui, {
		Name = "Card", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -76), Size = UDim2.fromOffset(204, 38),
		BackgroundColor3 = Color3.fromHex("#5E6168"), BackgroundTransparency = 0.45,
	})
	make("UICorner", card, { CornerRadius = UDim.new(0, 19) })
	make("UIStroke", card, { Color = Color3.fromHex("#D6D8DE"), Transparency = 0.65 })
	for index, info in { { "HookModeHook", "КРЮК" }, { "HookModeGun", "ПИСТОЛЕТ" } } do
		local button = make("TextButton", nil, {
			Name = info[1], Text = info[2], Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Color3.fromHex("#F0F1F4"), AutoButtonColor = false,
			Position = UDim2.fromOffset(3 + (index - 1) * 99, 3), Size = UDim2.fromOffset(99, 32), BackgroundColor3 = Color3.fromHex("#8A8E97"),
		})
		make("UICorner", button, { CornerRadius = UDim.new(0, 16) })
		button:SetAttribute("Live", true)
		button.Parent = card
	end
	menus[player] = api.add(gui, player:WaitForChild("PlayerGui")) or gui
	show(player)
end
local function give(player)
	local backpack = player:WaitForChild("Backpack", 10)
	local character = player.Character
	if not backpack or workspace:GetAttribute("Map") ~= "fields" -- всем, владельцу тоже
		or backpack:FindFirstChild(NAME) or character and character:FindFirstChild(NAME) then
		return
	end
	local tool = gun()
	tool.Activated:Connect(function()
		fire(player, tool)
	end)
	tool.Equipped:Connect(function()
		show(player)
	end)
	tool.Unequipped:Connect(function()
		loose(player)
		task.defer(show, player)
	end)
	api.add(tool, backpack)
end
api.eachPlayer(function(player)
	task.spawn(menu, player)
	api.connect(player.CharacterAdded, function()
		loose(player)
		show(player)
		task.wait(0.6)
		give(player)
	end)
	api.connect(workspace:GetAttributeChangedSignal("Map"), function()
		if workspace:GetAttribute("Map") == "fields" then
			give(player)
			return
		end
		for _, place in { player:FindFirstChildOfClass("Backpack") or false, player.Character or false } do
			local tool = place and place:FindFirstChild(NAME)
			if tool then
				tool:Destroy()
			end
		end
		show(player)
	end)
	if player.Character then
		give(player)
	end
end)
api.onInput(function(player, kind, value)
	if kind == "unhook" then -- прыгнул
		loose(player)
	elseif kind == "button" and (value == "HookModeHook" or value == "HookModeGun") then
		modes[player] = value == "HookModeGun" or nil
		loose(player)
		show(player)
	end
end)
api.connect(Players.PlayerRemoving, function(player)
	loose(player)
	last[player], modes[player], menus[player] = nil, nil, nil
end)
api.onStop(function()
	for player in table.clone(hooks) do
		loose(player)
	end
	count(0)
	shared.HookGun = nil
end)
return "Крюкомёты готовы"
