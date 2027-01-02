-- «Спальный мешок» в бэкрумс у каждого игрока: касание стелит его на пол перед собой, после гибели игрок появляется на нём
-- (shared.Bed спрашивает live/cave.luau). Мешок у игрока один: постелил в другом месте - прежний убирается. Пропадает со сменой
-- карты или лабиринта и когда игрок выходит. Модели готовые, из Creator Store: Roblox отдаёт их, только если их взял владелец игры;
-- до тех пор стоит простой временный мешок.
local api = ...
local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local NAME, PAUSE = "Спальный мешок", 1
local LONG, WIDE = 7.5, 4 -- место, которое он занимает
local OPEN, ROLLED = { 133911070390575, 107937134452266 }, { 70783200830190, 132787419606673 } -- постеленный и свёрнутый, по порядку желания
local SOUND = "rbxassetid://9113468802"

local home
local function folder()
	if not home or not home.Parent then
		home = Instance.new("Folder")
		home.Name = "SleepBags"
		home:SetAttribute("Keep", true) -- «Очистка» (restart.luau) его не трогает
		api.add(home, workspace)
	end
	return home
end
local function here() -- карта, на которой мешок действует
	return if workspace:GetAttribute("Map") == "rooms" then `rooms {workspace:GetAttribute("MapSeed")}` else nil
end
local function part(model, size, at, color, material)
	local item = Instance.new("Part")
	item.Size, item.CFrame, item.Color, item.Material = size, at, color, material or Enum.Material.Fabric
	item.TopSurface, item.BottomSurface, item.Parent = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, model
	return item
end

-- Модель приводится к одному виду: длинной стороной по Z, самой тонкой вверх, точка - середина низа
local function fit(model, length)
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("JointInstance") or item:IsA("Constraint") or item:IsA("WeldConstraint") or item:IsA("Sound") or item:IsA("Seat") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery, item.Massless, item.Locked = true, false, false, false, true, true
		end
	end
	local box, size = model:GetBoundingBox()
	local axes = { { size.X, box.XVector }, { size.Y, box.YVector }, { size.Z, box.ZVector } }
	table.sort(axes, function(a, b)
		return a[1] < b[1]
	end)
	local up, along = axes[1][2], axes[3][2]
	if up:Dot(box.YVector) < -0.1 then
		up = -up
	end
	model.WorldPivot = CFrame.fromMatrix(box.Position - up * axes[1][1] / 2, up:Cross(along), up, along)
	model:ScaleTo(length / axes[3][1])
	return model
end
local function simple(rolled)
	local model = Instance.new("Model")
	local green, dark = Color3.fromRGB(66, 84, 60), Color3.fromRGB(44, 56, 42)
	if rolled then
		part(model, Vector3.new(2.4, 1, 1), CFrame.new(), green).Shape = Enum.PartType.Cylinder
		for _, side in { -0.7, 0.7 } do
			part(model, Vector3.new(0.18, 1.06, 1.06), CFrame.new(side, 0, 0), Color3.fromRGB(70, 48, 30)).Shape = Enum.PartType.Cylinder
		end
	else
		part(model, Vector3.new(3, 0.25, 7), CFrame.new(), dark)
		part(model, Vector3.new(2.9, 0.3, 5), CFrame.new(0, 0.25, 0.95), green)
		part(model, Vector3.new(2.2, 0.4, 1.2), CFrame.new(0, 0.3, -2.6), Color3.fromRGB(190, 184, 168))
	end
	return model
end
local looks = { open = fit(simple(false), 7), rolled = fit(simple(true), 2.4) }
local function load(ids)
	for _, id in ids do
		local ok, model = pcall(InsertService.LoadAsset, InsertService, id)
		if ok and model:FindFirstChildWhichIsA("BasePart", true) then
			return model
		end
	end
	return nil
end

local bags, last = {}, {} -- игрок -> { model, at, map }
local function remove(player)
	local bag = bags[player]
	bags[player] = nil
	if bag then
		bag.model:Destroy()
	end
end
local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Include
local space = OverlapParams.new()
space.FilterType = Enum.RaycastFilterType.Include
local function find(root) -- свободный пол: сначала перед игроком, потом по сторонам, потом прямо под ним
	local walls = { workspace.Terrain }
	for _, name in { "RoomsServer", "ReadyMap", "Baseplate" } do
		table.insert(walls, workspace:FindFirstChild(name))
	end
	solid.FilterDescendantsInstances, space.FilterDescendantsInstances = walls, walls
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.05 then look.Unit else -Vector3.zAxis
	for _, away in { LONG / 2 + 1, 0 } do
		for _, turn in { 0, 30, -30, 60, -60, 90, -90, 135, -135, 180 } do
			local way = CFrame.Angles(0, math.rad(turn), 0) * look
			local spot = root.Position + way * away
			local hit = workspace:Raycast(spot, Vector3.new(0, -9, 0), solid)
			if hit and hit.Normal.Y > 0.9 and not workspace:Raycast(root.Position, way * away, solid) then
				local at = CFrame.lookAlong(hit.Position, way)
				if #workspace:GetPartBoundsInBox(at * CFrame.new(0, 3, 0), Vector3.new(WIDE, 4, LONG), space) == 0 then
					return at
				end
			end
		end
	end
	return nil
end
local function place(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not here() or not root or not humanoid or humanoid.Health <= 0 or humanoid.PlatformStand or player:GetAttribute("IsMonster") or os.clock() - (last[player] or 0) < PAUSE then
		return false
	end
	local at = find(root)
	if not at then
		return false
	end
	last[player] = os.clock()
	remove(player)
	local model = looks.open:Clone()
	model.Name = "SleepBag"
	model:PivotTo(at)
	-- Невидимый пол: появившийся игрок стоит на нём, даже если комнаты вокруг ещё не построились
	local pad = part(model, Vector3.new(10, 1, 10), at * CFrame.new(0, -0.5, 0), Color3.new())
	pad.Name, pad.Anchored, pad.Transparency, pad.CanQuery, pad.CanTouch, pad.CastShadow = "Pad", true, 1, false, false, false
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Volume, sound.RollOffMaxDistance, sound.Parent = SOUND, 0.9, 70, pad
	model.Parent = folder()
	sound:Play()
	bags[player] = { model = model, at = at, map = here() }
	return true
end
-- Где появиться: над мешком, лицом вдоль него. nil - мешка нет
shared.Bed = function(player, stand)
	local bag = bags[player]
	if bag and bag.map == here() and bag.model.Parent then
		return bag.at * CFrame.new(0, stand + 0.5, 0)
	end
	return nil
end
shared.BedPlace = place -- для проверок

local function tool(player)
	local item = Instance.new("Tool")
	item.Name, item.ToolTip, item.CanBeDropped = NAME, "Коснитесь, чтобы постелить: после гибели вы появитесь на нём", false
	local handle = part(item, Vector3.new(0.4, 0.4, 0.4), CFrame.new(), Color3.new())
	handle.Name, handle.Transparency, handle.CanCollide, handle.CanTouch, handle.CanQuery, handle.Massless = "Handle", 1, false, false, false, true
	local look = looks.rolled:Clone()
	look:PivotTo(CFrame.new(0, -0.9, 0) * CFrame.Angles(0, math.pi / 2, 0))
	for _, piece in look:GetDescendants() do
		if piece:IsA("BasePart") then
			piece.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = handle, piece, piece
		end
	end
	look.Parent = item
	item.Activated:Connect(function()
		if item.Parent == player.Character then
			place(player)
		end
	end)
	return item
end
local function each(player, act) -- все мешки-предметы игрока
	for _, where in { player:FindFirstChildOfClass("Backpack") or false, player.Character or false } do
		local item = where and where:FindFirstChild(NAME)
		if item then
			act(item)
		end
	end
end
local function give(player)
	local backpack = here() and player:WaitForChild("Backpack", 10)
	local has = false
	each(player, function()
		has = true
	end)
	if backpack and not has and here() then
		api.add(tool(player), backpack)
	end
end
local function renew(player)
	if bags[player] and bags[player].map ~= here() then
		remove(player)
	end
	if here() then
		give(player)
	else
		each(player, function(item)
			item:Destroy()
		end)
	end
end
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, function()
		task.wait(0.9) -- после остальных предметов
		give(player)
	end)
	for _, name in { "Map", "MapSeed" } do
		api.connect(workspace:GetAttributeChangedSignal(name), function()
			task.defer(renew, player)
		end)
	end
	if player.Character then
		give(player)
	end
end)
api.connect(Players.PlayerRemoving, function(player)
	remove(player)
	last[player] = nil
end)
api.onStop(function()
	shared.Bed, shared.BedPlace = nil, nil
end)
api.spawn(function() -- готовые модели вместо временных
	local open, rolled = load(OPEN), load(ROLLED)
	looks.open = if open then fit(open, 7) else looks.open
	looks.rolled = if rolled then fit(rolled, 2.2) else looks.rolled
	workspace:SetAttribute("SleepBagLook", `{open ~= nil} {rolled ~= nil}`)
	if rolled then
		for _, player in Players:GetPlayers() do
			each(player, function(item)
				item:Destroy()
			end)
			give(player)
		end
	end
end)
return "Спальные мешки розданы"
