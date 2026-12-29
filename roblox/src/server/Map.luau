-- Карты и постройки. Новая карта — новая функция в таблице Map.List.
local Players = game:GetService("Players")

local Map = {}
Map.Current = ""

local mapFolder = Instance.new("Folder")
mapFolder.Name = "Map"
mapFolder.Parent = workspace
local buildFolder = Instance.new("Folder")
buildFolder.Name = "Builds"
buildFolder.Parent = workspace
Map.Folder = mapFolder
Map.Builds = buildFolder

local M = Enum.Material

local function part(size: Vector3, position: Vector3 | CFrame, color: string, material: Enum.Material?, extra: { [string]: any }?): Part
	local item = Instance.new("Part")
	item.Anchored = true
	item.TopSurface = Enum.SurfaceType.Smooth
	item.BottomSurface = Enum.SurfaceType.Smooth
	item.Size = size
	item.CFrame = if typeof(position) == "CFrame" then position else CFrame.new(position :: Vector3)
	item.Color = Color3.fromHex(color)
	item.Material = material or M.SmoothPlastic
	if extra then
		for key, value in extra do
			(item :: any)[key] = value
		end
	end
	item.Parent = mapFolder
	return item
end

local function spawnAt(position: Vector3)
	local pad = Instance.new("SpawnLocation")
	pad.Anchored = true
	pad.Neutral = true
	pad.Duration = 3
	pad.Size = Vector3.new(8, 1, 8)
	pad.Position = position
	pad.Color = Color3.fromHex("#C9B6FF")
	pad.Material = M.SmoothPlastic
	pad.TopSurface = Enum.SurfaceType.Smooth
	pad.Parent = mapFolder
end

local function tree(position: Vector3, height: number)
	part(Vector3.new(2, height, 2), position + Vector3.new(0, height / 2, 0), "#7A5232", M.Wood)
	for level = 0, 2 do
		local width = 11 - level * 3
		part(Vector3.new(width, 3, width), position + Vector3.new(0, height + level * 2.5, 0), if level % 2 == 0 then "#3E9B4F" else "#4FB062", M.Grass)
	end
end

local function lamp(position: Vector3)
	part(Vector3.new(0.8, 12, 0.8), position + Vector3.new(0, 6, 0), "#33343D", M.Metal)
	local bulb = part(Vector3.new(2, 2, 2), position + Vector3.new(0, 12.5, 0), "#FFE7A8", M.Neon, { Shape = Enum.PartType.Ball })
	local light = Instance.new("PointLight")
	light.Range = 28
	light.Color = Color3.fromHex("#FFE7A8")
	light.Parent = bulb
end

local function house(position: Vector3, color: string, turn: number)
	local base = CFrame.new(position) * CFrame.Angles(0, math.rad(turn), 0)
	local function wall(size: Vector3, offset: Vector3, wallColor: string?, material: Enum.Material?)
		part(size, base * CFrame.new(offset), wallColor or color, material or M.Brick)
	end
	wall(Vector3.new(24, 1, 20), Vector3.new(0, 0.5, 0), "#A8835A", M.WoodPlanks)
	wall(Vector3.new(24, 12, 1), Vector3.new(0, 7, 9.5))
	wall(Vector3.new(1, 12, 20), Vector3.new(-11.5, 7, 0))
	wall(Vector3.new(1, 12, 20), Vector3.new(11.5, 7, 0))
	wall(Vector3.new(9, 12, 1), Vector3.new(-7.5, 7, -9.5))
	wall(Vector3.new(9, 12, 1), Vector3.new(7.5, 7, -9.5))
	wall(Vector3.new(6, 3, 1), Vector3.new(0, 11.5, -9.5))
	wall(Vector3.new(28, 1, 24), Vector3.new(0, 13.5, 0), "#5B3A3A", M.Slate)
	wall(Vector3.new(20, 2, 16), Vector3.new(0, 15, 0), "#6E4646", M.Slate)
end

Map.List = {
	baseplate = {
		Title = "Baseplate",
		Build = function()
			-- Как стандартный шаблон Baseplate в Studio
			local base = part(Vector3.new(2048, 16, 2048), Vector3.new(0, -8, 0), "#5B5B5B", M.Plastic, { Name = "Baseplate" })
			local grid = Instance.new("Texture")
			grid.Face = Enum.NormalId.Top
			grid.Texture = "rbxassetid://6372755229"
			grid.Color3 = Color3.new(0, 0, 0)
			grid.Transparency = 0.8
			grid.StudsPerTileU = 8
			grid.StudsPerTileV = 8
			grid.Parent = base
			spawnAt(Vector3.new(0, 0.5, 0))
		end,
	},
	plaza = {
		Title = "Площадь",
		Build = function()
			part(Vector3.new(260, 4, 260), Vector3.new(0, -2, 0), "#6DBE6B", M.Grass)
			part(Vector3.new(260, 0.4, 14), Vector3.new(0, 0.1, 0), "#CFC6B4", M.Cobblestone)
			part(Vector3.new(14, 0.4, 260), Vector3.new(0, 0.12, 0), "#CFC6B4", M.Cobblestone)
			local flat = CFrame.Angles(0, 0, math.rad(90))
			part(Vector3.new(0.6, 60, 60), CFrame.new(0, 0.2, 0) * flat, "#DDD5C5", M.Cobblestone, { Shape = Enum.PartType.Cylinder })
			part(Vector3.new(3, 22, 22), CFrame.new(0, 1.5, 0) * flat, "#9AA3B5", M.Marble, { Shape = Enum.PartType.Cylinder })
			part(Vector3.new(0.4, 19, 19), CFrame.new(0, 3.1, 0) * flat, "#58B7F0", M.Glass, { Shape = Enum.PartType.Cylinder, Transparency = 0.25 })
			part(Vector3.new(9, 4, 4), CFrame.new(0, 5, 0) * flat, "#9AA3B5", M.Marble, { Shape = Enum.PartType.Cylinder })
			part(Vector3.new(4, 4, 4), Vector3.new(0, 11, 0), "#7FD0FF", M.Neon, { Shape = Enum.PartType.Ball })
			house(Vector3.new(60, 0, 60), "#D98F6C", 0)
			house(Vector3.new(-60, 0, 60), "#8FB3D9", 0)
			house(Vector3.new(60, 0, -60), "#D9C46C", 180)
			house(Vector3.new(-60, 0, -60), "#A98FD9", 180)
			for index = 0, 15 do
				local angle = index / 16 * math.pi * 2 + 0.2
				tree(Vector3.new(math.cos(angle) * 112, 0, math.sin(angle) * 112), 8 + index % 3 * 2)
			end
			for _, spot in { Vector3.new(26, 0, 26), Vector3.new(-26, 0, 26), Vector3.new(26, 0, -26), Vector3.new(-26, 0, -26) } do
				lamp(spot)
			end
			for index, x in { -36, 0, 36 } do
				spawnAt(Vector3.new(x, 0.5, if index == 2 then 38 else 0))
			end
		end,
	},
	arena = {
		Title = "Арена",
		Build = function()
			part(Vector3.new(150, 4, 150), Vector3.new(0, -2, 0), "#D8B878", M.Sand)
			for side = 0, 3 do
				part(Vector3.new(154, 24, 4), CFrame.Angles(0, math.rad(side * 90), 0) * CFrame.new(0, 10, 75), "#8C7356", M.Brick)
			end
			-- Горка в центре: на ней идёт «Царь горы».
			for level = 0, 4 do
				local width = 44 - level * 8
				part(Vector3.new(width, 3, width), Vector3.new(0, 1.5 + level * 3, 0), if level == 4 then "#FFD166" else "#A58B68", if level == 4 then M.Neon else M.Slate)
			end
			for index = 0, 7 do
				local angle = index / 8 * math.pi * 2 + 0.4
				part(Vector3.new(5, 14, 5), Vector3.new(math.cos(angle) * 50, 7, math.sin(angle) * 50), "#B79D7A", M.Marble)
			end
			for _, spot in { Vector3.new(62, 0.5, 62), Vector3.new(-62, 0.5, 62), Vector3.new(62, 0.5, -62), Vector3.new(-62, 0.5, -62) } do
				spawnAt(spot)
			end
		end,
	},
	tower = {
		Title = "Башня",
		Build = function()
			part(Vector3.new(90, 4, 90), Vector3.new(0, -2, 0), "#4B4458", M.Slate)
			part(Vector3.new(16, 190, 16), Vector3.new(0, 95, 0), "#5E5670", M.Brick)
			local palette = { "#FF8FCF", "#C77DFF", "#4D7CFE", "#4CC9F0", "#5DD39E", "#FFD166" }
			for step = 1, 40 do
				local angle = math.rad(step * 20)
				local width = if step % 10 == 0 then 11 else 8
				part(Vector3.new(width, 1, width), CFrame.Angles(0, angle, 0) * CFrame.new(0, step * 4.5, 28), palette[step % #palette + 1], M.SmoothPlastic)
			end
			-- Последняя ступень (180) ведёт на крышу.
			part(Vector3.new(16, 1, 16), CFrame.Angles(0, math.rad(832), 0) * CFrame.new(0, 184, 24), "#FFD166", M.Neon, { Name = "Finish" })
			spawnAt(Vector3.new(-32, 0.5, 32))
			spawnAt(Vector3.new(32, 0.5, -32))
		end,
	},
	islands = {
		Title = "Острова",
		Build = function()
			local function island(center: Vector3, width: number)
				part(Vector3.new(width, 5, width), center - Vector3.new(0, 2.5, 0), "#74C56F", M.Grass)
				part(Vector3.new(width * 0.75, 8, width * 0.75), center - Vector3.new(0, 9, 0), "#8A6A4B", M.Ground)
				part(Vector3.new(width * 0.4, 8, width * 0.4), center - Vector3.new(0, 17, 0), "#6F5640", M.Rock)
			end
			island(Vector3.zero, 60)
			spawnAt(Vector3.new(0, 0.5, 0))
			tree(Vector3.new(20, 0, 20), 9)
			tree(Vector3.new(-21, 0, 15), 11)
			for index = 0, 5 do
				local turn = CFrame.Angles(0, index / 6 * math.pi * 2, 0)
				local height = (index % 3) * 4
				island(turn * Vector3.new(0, height, 95), 34)
				tree(turn * Vector3.new(8, height, 100), 8)
				-- Мост поднимается от центрального острова к дальнему.
				local from, to = turn * Vector3.new(0, -0.5, 28), turn * Vector3.new(0, height - 0.5, 80)
				part(Vector3.new(7, 1, (to - from).Magnitude + 1), CFrame.lookAt((from + to) / 2, to), "#B98B57", M.WoodPlanks)
			end
		end,
	},
} :: { [string]: { Title: string, Build: () -> () } }

function Map.teleportToSpawn(player: Player)
	local pads = {}
	for _, item in mapFolder:GetChildren() do
		if item:IsA("SpawnLocation") then
			table.insert(pads, item)
		end
	end
	local character = player.Character
	if character and #pads > 0 then
		local pad = pads[math.random(#pads)]
		local offset = Vector3.new(math.random(-3, 3), 5, math.random(-3, 3))
		character:PivotTo(CFrame.new(pad.Position + offset))
	end
end

function Map.load(name: string)
	local map = Map.List[name]
	assert(map, "Нет карты " .. name)
	mapFolder:ClearAllChildren()
	map.Build()
	Map.Current = name
	for _, player in Players:GetPlayers() do
		Map.teleportToSpawn(player)
	end
end

return Map
