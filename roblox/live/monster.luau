-- Превращение владельца игры в вендиго: тело и голова с рогами, анимации, рост, сила и удар когтями.
local api = ...
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local OUTFIT = 5082350605412153 -- "Wendigo", bundle 75010352959579
-- Набор Werewolf от Roblox: сутулая звериная походка
local ANIMATIONS = {
	IdleAnimation = 1113752682, WalkAnimation = 1113751657, RunAnimation = 1113750642, JumpAnimation = 1113752285,
	FallAnimation = 1113751889, ClimbAnimation = 1113754738, SwimAnimation = 1113752975,
}
local HOWL, GROWL = "rbxassetid://9113985604", "rbxassetid://9113980480"
local SLASH = "rbxassetid://522635514" -- стандартный взмах Roblox для R15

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

local state = {} -- игрок -> { original, active, busy, attackAt }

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
	Debris:AddItem(item, 10)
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

local function refresh(player)
	local gui = player.PlayerGui:FindFirstChild("MonsterPanel")
	if gui then
		local active = state[player].active
		gui.MonsterToggle.Text = if active then "Человек" else "Монстр"
		gui.MonsterToggle.BackgroundColor3 = Color3.fromHex(if active then "#3A3D4D" else "#A3262F")
		gui.MonsterAttack.Visible = active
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
		character:ScaleTo(1.6)
	end
	humanoid.WalkSpeed = if active then 30 else 16
	humanoid.UseJumpPower = true
	humanoid.JumpPower = if active then 75 else 50
	humanoid.MaxHealth = if active then 300 else 100
	humanoid.Health = humanoid.MaxHealth
	if active then
		sound(root, HOWL, 2)
		local head = character:FindFirstChild("Head")
		if head then
			local glow = Instance.new("PointLight") -- красный отсвет видно в темноте
			glow.Color = Color3.fromRGB(255, 40, 30)
			glow.Range, glow.Brightness = 12, 2
			glow:SetAttribute("MonsterPart", true)
			glow.Parent = head
		end
	end
	refresh(player)
	return true
end

local function attack(player)
	local info = state[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not info.active or not root or not humanoid or humanoid.Health <= 0 or os.clock() - info.attackAt < 0.8 then
		return
	end
	info.attackAt = os.clock()
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		local animation = Instance.new("Animation")
		animation.AnimationId = SLASH
		local track = animator:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		track:Play()
	end
	sound(root, GROWL, 1.5)
	-- Удар по всем живым перед монстром
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = { character }
	local hit = {}
	for _, part in workspace:GetPartBoundsInBox(root.CFrame * CFrame.new(0, 0, -6), Vector3.new(11, 11, 12), params) do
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
	state[player] = { active = false, busy = false, attackAt = 0 }
	local gui = Instance.new("ScreenGui")
	gui.Name = "MonsterPanel"
	gui.ResetOnSpawn = false
	button(gui, "MonsterToggle", "Монстр", 34, "#A3262F")
	button(gui, "MonsterAttack", "Удар", 68, "#D9622B").Visible = false
	api.add(gui, player:WaitForChild("PlayerGui"))
	api.connect(player.CharacterAdded, function()
		state[player].active = false -- после возрождения снова человек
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
