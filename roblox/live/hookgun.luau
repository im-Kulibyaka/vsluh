-- «Крюкомёт» у игроков на полях: выстрел сам наводится на гончую не дальше RANGE. Крюк вцепляется, стрелок на тросе тащится
-- за ней (движет его устройство: src/client/HookGun), а гончая постоянно теряет здоровье, пока не разгонится до SHAKE:
-- тогда тросы рвутся и всех раскидывает. Отпустить самому - коснуться ещё раз, прыгнуть или убрать предмет.
local api = ...
local Players, RunService, Debris = game:GetService("Players"), game:GetService("RunService"), game:GetService("Debris")
local NAME, RANGE, SHAKE, PAUSE = "Крюкомёт", 300, 400, 1.2
local HURT = 0.03 -- какую долю здоровья гончей забирает один крюк за секунду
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
local hooks = {} -- игрок -> { root, model, rope, fly }
local function loose(player, tossed)
	local hook = hooks[player]
	if not hook then
		return
	end
	hooks[player] = nil
	hook.rope:Destroy()
	hook.link:Destroy()
	if tossed then
		player:SetAttribute("HookToss", hook.speed)
	end
end
local function hound() -- тело гончей: персонаж, внутри которого модель Hound
	for _, model in workspace:GetChildren() do
		local root, humanoid = model:FindFirstChild("Hound") and model:FindFirstChild("HumanoidRootPart"), model:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			return root, humanoid
		end
	end
	return nil
end
local last = {}
local function fire(player, tool)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or player:GetAttribute("IsMonster") or tool.Parent ~= character then
		return
	elseif hooks[player] then
		loose(player)
		return
	elseif os.clock() - (last[player] or 0) < PAUSE then
		return
	end
	last[player] = os.clock()
	local goal, victim = hound()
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
	hooks[player] = { root = goal, victim = victim, tip = tip, rope = rope, fly = true, speed = 0, link = Instance.new("ObjectValue"), character = character, tool = tool, near = V(math.random(-10, 10) / 10, 1.2, math.random(15, 35) / 10) }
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
		if not root:IsDescendantOf(workspace) or hook.victim.Health <= 0 or not root.Parent:FindFirstChild("Hound") or player.Character ~= character or hook.tool.Parent ~= character
			or not hook.rope.Parent or character.Humanoid.Health <= 0 then
			loose(player)
			continue
		end
		local goal = root.CFrame * hook.near
		if hook.fly then -- летит и доворачивает за целью
			local gap = goal - hook.tip.Position
			local step = (FLY + root.AssemblyLinearVelocity.Magnitude) * delta
			if gap.Magnitude > step then
				hook.tip.CFrame = CFrame.lookAlong(hook.tip.Position + gap.Unit * step, gap.Unit)
				continue
			end
			hook.fly = false
			sound(hook.tip, BITE, 0.8, 1.5)
			hook.link.Name, hook.link.Value, hook.link.Parent = "HookTo", root, player
		end
		local body = character:FindFirstChild("HumanoidRootPart")
		local way = body and goal - body.Position
		hook.tip.CFrame = if way and way.Magnitude > 0.5 then CFrame.lookAlong(goal, way.Unit) else CFrame.new(goal)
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

local function give(player)
	local backpack = player:WaitForChild("Backpack", 10)
	local character = player.Character
	if not backpack or workspace:GetAttribute("Map") ~= "fields" or player.UserId == game.CreatorId and not player:GetAttribute("HookTest")
		or backpack:FindFirstChild(NAME) or character and character:FindFirstChild(NAME) then
		return
	end
	local tool = make("Tool", nil, { Name = NAME, ToolTip = "Коснитесь, чтобы зацепить гончую", CanBeDropped = false })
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
	tool.Activated:Connect(function()
		fire(player, tool)
	end)
	tool.Unequipped:Connect(function()
		loose(player)
	end)
	api.add(tool, backpack)
end
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, function()
		loose(player)
		task.wait(0.6)
		give(player)
	end)
	api.connect(player:GetAttributeChangedSignal("HookTest"), function()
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
	end)
	if player.Character then
		give(player)
	end
end)
api.onInput(function(player, kind)
	if kind == "unhook" then -- прыгнул
		loose(player)
	end
end)
api.connect(Players.PlayerRemoving, function(player)
	loose(player)
	last[player] = nil
end)
api.onStop(function()
	for player in table.clone(hooks) do
		loose(player)
	end
	count(0)
end)
return "Крюкомёты готовы"
