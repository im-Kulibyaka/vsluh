-- Готовые карты бэкрумс из Creator Store (бесплатные, владелец взял их себе): ставятся целиком вместо бесконечных комнат,
-- когда workspace.Map = "rooms", а MapSeed = 1000 + номер карты (Land.ready). Скрипты, звуки и точки появления из них убраны.
-- Лампы складываются в workspace.ReadyMap.Lamps: свет от ближних зажигает телефон (src/client/Rooms).
-- shared.ReadySpot(x, z) - ближайшее место, где можно стоять внутри карты: для телепорта и мишеней.
local api = ...
local InsertService = game:GetService("InsertService")
local Rooms = require(game:GetService("ReplicatedStorage"):WaitForChild("Rooms"))
local Land = require(game:GetService("ReplicatedStorage"):WaitForChild("Land"))
-- floor, roof - верх пола и низ потолка; center - свободное место посередине, оно станет точкой появления
local MAPS = {
	{ id = 10581711055, name = "Nico's Nextbots", floor = 1, roof = 13, center = Vector3.new(256, 0, 357.33) },
	-- Kane Pixels - по сути шаблон без стен: залы с колоннами. ЗАДУМКА владельца: найти к нему готовые стены и генерировать
	-- из этого карты (пол, потолок и лампы отсюда, раскладка стен - как в src/shared/Rooms).
	{ id = 9964385474, name = "Kane Pixels", floor = 0.6, roof = 12.5, center = Vector3.new(476, 0, -285.6) },
	{ id = 8899142492, name = "Level 0 The Lobby", floor = 62.4, roof = 76.2, center = Vector3.new(141.07, 0, -122.67) },
}
workspace:SetAttribute("ReadyMaps", #MAPS)
local FLOOR, STEP = Rooms.FLOOR, 8

local function load(id)
	for attempt = 1, 4 do
		local ok, model = pcall(InsertService.LoadAsset, InsertService, id)
		if ok then
			return model
		end
		warn("[Готовая карта]", id, model)
		task.wait(attempt * 2)
	end
	return nil
end
local function prepare(raw, info)
	local map, lamps = Instance.new("Model"), Instance.new("Folder")
	map.Name, lamps.Name = "ReadyMap", "Lamps"
	for _, item in raw:GetChildren() do
		item.Parent = map
	end
	for _, item in map:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Sound") or item:IsA("JointInstance") or item:IsA("SpawnLocation") or item:IsA("Camera") then
			item:Destroy()
		end
	end
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored, part.Locked, part.CastShadow, part.CanTouch = true, true, false, false
			part.CanCollide = part.CanCollide or part.Name == "Ceiling"
			part.CanQuery = part.CanCollide
			if part:FindFirstChildWhichIsA("Light", true) then
				if part.Transparency >= 1 then
					part:ClearAllChildren()
				else
					part:ClearAllChildren()
					part.Name, part.Material, part.Color, part.Parent = "lamp", Enum.Material.Neon, Color3.fromRGB(254, 255, 228), lamps
				end
			end
		end
	end
	lamps.Parent = map
	map.WorldPivot = CFrame.new(info.center.X, info.floor, info.center.Z)
	map:ScaleTo(Rooms.HEIGHT / (info.roof - info.floor))
	map:PivotTo(CFrame.new(0, FLOOR, 0))
	return map
end

-- Где можно стоять: обход от точки появления по клеткам, между которыми нет стен
local spots = {}
local function survey(map)
	local rays, boxes = RaycastParams.new(), OverlapParams.new()
	rays.FilterType, rays.FilterDescendantsInstances, rays.RespectCanCollide = Enum.RaycastFilterType.Include, { map }, true
	boxes.FilterType, boxes.FilterDescendantsInstances, boxes.RespectCanCollide = Enum.RaycastFilterType.Include, { map }, true
	local up, seen, line, index = Vector3.new(0, FLOOR + 3, 0), { [Vector3.zero] = true }, { Vector3.zero }, 1
	while line[index] and index < 20000 do
		local cell = line[index]
		index += 1
		for _, way in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
			local other = cell + way
			if not seen[other] then
				local at = other * STEP + up
				if not workspace:Raycast(cell * STEP + up, way * STEP, rays) and #workspace:GetPartBoundsInBox(CFrame.new(at + Vector3.new(0, 1.5, 0)), Vector3.new(4, 7, 4), boxes) == 0 and workspace:Raycast(at, Vector3.new(0, -5, 0), rays) then
					seen[other] = true
					table.insert(line, other)
				end
			end
		end
		if index % 800 == 0 then
			task.wait()
		end
	end
	return line
end
local function spot(x, z)
	local best, least = Vector3.zero, math.huge
	for _, cell in spots do
		local far = (cell.X * STEP - x) ^ 2 + (cell.Z * STEP - z) ^ 2
		if far < least then
			best, least = cell, far
		end
	end
	return best.X * STEP, best.Z * STEP
end

local current, model = nil, nil
local function place()
	local number = Land.ready and Land.ready()
	if number == current then
		return
	end
	current = number
	if model then
		model:Destroy()
		model = nil
	end
	spots, shared.ReadySpot = {}, nil
	workspace:SetAttribute("ReadyState", nil)
	local info = number and MAPS[(number - 1) % #MAPS + 1]
	local raw = info and load(info.id)
	if number ~= current or not info then
		return
	elseif not raw then
		workspace:SetAttribute("ReadyState", "не загрузилась")
		return
	end
	local map = prepare(raw, info)
	map.Parent = workspace
	model = map
	task.wait(0.2)
	local found = survey(map)
	if number == current then
		spots, shared.ReadySpot = found, spot
		workspace:SetAttribute("ReadyState", `{info.name}, мест {#found}, ламп {#map.Lamps:GetChildren()}`)
	end
end
api.onStop(function()
	shared.ReadySpot = nil
	workspace:SetAttribute("ReadyState", nil)
	if model then
		model:Destroy()
	end
end)
api.spawn(function()
	while true do
		place()
		task.wait(0.3)
	end
end)
return "Готовые карты: " .. #MAPS
