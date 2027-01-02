-- Меч каждому игроку, как фонарик: выдаётся сам и возвращается после возрождения. Нажатие на экран - удар.
-- Ранит всех, кто перед игроком: людей, монстров и мишени, а барьеры (live/barrier.luau) разбивает за несколько ударов. Попадание считает сервер. Монстр мечом не пользуется.
local api = ...
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local NAME = "Меч"
local HUMAN = 25 -- урон человеку: 4 удара
local SHARE = 0.05 -- урон монстру: доля его полного здоровья, 20 ударов на любого (у Organator здоровья 15000)
local REACH, PAUSE, SWING = 8.5, 0.55, 0.13 -- длина удара, пауза между ударами, через сколько меч доходит до цели
local THICK = 4.5 -- половина толщины монстра
local SPLAT = { "rbxassetid://88105098975797", "rbxassetid://82260638071101" } -- те же, что в monster.luau
local ARC = math.cos(math.rad(65))

local function sound(parent, id, volume)
	local item = Instance.new("Sound")
	item.SoundId, item.Volume, item.RollOffMaxDistance = id, volume, 120
	item.PlaybackSpeed = 0.94 + math.random() * 0.12
	item.Parent = parent
	item:Play()
	Debris:AddItem(item, 3)
end
local function blood(place)
	local spot = Instance.new("Attachment")
	spot.Parent, spot.WorldPosition = workspace.Terrain, place
	local drops = Instance.new("ParticleEmitter")
	drops.Texture = "rbxasset://textures/particles/smoke_main.dds"
	drops.Color, drops.LightInfluence = ColorSequence.new(Color3.fromRGB(125, 6, 10)), 1
	drops.Size = NumberSequence.new(0.35, 0.1)
	drops.Lifetime, drops.Speed = NumberRange.new(0.3, 0.7), NumberRange.new(6, 14)
	drops.SpreadAngle, drops.Acceleration = Vector2.new(180, 180), Vector3.new(0, -50, 0)
	drops.Enabled, drops.Parent = false, spot
	drops:Emit(22)
	Debris:AddItem(spot, 2)
end

-- Точка тела цели, до которой дошёл меч, или nil. Монстр высокий, поэтому бить можно по любой его части: по ногам тоже
local function touch(root, model, humanoid, body)
	local monster = Players:GetPlayerFromCharacter(model) and Players:GetPlayerFromCharacter(model):GetAttribute("IsMonster")
	local flat = (body.Position - root.Position) * Vector3.new(1, 0, 1)
	local distance = flat.Magnitude
	local feet = body.Position.Y - body.Size.Y / 2 - humanoid.HipHeight
	if distance > REACH + (if monster then THICK else 0) or root.Position.Y < feet - 5 or root.Position.Y > body.Position.Y + 8 then
		return nil
	end
	local near = if monster then THICK + 1.5 else 2 -- вплотную попадает с любой стороны
	if distance > near and flat.Unit:Dot((root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit) < ARC then
		return nil
	end
	local high = math.clamp(root.Position.Y, feet + 1, body.Position.Y + 2)
	local aim = Vector3.new(body.Position.X, high, body.Position.Z)
	-- Сквозь стены и землю не достаёт
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { root.Parent, model }
	local wall = workspace:Raycast(root.Position, aim - root.Position, params)
	if wall and wall.Instance.Anchored and wall.Instance.CanCollide then
		return nil
	end
	return if monster and distance > THICK then aim - flat.Unit * (THICK - 2) else aim, monster
end
local function strike(character)
	local root = character:FindFirstChild("HumanoidRootPart")
	local own = character:FindFirstChildOfClass("Humanoid")
	if not root or not own or own.Health <= 0 then
		return 0
	end
	local count = 0
	for _, model in workspace:GetChildren() do
		local humanoid = model ~= character and model:IsA("Model") and model:FindFirstChildOfClass("Humanoid")
		local body = humanoid and humanoid.Health > 0 and model:FindFirstChild("HumanoidRootPart")
		if body then
			local place, monster = touch(root, model, humanoid, body)
			if place then
				count += 1
				humanoid:TakeDamage(if monster then humanoid.MaxHealth * SHARE else HUMAN)
				blood(place)
				sound(body, SPLAT[math.random(#SPLAT)], 0.8)
			end
		end
	end
	if shared.Barriers then
		count += shared.Barriers.cut(root, REACH)
	end
	return count
end

local function build(player)
	local tool = Instance.new("Tool")
	tool.Name, tool.ToolTip, tool.CanBeDropped = NAME, "Нажмите на экран, чтобы ударить", false
	tool.GripForward, tool.GripRight, tool.GripUp = Vector3.new(-1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1)
	tool.GripPos = Vector3.new(0, 0, -1.5)
	local handle = Instance.new("Part")
	handle.Name, handle.Size, handle.CanCollide, handle.Massless = "Handle", Vector3.new(1, 0.8, 4), false, true
	handle.CanTouch, handle.CanQuery = false, false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.MeshId, mesh.TextureId = Enum.MeshType.FileMesh, "rbxasset://fonts/sword.mesh", "rbxasset://textures/SwordTexture.png"
	mesh.Parent = handle
	local low, tip = Instance.new("Attachment"), Instance.new("Attachment")
	low.Position, tip.Position = Vector3.new(0, 0, 0.4), Vector3.new(0, 0, 2)
	low.Parent, tip.Parent = handle, handle
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.Enabled = low, tip, 0.14, false
	trail.Transparency, trail.Color = NumberSequence.new(0.55, 1), ColorSequence.new(Color3.fromRGB(222, 226, 235))
	trail.Parent = handle
	handle.Parent = tool

	local last = 0
	tool.Equipped:Connect(function()
		if player:GetAttribute("IsMonster") then
			task.defer(function()
				if tool.Parent == player.Character and player:FindFirstChild("Backpack") then
					tool.Parent = player.Backpack
				end
			end)
			return
		end
		sound(handle, "rbxasset://sounds/unsheath.wav", 0.5)
	end)
	tool.Activated:Connect(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 or tool.Parent ~= character or player:GetAttribute("IsMonster") or os.clock() - last < PAUSE then
			return
		end
		last = os.clock()
		local move = Instance.new("StringValue") -- по этому значению стандартный Animate играет взмах
		move.Name, move.Value = "toolanim", "Slash"
		move.Parent = tool
		Debris:AddItem(move, 1)
		trail.Enabled = true
		sound(handle, "rbxasset://sounds/swordslash.wav", 0.7)
		task.wait(SWING)
		if tool.Parent == character then
			strike(character)
		end
		task.wait(0.2)
		trail.Enabled = false
	end)
	return tool
end

local function give(player)
	local backpack = player:WaitForChild("Backpack", 10)
	local character = player.Character
	if not backpack or backpack:FindFirstChild(NAME) or character and character:FindFirstChild(NAME) then
		return
	end
	api.add(build(player), backpack)
end
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, function()
		task.wait(0.6) -- после фонарика, чтобы он остался первым
		give(player)
	end)
	api.connect(player:GetAttributeChangedSignal("IsMonster"), function()
		local held = player.Character and player.Character:FindFirstChild(NAME)
		if held and player:GetAttribute("IsMonster") and player:FindFirstChild("Backpack") then
			held.Parent = player.Backpack
		end
	end)
	api.connect(workspace:GetAttributeChangedSignal("Map"), function() -- на полях меч владельца забирается: на другой карте вернуть
		task.wait(0.6)
		give(player)
	end)
	if player.Character then
		give(player)
	end
end)
return "Мечи выданы"
