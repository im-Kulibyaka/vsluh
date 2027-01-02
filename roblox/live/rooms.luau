-- Бэкрумс на сервере: те же стены, что строит телефон (src/client/Rooms), только без вида, вокруг каждого игрока. Нужны
-- мишеням, ударам и броскам, которые считает сервер. Лежат в камере: её содержимое игрокам не пересылается.
local api = ...
local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Land, Rooms = require(ReplicatedStorage:WaitForChild("Land", 5)), require(ReplicatedStorage:WaitForChild("Rooms", 5))
local home = Instance.new("Camera")
home.Name = "RoomsServer"
api.add(home, workspace)

-- Готовые части из бесплатных моделей Creator Store (владелец взял их себе, иначе Roblox их не отдаёт). Скрипты из них убраны.
-- Каждая часть приведена к размеру комнат, стоит на полу своей точкой и смотрит в -Z; всё лежит в ReplicatedStorage.RoomsKit
local STORE = { look = 100894624090923, walls = 13516426705, pieces = 120947013709924, things = 85109149496756, kane = 9964385474 }
local GROW = Rooms.HEIGHT / 10 -- в наборах стены высотой 10
local function load(id)
	for attempt = 1, 3 do
		local ok, model = pcall(InsertService.LoadAsset, InsertService, id)
		if ok then
			for _, item in model:GetDescendants() do
				if item:IsA("LuaSourceContainer") or item:IsA("Sound") then
					item:Destroy()
				end
			end
			return model
		end
		warn("[Бэкрумс] набор", id, model)
		task.wait(attempt * 2)
	end
	return nil
end
local function shelf(kit, name)
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = name, kit
	return folder
end
-- info: Scale, Turn (градусы, чтобы лицо смотрело в -Z), Lift - высота над полом, Weight - как часто, Solid - можно ли упереться
local function prepare(item, folder, name, info)
	if not item then
		return nil
	end
	local model = Instance.new("Model")
	item:Clone().Parent = model
	for _, part in model:GetDescendants() do
		if part:IsA("Light") or part:IsA("Attachment") or part:IsA("JointInstance") or part:IsA("WeldConstraint") then
			part:Destroy()
		elseif part:IsA("BasePart") then
			local mark = part.Material == Enum.Material.Neon and (part.Color == Color3.new(0, 1, 0) or part.Color == Color3.new(1, 0, 0))
			if mark or part.Transparency >= 1 and not part:FindFirstChildWhichIsA("Decal") then
				part:Destroy() -- пометки автора
			else
				part.Anchored, part.Locked, part.CastShadow, part.CanTouch = true, true, false, false
				part.CanCollide = info.Solid == true
				part.CanQuery = part.CanCollide
			end
		end
	end
	model:ScaleTo(info.Scale or 1)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			for x = -1, 1, 2 do
				for y = -1, 1, 2 do
					for z = -1, 1, 2 do
						local corner = part.CFrame * (part.Size / 2 * Vector3.new(x, y, z))
						low, high = low:Min(corner), high:Max(corner)
					end
				end
			end
		end
	end
	local size, middle = high - low, (low + high) / 2
	local turn = info.Turn or if folder.Name == "Wall" and size.X < size.Z then 90 else 0 -- у стены вещь стоит вдоль неё
	model.WorldPivot = CFrame.new(middle.X, low.Y, middle.Z) * CFrame.Angles(0, math.rad(turn), 0)
	model:SetAttribute("Deep", if turn % 180 == 0 then size.Z else size.X)
	model:SetAttribute("Tall", size.Y)
	model:SetAttribute("Lift", info.Lift)
	model:SetAttribute("Weight", info.Weight)
	model.Name, model.Parent = name, folder
	return model
end
local function skin(folder, name, source, trim, dirt) -- обои: цвет и рисунок со стены из набора
	local part = Instance.new("Part")
	part.Name, part.Anchored = name, true
	part.Material, part.MaterialVariant, part.Color = source.Material, source.MaterialVariant, source.Color
	part:SetAttribute("Trim", trim)
	local picture
	for _, item in source:GetChildren() do
		if item:IsA("Texture") and (not dirt or item.Texture ~= dirt.Texture) and not (picture and picture.StudsPerTileU >= item.StudsPerTileU) then
			picture = item
		end
	end
	for index, item in { picture or false, dirt or false } do
		if item then
			local copy = item:Clone()
			copy.Name = if index == 1 then "Paper" else "Dirt"
			copy.StudsPerTileU *= GROW
			copy.StudsPerTileV = if index == 1 then copy.StudsPerTileV * GROW else Rooms.HEIGHT
			copy.Parent = part
		end
	end
	part.Parent = folder
end
local function publish(kit)
	kit:SetAttribute("Ready", #kit:GetDescendants()) -- телефон ждёт, пока приедут все
	for _, old in ReplicatedStorage:GetChildren() do
		if old.Name == "RoomsKit" then
			old:Destroy()
		end
	end
	api.add(kit, ReplicatedStorage)
end
-- Вид Kane Pixels: только пол, потолок, обои и колонны с той карты
local function gatherKane()
	local raw = load(STORE.kane)
	if not raw then
		return 0
	end
	local wall, small, caps = nil, {}, {}
	for _, item in raw:GetDescendants() do
		if item.Name == "Wall" and item:IsA("BasePart") then
			wall = wall or item
			if item.Size.Y > 11 and math.abs(item.Size.Z - 4.56) < 0.1 and item.Size.X < 2 then
				table.insert(small, item)
			elseif item.Size.Y > 11 and math.abs(item.Size.X - 3.31) < 0.1 and item.Size.Z < 2 then
				table.insert(caps, item)
			end
		end
	end
	local kit = Instance.new("Folder")
	kit.Name = "RoomsKit"
	for name, info in { Skins = { wall, Enum.NormalId.Front }, Floor = { raw:FindFirstChild("Floor", true) }, Ceiling = { raw:FindFirstChild("Ceiling", true), Enum.NormalId.Bottom } } do
		local part = Instance.new("Part")
		part.Name, part.Anchored = "1", true
		part.Material, part.MaterialVariant, part.Color = info[1].Material, info[1].MaterialVariant, info[1].Color
		for _, item in info[1]:GetChildren() do
			if item:IsA("Texture") and item.Face == info[2] then
				local copy = item:Clone()
				copy.Name = "Paper"
				copy.StudsPerTileU *= Rooms.HEIGHT / 11.9
				copy.StudsPerTileV *= Rooms.HEIGHT / 11.9
				copy.Parent = part
			end
		end
		part.Parent = shelf(kit, name)
	end
	local pillars = shelf(kit, "Pillars")
	for index = 1, 4 do
		local cap = caps[index * 7 % #caps + 1]
		local group = Instance.new("Model")
		cap:Clone().Parent = group
		for _, side in small do
			if (side.Position - cap.Position).Magnitude < 2.5 then
				side:Clone().Parent = group
			end
		end
		prepare(group, pillars, tostring(index), { Scale = Rooms.HEIGHT / cap.Size.Y, Solid = true, Turn = index * 90 })
	end
	publish(kit)
	return 1
end
local function gather(kane)
	if kane then
		return gatherKane()
	end
	local raw, count = {}, 0
	for name, id in STORE do
		if name ~= "kane" then
			raw[name] = load(id)
			count += if raw[name] then 1 else 0
		end
	end
	if not raw.look or not raw.walls then
		return count -- телефон построит простые стены
	end
	local look, walls = raw.look:FindFirstChild("Backrooms kit"), raw.walls:FindFirstChildWhichIsA("Model")
	local pieces = raw.pieces and raw.pieces:FindFirstChild("Backrooms Props")
	local things = raw.things and raw.things:FindFirstChild("Backrooms Asset Pack")
	for _, item in look["Put me in MaterialService"]:GetChildren() do
		if not game:GetService("MaterialService"):FindFirstChild(item.Name) then
			api.add(item:Clone(), game:GetService("MaterialService"))
		end
	end
	local kit = Instance.new("Folder")
	kit.Name = "RoomsKit"
	local skins, dirt, arrows, red = shelf(kit, "Skins"), nil, nil, nil
	for _, item in walls:GetDescendants() do
		if item:IsA("Texture") and item.Texture:find("54778975") then
			dirt = dirt or item
		elseif item:IsA("Texture") and item.Texture:find("13393152680") then
			if item.Parent.Color.G < 0.1 then
				red = item.Parent
			else
				arrows = item.Parent
			end
		end
	end
	local wood = Color3.fromRGB(153, 154, 114)
	skin(skins, "1", arrows, wood, dirt)
	skin(skins, "2", look.Wall.wall3, wood, dirt)
	skin(skins, "3", look.Wall.wall2, wood, dirt)
	skin(skins, "4", look.Wall.wall, wood, dirt)
	skin(skins, "5", red, Color3.fromRGB(130, 0, 0), dirt)
	skin(shelf(kit, "Floor"), "1", look.Floor.Floor, wood)
	skin(shelf(kit, "Ceiling"), "1", if things then things.Structure.TilesCeiling else look.Floor.Floor, wood)
	local pillars = shelf(kit, "Pillars")
	for index = 1, 4 do
		prepare(look.Pillar[`Pillar{index}`], pillars, tostring(index), { Scale = GROW, Solid = true })
	end
	local niches = shelf(kit, "Niches")
	for index, item in look.Decoration:GetChildren() do
		if item:IsA("Model") and item:GetExtentsSize().Y > 9 then
			local size = item:GetExtentsSize()
			prepare(item, niches, tostring(index), { Scale = Rooms.HEIGHT / size.Y, Solid = true, Turn = if size.X < size.Z then 90 else 0 })
		end
	end
	local wall, ground, roof = shelf(kit, "Wall"), shelf(kit, "Ground"), shelf(kit, "Roof")
	prepare(look.Decoration.Socket, wall, "Socket", { Scale = 2, Lift = 1.9, Weight = 4 })
	prepare(look.Decoration.PartWall, wall, "Rail", { Scale = 1.3, Lift = 4.2, Weight = 3 })
	prepare(look.Decoration.ventilation, wall, "Vent", { Scale = 1.4, Lift = 13 })
	prepare(look.Decoration.bucket2, ground, "Bucket", { Solid = true })
	prepare(look.Decoration.Puddle, ground, "Puddle", { Lift = 0.03, Weight = 2 })
	prepare(look.Decoration.Puddle2, ground, "Puddle2", { Lift = 0.03 })
	prepare(look["Decoration (Roof)"]["ceiling ventilation"], roof, "Vent", { Scale = 1.5, Weight = 2 })
	if things then
		local own = things.Models
		-- Дверь выхода: сама дверь и табличка над ней
		local exit = Instance.new("Model")
		local door, sign = own.FakePushDoor:Clone(), own["Exit Sign"]:Clone()
		door.Parent, sign.Parent = exit, exit
		local middle, size = door:GetBoundingBox()
		sign:ScaleTo(0.5)
		sign:PivotTo(sign:GetPivot() + middle.Position + Vector3.new(0, size.Y / 2 + 0.7, -0.35) - sign:GetBoundingBox().Position)
		prepare(exit, wall, "Exit", { Scale = 1.7, Solid = true, Weight = 2 })
		prepare(own.WoodDrawer, wall, "Drawer", { Solid = true, Weight = 2 })
		prepare(own["Picture Frame"], wall, "Picture", { Lift = 5.5 })
		prepare(own["Wood Chair"], ground, "WoodChair", { Solid = true })
		prepare(own["Wood Table"], ground, "Table", { Solid = true })
		prepare(own["Ceiling Vent Cover"], roof, "Cover", {})
	end
	if pieces then
		prepare(pieces.Shelf, wall, "Shelf", { Solid = true })
		prepare(pieces.Chair, wall, "ChairByWall", { Solid = true })
		prepare(pieces.Chair, ground, "Chair", { Solid = true, Weight = 2 })
		prepare(pieces["Step Ladder"], ground, "Ladder", { Solid = true })
		prepare(pieces.Pallet, ground, "Pallet", { Solid = true })
	end
	publish(kit)
	return count
end

local AROUND = 1.3 -- в кусках
local chunks, current, gathered = {}, nil, nil
local function wall(size, at, parent)
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Locked, part.Transparency = "wall", true, true, 1
	part.Size, part.Position, part.Parent = size, at, parent
end
api.spawn(function()
	while true do
		local seed = if Land.ready and Land.ready() then nil else Land.rooms()
		local kane = seed ~= nil and Rooms.kane ~= nil and Rooms.kane(seed)
		if seed and gathered ~= kane then -- наборы нужны только этой карте
			gathered = kane
			task.spawn(function()
				local ok, count = pcall(gather, kane)
				if not ok then
					warn("[Бэкрумс] части не собраны:", count)
				end
				workspace:SetAttribute("RoomsKit", tostring(count))
			end)
		end
		if seed ~= current then
			home:ClearAllChildren()
			table.clear(chunks)
			current = seed
		end
		if seed then
			local need = {}
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root then
					local x, z = (root.Position.X + Rooms.CELL / 2) / Rooms.SIDE, (root.Position.Z + Rooms.CELL / 2) / Rooms.SIDE
					for dx = -2, 2 do
						for dz = -2, 2 do
							local key = Vector3.new(x // 1 + dx, 0, z // 1 + dz)
							if Vector2.new(key.X + 0.5 - x, key.Z + 0.5 - z).Magnitude < AROUND then
								need[key] = true
							end
						end
					end
				end
			end
			for key in need do
				if not chunks[key] then
					local model = Instance.new("Model")
					for _, block in (Rooms.chunk(key.X, key.Z, seed)) do
						if block.kind ~= "trim" then
							wall(block.size, block.at, model)
						end
					end
					local middle = Vector3.new((key.X + 0.5) * Rooms.SIDE - Rooms.CELL / 2, Rooms.FLOOR, (key.Z + 0.5) * Rooms.SIDE - Rooms.CELL / 2)
					wall(Vector3.new(Rooms.SIDE, 1, Rooms.SIDE), middle - Vector3.new(0, 0.5, 0), model)
					wall(Vector3.new(Rooms.SIDE, 1, Rooms.SIDE), middle + Vector3.new(0, Rooms.HEIGHT + 0.5, 0), model)
					model.Parent = home
					chunks[key] = model
					task.wait()
				end
			end
			for key, model in chunks do
				if not need[key] then
					model:Destroy()
					chunks[key] = nil
				end
			end
		end
		task.wait(0.3)
	end
end)
return "Комнаты на сервере готовы"
