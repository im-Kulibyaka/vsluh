-- Высокая трава вокруг камеры. Заготовки пучков кладёт сервер (live/tufts.luau) в ReplicatedStorage.GrassTufts.
-- Пучок всегда растёт на одном и том же месте; к краю круга трава плавно уходит в землю, поэтому не выскакивает.
-- Если устройство не справляется, круг сам становится меньше.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any -- показания для Report

local CELL, WIDEST, NARROWEST = 4, 56, 28
local PLACE = 40 -- сколько мест проверять за кадр
type Tuft = { part: BasePart, base: CFrame, offset: CFrame, at: Vector3, tall: number, phase: number }

local radius = WIDEST
local kinds: { BasePart } = {}
-- Ключ - Vector3: в отличие от Vector2 одинаковые векторы в таблице считаются одним ключом
local cells: { [Vector3]: Tuft | false } = {}
local list: { Tuft } = {}
local spare: { [BasePart]: { BasePart } } = {}
local source: { [BasePart]: BasePart } = {}
local queue: { Vector3 } = {}
local center: Vector3? = nil
local holder = Instance.new("Folder")
holder.Name = "HighGrass"
holder.Parent = workspace

local AWAY = CFrame.new(0, -5000, 0)
local function drop(key: Vector3)
	local tuft = cells[key]
	cells[key] = nil
	if tuft then
		table.remove(list, table.find(list, tuft))
		tuft.part.CFrame = AWAY
		table.insert(spare[source[tuft.part]], tuft.part)
	end
end
local function reset()
	for _, part in holder:GetChildren() do
		part:Destroy()
	end
	table.clear(cells)
	table.clear(list)
	table.clear(spare)
	table.clear(source)
	table.clear(kinds)
	table.clear(queue)
	center = nil
end

local ground = RaycastParams.new()
ground.FilterType, ground.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain }
local solid = RaycastParams.new()
solid.FilterDescendantsInstances = { workspace.Terrain, holder }
local function plant(key: Vector3, high: number)
	local random = Random.new(key.X * 7919 + key.Z * 104729)
	local x = (key.X + random:NextNumber(0.1, 0.9)) * CELL
	local z = (key.Z + random:NextNumber(0.1, 0.9)) * CELL
	local hit = workspace:Raycast(Vector3.new(x, high, z), Vector3.new(0, -700, 0), ground)
	if not hit or hit.Material ~= Enum.Material.Grass or hit.Normal.Y < 0.6 then
		cells[key] = false
		return
	end
	-- На постройках и внутри них травы нет
	local cover = workspace:Raycast(hit.Position + Vector3.new(0, 9, 0), Vector3.new(0, -9.5, 0), solid)
	if cover and cover.Instance.Anchored and cover.Instance.Transparency < 0.9 then
		cells[key] = false
		return
	end
	local kind = kinds[random:NextInteger(1, #kinds)]
	local part = table.remove(spare[kind])
	if not part then
		local new = kind:Clone()
		source[new], new.Parent = kind, holder
		part = new
	end
	local up = hit.Normal:Lerp(Vector3.yAxis, 0.4).Unit
	local turn = random:NextNumber(0, math.pi * 2)
	local tuft: Tuft = {
		part = part :: BasePart, offset = kind:GetAttribute("Offset"), tall = kind:GetAttribute("Tall") or 7, at = hit.Position,
		base = CFrame.fromMatrix(hit.Position, up:Cross(Vector3.zAxis).Unit, up) * CFrame.Angles(0, turn, 0), phase = random:NextNumber(0, 6),
	}
	cells[key] = tuft
	table.insert(list, tuft)
end

local function around(middle: Vector3)
	local reach = math.ceil(radius / CELL)
	for key in table.clone(cells) :: any do
		if (key - middle).Magnitude > reach + 1 then
			drop(key)
		end
	end
	table.clear(queue)
	for x = -reach, reach do
		for z = -reach, reach do
			local key = middle + Vector3.new(x, 0, z)
			if x * x + z * z <= reach * reach and cells[key] == nil then
				table.insert(queue, key)
			end
		end
	end
	table.sort(queue, function(a, b) -- ближние в конце, берём с конца
		return (a - middle).Magnitude > (b - middle).Magnitude
	end)
end

local turnOf, frame, judged = 0, 1 / 60, os.clock()
RunService.RenderStepped:Connect(function(delta)
	frame += (delta - frame) * 0.03
	local camera = workspace.CurrentCamera
	local folder = ReplicatedStorage:FindFirstChild("GrassTufts")
	if not camera or not folder then
		if #kinds > 0 then
			reset()
		end
		return
	end
	if #kinds == 0 or kinds[1].Parent ~= folder then
		reset()
		for _, item in folder:GetChildren() do
			if item:IsA("BasePart") and item:GetAttribute("Offset") then
				table.insert(kinds, item)
				spare[item] = {}
			end
		end
		if #kinds == 0 then
			return
		end
	end
	if os.clock() - judged > 4 then
		judged = os.clock()
		local new = if frame > 1 / 38 then math.max(radius - 7, NARROWEST) elseif frame < 1 / 55 then math.min(radius + 3.5, WIDEST) else radius
		if new ~= radius then
			radius, center = new, nil
		end
	end
	local focus = camera.Focus.Position
	local middle = Vector3.new(focus.X // CELL, 0, focus.Z // CELL)
	if middle ~= center then
		center = middle
		around(middle)
	end
	for _ = 1, math.min(PLACE, #queue) do
		plant(table.remove(queue) :: Vector3, focus.Y + 350)
	end
	-- Ветер и край круга: за кадр треть пучков
	turnOf = (turnOf + 1) % 3
	local parts, places, now = {}, {}, os.clock()
	for index = 1 + turnOf, #list, 3 do
		local tuft = list[index]
		local away = ((tuft.at - focus) * Vector3.new(1, 0, 1)).Magnitude / radius
		local sink = math.clamp((away - 0.7) / 0.3, 0, 1)
		local wave = math.sin(now * 1.5 + tuft.at.X * 0.07 + tuft.at.Z * 0.05) * 0.05 + math.sin(now * 3.7 + tuft.phase) * 0.02
		table.insert(parts, tuft.part)
		table.insert(places, CFrame.new(0, -sink * sink * (3 - 2 * sink) * (tuft.tall + 0.5), 0) * CFrame.new(tuft.at) * CFrame.Angles(wave * 0.5, 0, -wave) * tuft.base.Rotation * tuft.offset)
	end
	workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	Gait.grass = `пучков {#list} круг {radius // 1} ждут {#queue}`
end)
