-- Превращение владельца игры в вендиго: тело и голова с рогами, анимации, рост, сила и удар когтями.
local api = ...
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local OUTFIT = 5082350605412153 -- "Wendigo", bundle 75010352959579
-- Шаги: тяжёлая походка Zombie, прыжок Vampire (наборы Roblox). Позы, дыхание и удар ниже свои.
local ANIMATIONS = {
	IdleAnimation = 619535834, WalkAnimation = 619537468, RunAnimation = 619536621, JumpAnimation = 1113742359,
	FallAnimation = 1113742092, ClimbAnimation = 619535091, SwimAnimation = 619537096,
}
local SCALE = 3.2
local STEP = "rbxassetid://9125404769" -- Giant Thumpy Dinosaur Footsteps, ProSoundEffects
local HOWL, GROWL = "rbxassetid://9113985604", "rbxassetid://9113980480"
local monster = Players:GetHumanoidDescriptionFromOutfitId(OUTFIT)
for name, id in ANIMATIONS do
	monster[name] = id
end
-- В наряде рога не записаны, а цвет тела зелёный: задаём сами.
monster.HairAccessory = "97483287253992"
for _, name in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
	monster[name] = Color3.fromRGB(45, 42, 42)
end
monster.HeightScale, monster.WidthScale, monster.DepthScale, monster.HeadScale = 1.05, 1, 1, 1

local state = {} -- игрок -> { original, active, busy, acting, joints }

local function sound(root, id, volume)
	if id == "" then
		return
	end
	local item = Instance.new("Sound")
	item.SoundId = id
	item.Volume = volume
	item.RollOffMaxDistance = 200
	item.Parent = root
	item:Play()
	if id ~= STEP then
		Debris:AddItem(item, 10)
	end
	return item
end

local function burst(root)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(60, 10, 14))
	smoke.LightInfluence = 0
	smoke.Size = NumberSequence.new(4, 9)
	smoke.Transparency = NumberSequence.new(0.2, 1)
	smoke.Lifetime = NumberRange.new(0.8, 1.4)
	smoke.Speed = NumberRange.new(6, 14)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Rate = 80
	smoke.Parent = root
	task.delay(0.5, function()
		smoke.Enabled = false
	end)
	Debris:AddItem(smoke, 3)
end

-- Поза накладывается поверх шагов: поворачиваем крепления суставов, и это видят все игроки.
-- Углы в градусах: x > 0 поднимает руку вперёд и голову вверх, x < 0 наклоняет корпус вперёд.
local STAND = {
	Waist = { -20, 0, 0 }, Neck = { 14, 0, 0 },
	LeftShoulder = { 8, 0, -10 }, RightShoulder = { 8, 0, 10 }, LeftElbow = { 25, 0, 0 }, RightElbow = { 25, 0, 0 },
}
local INHALE = { Waist = { -14, 0, 0 }, LeftShoulder = { 4, 0, -16 }, RightShoulder = { 4, 0, 16 } }
local ROAR = {
	Waist = { 18, 0, 0 }, Neck = { 30, 0, 0 },
	LeftShoulder = { 20, 0, -70 }, RightShoulder = { 20, 0, 70 }, LeftElbow = { 45, 0, 0 }, RightElbow = { 45, 0, 0 },
}
local WINDUP = {
	Waist = { 20, 0, 0 }, Neck = { 10, 0, 0 },
	LeftShoulder = { 165, 0, 0 }, RightShoulder = { 165, 0, 0 }, LeftElbow = { 30, 0, 0 }, RightElbow = { 30, 0, 0 },
}
local SLAM = {
	Waist = { -65, 0, 0 }, Neck = { 40, 0, 0 },
	LeftShoulder = { 70, 0, 0 }, RightShoulder = { 70, 0, 0 }, LeftElbow = { 5, 0, 0 }, RightElbow = { 5, 0, 0 },
}

-- AnimationConstraint подхватывает сдвиг креплений через раз, поэтому на время превращения
-- каждый сустав заменяется на Motor6D: шаги он играет так же, а поза C0 меняется надёжно.
local function findJoints(character)
	local joints = {}
	for _, item in character:GetDescendants() do
		if item:IsA("AnimationConstraint") and item.Attachment0 and item.Attachment1 then
			local motor = Instance.new("Motor6D")
			motor.Name = item.Name
			motor.Part0, motor.Part1 = item.Attachment0.Parent, item.Attachment1.Parent
			motor.C0, motor.C1 = item.Attachment0.CFrame, item.Attachment1.CFrame
			joints[item.Name] = { motor = motor, base = motor.C0, constraint = item, parent = item.Parent }
		elseif item:IsA("Motor6D") then
			joints[item.Name] = { motor = item, base = item.C0 }
		end
	end
	for _, joint in joints do
		if joint.constraint then
			joint.motor.Parent = joint.parent
			joint.constraint.Parent = nil
		end
	end
	return joints
end

local function pose(info, angles, seconds, style)
	for name, stand in STAND do
		local joint, angle = info.joints[name], angles[name] or stand
		if not joint then
			continue
		end
		local goal = joint.base * CFrame.Angles(math.rad(angle[1]), math.rad(angle[2]), math.rad(angle[3]))
		TweenService:Create(
			joint.motor,
			TweenInfo.new(seconds, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ C0 = goal }
		):Play()
	end
end

-- Вернуть суставы на место
local function straighten(info)
	for _, joint in info.joints do
		if joint.constraint and joint.parent.Parent then
			joint.constraint.Parent = joint.parent
			joint.motor:Destroy()
		else
			TweenService:Create(joint.motor, TweenInfo.new(0), { C0 = joint.base }):Play()
		end
	end
	info.joints = {}
end

-- Дыхание и подёргивания головы, пока монстр не занят ударом
local function breathe(info, character)
	local inhale = false
	while info.active and character.Parent do
		if not info.acting then
			inhale = not inhale
			pose(info, if inhale then INHALE else STAND, 2)
			if math.random() < 0.4 then
				task.wait(0.6)
				local neck = info.joints.Neck
				if neck and info.active and not info.acting then
					local twist = CFrame.Angles(math.rad(14), math.rad(math.random(-35, 35)), math.rad(math.random(-30, 30)))
					TweenService:Create(neck.motor, TweenInfo.new(0.13), { C0 = neck.base * twist }):Play()
				end
			end
		end
		task.wait(2.1)
	end
end

local function refresh(player)
	local gui = player.PlayerGui:FindFirstChild("MonsterPanel")
	if gui then
		local active = state[player].active
		gui.MonsterToggle.Text = if active then "Человек" else "Монстр"
		gui.MonsterToggle.BackgroundColor3 = Color3.fromHex(if active then "#3A3D4D" else "#A3262F")
		gui.MonsterAttack.Visible = active
		gui.MonsterAttack.BackgroundTransparency = if state[player].acting then 0.6 else 0.15
	end
end

-- Зрение монстра: у него туман далёкий, а живые видны сквозь него красным. Остальные видят как раньше.
local function senses(player, active)
	player:SetAttribute("MuteSteps", if active then true else nil)
	player:SetAttribute("AnimSpeed", if active then 0.75 else nil)
	api.view(player, if active
		then {
			FogEnd = 260, Ambient = Color3.fromRGB(95, 88, 100), OutdoorAmbient = Color3.fromRGB(95, 88, 100),
			HideParticles = { "Mist", "HighMist" },
		}
		else {})
	local old = player.PlayerGui:FindFirstChild("MonsterSight")
	if old then
		old:Destroy()
	end
	if not active then
		return
	end
	local sight = Instance.new("Folder") -- подсветку в PlayerGui видит только сам игрок
	sight.Name = "MonsterSight"
	sight.Parent = player.PlayerGui
	task.spawn(function()
		while sight.Parent do
			for _, other in Players:GetPlayers() do
				local mark = sight:FindFirstChild(other.Name)
				if other ~= player and other.Character then
					if not mark then
						mark = Instance.new("Highlight")
						mark.Name = other.Name
						mark.FillColor = Color3.fromRGB(255, 45, 35)
						mark.FillTransparency = 0.6
						mark.OutlineColor = Color3.fromRGB(255, 90, 70)
						mark.Parent = sight
					end
					mark.Adornee = other.Character
				end
			end
			for _, mark in sight:GetChildren() do
				if not Players:FindFirstChild(mark.Name) then
					mark:Destroy()
				end
			end
			task.wait(1)
		end
	end)
end

-- Тяжёлый шаг в момент, когда вынесенная вперёд ступня начинает идти назад, то есть касается земли.
local function footsteps(info, character)
	local root, humanoid = character.HumanoidRootPart, character.Humanoid
	local feet = {}
	for _, name in { "LeftFoot", "RightFoot" } do
		feet[name] = { last = 0, forward = false, at = 0 }
	end
	info.steps = 0
	while info.active and root.Parent do
		RunService.Heartbeat:Wait()
		local velocity = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		local walking = velocity.Magnitude > 3 and humanoid.FloorMaterial ~= Enum.Material.Air
		for name, foot in feet do
			local part = character:FindFirstChild(name)
			if part then
				local ahead = -root.CFrame:PointToObjectSpace(part.Position).Z
				local moved = ahead - foot.last
				if math.abs(moved) > 0.05 then
					if walking and foot.forward and moved < 0 and foot.last > 0.8 and os.clock() - foot.at > 0.3 then
						foot.at = os.clock()
						info.steps += 1
						local step = sound(root, STEP, 1.6)
						step.PlaybackSpeed = 0.85 + math.random() * 0.1
						Debris:AddItem(step, 0.9) -- в записи несколько шагов, нужен один
					end
					foot.forward = moved > 0
					foot.last = ahead
				end
			end
		end
	end
end

local function clearExtras(character)
	for _, item in character:GetDescendants() do
		if item:GetAttribute("MonsterPart") then
			item:Destroy()
		end
	end
end

local function change(player, active)
	local info = state[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if info.busy or not humanoid or humanoid.Health <= 0 or not root then
		return false, "нет живого персонажа"
	end
	info.busy = true
	burst(root)
	if active then
		info.original = humanoid:GetAppliedDescription()
	end
	info.active = false
	straighten(info)
	-- Обычный масштаб до смены тела: иначе он применится дважды и человек станет меньше.
	character:ScaleTo(1)
	local ok, err = pcall(function()
		humanoid:ApplyDescriptionAsync(if active then monster else info.original)
	end)
	info.busy = false
	if not ok then
		return false, tostring(err)
	end
	info.active = active
	clearExtras(character)
	if active then
		-- Дымка тумана висит на персонаже: на время убираем, чтобы она не выросла вместе с ним.
		local mist = character:FindFirstChild("Mist")
		if mist then
			mist.Parent = nil
		end
		character:ScaleTo(SCALE)
		if mist then
			mist.CFrame = root.CFrame * CFrame.new(0, 3, 0)
			mist.Parent = character
		end
	end
	humanoid.WalkSpeed = if active then 52 else 16
	humanoid.UseJumpPower = true
	humanoid.JumpPower = if active then 100 else 50
	humanoid.MaxHealth = if active then 300 else 100
	humanoid.Health = humanoid.MaxHealth
	if active then
		sound(root, HOWL, 2)
		info.joints = findJoints(character)
		info.acting = true
		pose(info, ROAR, 0.7, Enum.EasingStyle.Back)
		api.camera(player, { FieldOfView = 90, Shake = 1.5 })
		task.delay(2.3, function()
			info.acting = false
			refresh(player)
		end)
		task.spawn(breathe, info, character)
		task.spawn(footsteps, info, character)
		local head = character:FindFirstChild("Head")
		if head then
			local glow = Instance.new("PointLight") -- красный отсвет видно в темноте
			glow.Color = Color3.fromRGB(255, 40, 30)
			glow.Range, glow.Brightness = 24, 3
			glow:SetAttribute("MonsterPart", true)
			glow.Parent = head
		end
	end
	if not active then
		api.camera(player, { FieldOfView = 70 })
	end
	senses(player, active)
	refresh(player)
	return true
end

local function attack(player)
	local info = state[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not info.active or not root or not humanoid or humanoid.Health <= 0 or info.acting then
		return
	end
	info.acting = true
	refresh(player)
	pose(info, WINDUP, 0.5)
	sound(root, GROWL, 1.5)
	task.wait(0.55)
	pose(info, SLAM, 0.2, Enum.EasingStyle.Quad)
	task.wait(0.22)
	task.delay(0.35, function()
		pose(info, STAND, 0.55)
		task.wait(0.5)
		info.acting = false
		refresh(player)
	end)
	if not info.active or not root.Parent then
		return
	end
	api.camera(player, { Shake = 2 })
	-- Удар по всем живым перед монстром
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = { character }
	local hit = {}
	for _, part in workspace:GetPartBoundsInBox(root.CFrame * CFrame.new(0, 0, -11), Vector3.new(20, 24, 22), params) do
		local model = part:FindFirstAncestorOfClass("Model")
		local target = model and model:FindFirstChildOfClass("Humanoid")
		if target and not hit[target] then
			hit[target] = true
			target:TakeDamage(35)
		end
	end
end

local function button(parent, name, text, offset, color)
	local item = Instance.new("TextButton")
	item.Name = name
	item.Text = text
	item.Font = Enum.Font.GothamBold
	item.TextSize = 12
	item.TextColor3 = Color3.new(1, 1, 1)
	item.BackgroundColor3 = Color3.fromHex(color)
	item.AnchorPoint = Vector2.new(0, 0.5)
	item.Position = UDim2.new(0, 12, 0.4, offset) -- под кнопкой тумана
	item.Size = UDim2.fromOffset(92, 28)
	item:SetAttribute("Live", true)
	Instance.new("UICorner").Parent = item
	item.Parent = parent
	return item
end

api.eachPlayer(function(player)
	if player.UserId ~= game.CreatorId then
		return
	end
	state[player] = { active = false, busy = false, acting = false, joints = {} }
	local gui = Instance.new("ScreenGui")
	gui.Name = "MonsterPanel"
	gui.ResetOnSpawn = false
	button(gui, "MonsterToggle", "Монстр", 34, "#A3262F")
	-- Большая круглая кнопка под правый палец, рядом с прыжком
	local hit = button(gui, "MonsterAttack", "УДАР", 0, "#D9622B")
	hit.AnchorPoint = Vector2.new(1, 1)
	hit.Position = UDim2.new(1, -108, 1, -62)
	hit.Size = UDim2.fromOffset(96, 96)
	hit.TextSize = 20
	hit.UICorner.CornerRadius = UDim.new(1, 0)
	local ring = Instance.new("UIStroke")
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Color = Color3.new(1, 1, 1)
	ring.Thickness, ring.Transparency = 3, 0.35
	ring.Parent = hit
	hit.Visible = false
	api.add(gui, player:WaitForChild("PlayerGui"))
	api.connect(player.CharacterAdded, function()
		local info = state[player] -- после возрождения снова человек
		info.active, info.acting, info.joints = false, false, {}
		api.camera(player, { FieldOfView = 70 })
		senses(player, false)
		refresh(player)
	end)
end)

api.onInput(function(player, kind, value)
	if state[player] and kind == "button" then
		if value == "MonsterToggle" then
			local ok, err = change(player, not state[player].active)
			if not ok then
				warn("[Монстр]", err)
			end
		elseif value == "MonsterAttack" then
			attack(player)
		end
	elseif state[player] and kind == "key" and value == "F" then
		attack(player)
	end
end)

api.onStop(function()
	for player, info in state do
		if info.active and player.Parent then
			change(player, false)
		end
	end
end)
return "Кнопка превращения готова"
