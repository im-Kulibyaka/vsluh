-- «Барьер» у каждого игрока: касание ставит перед собой полупрозрачную светящуюся стену. У игрока их не больше LIMIT,
-- лишняя старая гаснет. Монстры пробивают барьер на скорости: «Гончая» (beast.luau) и вендиго на бегу (monster.luau).
local api = ...
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local NAME, LIMIT, PAUSE = "Барьер", 8, 0.6
local WIDE, TALL, AWAY = 17, 12, 10
local GLOW, GLASS = Color3.fromRGB(70, 225, 255), Color3.fromRGB(60, 150, 210)
local HUM, CRASH = "rbxassetid://9117406326", "rbxassetid://9114592245"

local home = Instance.new("Folder")
home.Name = "Barriers"
api.add(home, workspace)
local placed, last = {}, {} -- игрок -> его барьеры по порядку

local function piece(model, name, size, color, material, transparency)
	local part = Instance.new("Part")
	part.Name, part.Size, part.Color, part.Material, part.Transparency = name, size, color, material, transparency
	part.Anchored, part.CastShadow, part.CanTouch = true, false, false
	part.CanCollide, part.CanQuery = name == "Panel", name == "Panel"
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part:SetAttribute("Barrier", true)
	part.Parent = model
	return part
end
local function sound(part, id, volume, speed)
	local item = Instance.new("Sound")
	item.SoundId, item.Volume, item.PlaybackSpeed, item.RollOffMaxDistance = id, volume, speed, 180
	item.Parent = part
	item:Play()
	Debris:AddItem(item, 5)
end
local function build(at)
	local model = Instance.new("Model")
	model.Name = "Barrier"
	model:SetAttribute("Barrier", true)
	local neon = Enum.Material.Neon
	local parts = { [piece(model, "Panel", Vector3.new(WIDE, TALL, 0.5), GLASS, Enum.Material.Glass, 0.62)] = CFrame.identity }
	for _, side in { -1, 1 } do
		parts[piece(model, "Edge", Vector3.new(0.35, TALL + 0.5, 0.75), GLOW, neon, 0.1)] = CFrame.new(side * WIDE / 2, 0.25, 0)
		parts[piece(model, "Edge", Vector3.new(WIDE, 0.25, 0.7), GLOW, neon, 0.15)] = CFrame.new(0, side * TALL / 2, 0)
		-- Узор: наклонные линии от углов к середине
		parts[piece(model, "Line", Vector3.new(0.12, TALL * 0.62, 0.6), GLOW, neon, 0.45)] = CFrame.new(side * WIDE * 0.29, 0, 0) * CFrame.Angles(0, 0, side * 0.6)
		parts[piece(model, "Line", Vector3.new(WIDE * 0.3, 0.12, 0.6), GLOW, neon, 0.45)] = CFrame.new(0, side * TALL * 0.255, 0)
	end
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = GLOW, 16, 0.9
	for part, place in parts do
		part.CFrame = at * CFrame.new(0, -TALL, 0) * place
		TweenService:Create(part, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = at * place }):Play()
		if part.Name == "Panel" then
			model.PrimaryPart = part
			glow.Parent = part
		end
	end
	model.Parent = home
	sound(model.PrimaryPart, HUM, 0.5, 1.5)
	return model
end
-- Разлетается осколками по ходу удара
local function smash(model, way, speed)
	if not model or model.Parent ~= home then
		return false
	end
	local middle = model.PrimaryPart and model.PrimaryPart.CFrame or model:GetPivot()
	model:Destroy()
	local push = math.clamp(speed * 0.6, 60, 260)
	for index = 1, 14 do
		local shard = Instance.new("WedgePart")
		shard.Name, shard.Material, shard.Color, shard.Transparency = "BarrierShard", if index % 3 == 0 then Enum.Material.Neon else Enum.Material.Glass, if index % 3 == 0 then GLOW else GLASS, 0.35
		shard.Size = Vector3.new(0.3, math.random(10, 32) / 10, math.random(10, 32) / 10)
		shard.CanCollide, shard.CanQuery, shard.CanTouch, shard.CastShadow = false, false, false, false
		shard.CFrame = middle * CFrame.new((math.random() - 0.5) * WIDE, (math.random() - 0.5) * TALL, 0) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		shard.Parent = workspace
		shard.AssemblyLinearVelocity = way * push * (0.5 + math.random() * 0.7) + Vector3.new(math.random(-25, 25), math.random(10, 55), math.random(-25, 25))
		shard.AssemblyAngularVelocity = Vector3.new(math.random(-14, 14), math.random(-14, 14), math.random(-14, 14))
		TweenService:Create(shard, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
		Debris:AddItem(shard, 1.7)
	end
	local spot = Instance.new("Part")
	spot.Name, spot.Anchored, spot.Transparency, spot.CanCollide, spot.CanQuery, spot.CFrame = "BarrierSound", true, 1, false, false, middle
	spot.Parent = workspace
	sound(spot, CRASH, 1.2, 1)
	Debris:AddItem(spot, 4)
	return true
end
shared.Barriers = { smash = smash, home = home, build = build }

local floor = RaycastParams.new()
floor.FilterType, floor.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain, workspace.Baseplate }
local function place(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or humanoid.PlatformStand or player:GetAttribute("IsMonster") or os.clock() - (last[player] or 0) < PAUSE then
		return
	end
	last[player] = os.clock()
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.05 then look.Unit else -Vector3.zAxis
	local spot = root.Position + look * AWAY
	local hit = workspace:Raycast(spot + Vector3.new(0, 14, 0), Vector3.new(0, -60, 0), floor)
	local low = if hit then hit.Position.Y else root.Position.Y - 3
	local list = placed[player] or {}
	placed[player] = list
	for index = #list, 1, -1 do
		if list[index].Parent ~= home then
			table.remove(list, index)
		end
	end
	if #list >= LIMIT then
		table.remove(list, 1):Destroy()
	end
	table.insert(list, build(CFrame.lookAlong(Vector3.new(spot.X, low + TALL / 2 - 1, spot.Z), look)))
end

local function give(player)
	local backpack = player:WaitForChild("Backpack", 10)
	local character = player.Character
	if not backpack or backpack:FindFirstChild(NAME) or character and character:FindFirstChild(NAME) then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name, tool.ToolTip, tool.CanBeDropped = NAME, "Коснитесь, чтобы поставить стену", false
	tool:SetAttribute("Ghost", Vector3.new(WIDE, TALL, AWAY)) -- где встанет, показывает src/client/Ghost
	local handle: any
	for _, info in {
		{ Vector3.new(0.5, 0.5, 1.3), CFrame.identity, Color3.fromRGB(46, 50, 58), Enum.Material.Metal },
		{ Vector3.new(0.9, 0.9, 0.25), CFrame.new(0, 0, -0.75), Color3.fromRGB(70, 76, 88), Enum.Material.Metal },
		{ Vector3.new(0.6, 0.6, 0.12), CFrame.new(0, 0, -0.92), GLOW, Enum.Material.Neon },
		{ Vector3.new(0.12, 0.12, 1), CFrame.new(0, 0.28, 0), GLOW, Enum.Material.Neon },
	} do
		local part = Instance.new("Part")
		part.Name, part.Size, part.Color, part.Material = if handle then "Detail" else "Handle", info[1], info[3], info[4]
		part.CanCollide, part.CanTouch, part.CanQuery, part.Massless, part.CFrame = false, false, false, true, info[2]
		if handle then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = handle, part, part
		end
		handle = handle or part
		part.Parent = tool
	end
	tool.Activated:Connect(function()
		place(player)
	end)
	api.add(tool, backpack)
end
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, function()
		task.wait(0.5)
		give(player)
	end)
	if player.Character then
		give(player)
	end
end)
api.connect(Players.PlayerRemoving, function(player)
	for _, model in placed[player] or {} do
		model:Destroy()
	end
	placed[player], last[player] = nil, nil
end)
api.onStop(function()
	shared.Barriers = nil
end)
return "Барьеры розданы"
