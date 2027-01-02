--!strict
-- Лес на всю карту. Телефон один раз при входе сажает все деревья, кусты и камни, и дальше они стоят всегда:
-- ничего не загружается по пути. Места считаются по номеру клетки, поэтому у всех они одинаковые.
-- Рисовать все сразу телефон не успевает, поэтому то, что целиком скрыто туманом, лежит готовым вне мира, а у далёких
-- деревьев не показаны ветви и подлесок.
-- Заготовки готовит live/woods.luau.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local Land = require(ReplicatedStorage:WaitForChild("Land")) :: any
local Report = require(script.Parent:WaitForChild("Gait")) :: any

local BUDGET, HURRY = 0.0025, 0.01 -- секунд на посадку в одном кадре: обычно и рядом с игроком
type Item = { model: Model, at: Vector3, big: boolean, limbs: { BasePart }, dug: boolean? }
type Square = { items: { Item }, level: number }
local steps = Vector2.new(62, 42)
local kit: Instance? = nil
local shelves: { [string]: { Instance } } = {} -- заготовки по именам: у всех телефонов порядок одинаковый
local folder: Folder? = nil
local queue: { { layer: number, cell: Vector3, far: number } } = {}
local SIDE = 128
local squares: { [Vector3]: Square } = {} -- посаженное по квадратам; level: 0 не видно, 1 только большие деревья, 2 всё
local changes: { { at: Vector3, level: number, far: number } } = {}
local total, parts, began, took = 0, 0, 0, 0

local function choose(dice: Random, layer: number, x: number, z: number): (string?, number)
	if Land.valley() then
		return Land.sow(dice, layer, x, z)
	end
	local center = math.sqrt(x * x + z * z)
	local path = if layer == 1 then 46 else 20
	if center < Land.CAVE + (if layer == 1 then 26 else 14) and not (layer == 2 and center > 70 and z > -20) or math.abs(x) < path and z < 0 and z > -330 then
		return nil, 0 -- у пещеры и перед входом свободно
	end
	local high = Land.height(x, z)
	local slope = math.max(math.abs(Land.height(x + 4, z) - high), math.abs(Land.height(x, z + 4) - high)) / 4
	local thick, kind = Land.forest(x, z)
	local luck, sort = dice:NextNumber(), dice:NextNumber()
	if high < Land.WATER + 0.8 then
		return nil, high
	elseif layer == 1 then
		if slope > 0.8 or high > 200 then
			return if luck < 0.3 then "stone" else nil, high
		elseif luck < 0.4 + thick * 0.6 then
			return if kind + (sort - 0.5) * 0.5 + (if high > 70 then 0.3 else 0) > 0 then "pine" else "leafy", high
		end
		return nil, high
	end
	if slope > 1.1 or high > 180 or luck > 0.7 + thick * 0.3 then
		return nil, high
	elseif thick < 0.35 then
		return if sort < 0.4 then "bush" elseif sort < 0.7 then "flower" elseif sort < 0.85 then "low" else "fern", high
	end
	return if sort < 0.4 then "bush" elseif sort < 0.7 then "fern" elseif sort < 0.82 then "young" elseif sort < 0.92 then "low" elseif sort < 0.97 then "log" else "stone", high
end

local function show(item: Item, level: number)
	local full = level == 2
	for _, limb in item.limbs do
		limb.Parent = if full then item.model else nil
	end
	item.model.Parent = if not item.dug and (full or level == 1 and item.big) then folder else nil
end

local function plant(layer: number, cell: Vector3)
	local step = if layer == 1 then steps.X else steps.Y
	local dice, x, z = Land.seat(layer, cell.X, cell.Z, step)
	if math.abs(x) > Land.half() - 30 or math.abs(z) > Land.half() - 30 then
		return
	end
	local kind, high = choose(dice, layer, x, z)
	local list = if kind then shelves[kind] or {} else {}
	if #list == 0 then
		return
	end
	local source = list[dice:NextInteger(1, #list)] :: Model
	local model = source:Clone()
	local lean = if kind == "stone" then 0.25 elseif Land.valley() and layer == 1 then 0 else 0.03 -- по стволам лога лазает монстр: сервер считает их прямыми
	-- Толстый ствол на склоне сажаем глубже, чтобы нижний край не висел
	local tilt = if layer == 1 and kind ~= "stone" then math.max(math.abs(Land.height(x + 8, z) - Land.height(x - 8, z)), math.abs(Land.height(x, z + 8) - Land.height(x, z - 8))) / 2 else 0
	model:PivotTo(CFrame.new(x, high - tilt - (source:GetAttribute("Sink") :: any or 0), z)
		* CFrame.Angles(dice:NextNumber(-lean, lean), dice:NextNumber(0, 2 * math.pi), dice:NextNumber(-lean, lean)))
	local limbs = {}
	for _, part in model:GetChildren() do
		if part.Name == "Limb" then
			table.insert(limbs, part :: BasePart)
		end
	end
	total += 1
	parts += #model:GetChildren()
	local key = Vector3.new(x // SIDE, 0, z // SIDE)
	local square = squares[key] or { items = {}, level = 0 }
	squares[key] = square
	local item: Item = { model = model, at = Vector3.new(x, high, z), big = layer == 1, limbs = limbs }
	table.insert(square.items, item)
	show(item, square.level)
end

-- Подкопанное дерево не висит в воздухе: оно пропадает, пока под ним яма, и возвращается со сбросом карты
local soil = RaycastParams.new()
soil.FilterType, soil.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain }
local function undermined(eye: Vector3)
	local sx, sz = eye.X // SIDE, eye.Z // SIDE
	for dx = -1, 1 do
		for dz = -1, 1 do
			local square = squares[Vector3.new(sx + dx, 0, sz + dz)]
			for _, item in (if square then square.items else {}) :: { Item } do
				if (item.at - eye).Magnitude < 90 then
					local hit = workspace:Raycast(item.at + Vector3.new(0, 5, 0), Vector3.new(0, -13, 0), soil)
					if item.dug ~= (hit == nil) then
						item.dug = hit == nil
						show(item, square.level)
					end
				end
			end
		end
	end
end

-- Как далеко рисовать: все детали и только большие деревья. В тумане - с запасом на свет фонаря (Senses)
local function reach(eye: Vector3): (number, number)
	local limit = (kit and kit:GetAttribute("Reach") or Vector2.new(260, 900)) :: any
	local fog = workspace:GetAttribute("FogNear")
	if Land.fields() then
		return -math.huge, -math.huge -- на полях леса нет: он ждёт вне мира
	end
	local hidden = math.huge
	if Land.valley() then -- за чёрным туманом всё равно ничего не видно; 40 - ветви и запас. Камера владельца бывает далеко от тела
		local camera = workspace.CurrentCamera
		hidden = math.max(Lighting.FogEnd, 45) + 40 + (if camera then (camera.CFrame.Position - eye).Magnitude else 0)
		return math.min(limit.X, hidden), math.min(limit.Y, hidden)
	end
	local clearing = if type(fog) == "number" then fog + (70 + fog * 1.2) * Land.lamp(workspace:GetAttribute("LampClear")) else 0
	if clearing > 0 and (workspace:GetAttribute("FogAmount") or 0) :: any >= 1 and Lighting.FogEnd < clearing + 20 then
		hidden = clearing + 100
	end
	return math.min(limit.X, hidden), math.min(limit.Y, hidden)
end
local function look(eye: Vector3)
	table.clear(changes)
	local full, far = reach(eye)
	for key, square in squares do
		-- до ближнего края квадрата; чуть дальше, чтобы не переключать туда и обратно
		local dx = math.max(math.abs((key.X + 0.5) * SIDE - eye.X) - SIDE / 2, 0)
		local dz = math.max(math.abs((key.Z + 0.5) * SIDE - eye.Z) - SIDE / 2, 0)
		local away = math.sqrt(dx * dx + dz * dz)
		local level = if away < full + (if square.level == 2 then 30 else 0) then 2
			elseif away < far + (if square.level >= 1 then 30 else 0) then 1 else 0
		if level ~= square.level then
			table.insert(changes, { at = key, level = level, far = away })
		end
	end
	table.sort(changes, function(a, b)
		return a.far > b.far
	end)
end

local from = Vector3.zero -- откуда считали очередь
local function sort(eye: Vector3)
	from = eye
	for _, job in queue do
		local step = if job.layer == 1 then steps.X else steps.Y
		job.far = Vector2.new((job.cell.X + 0.5) * step - eye.X, (job.cell.Z + 0.5) * step - eye.Z).Magnitude
	end
	table.sort(queue, function(a, b)
		return a.far > b.far -- берём с конца: сначала ближние
	end)
end

local function start(found: Instance)
	while not found:GetAttribute("Ready") do
		task.wait(0.2)
	end
	local need = found:GetAttribute("Ready") :: any
	for _ = 1, 100 do -- заготовки могли ещё не все доехать
		local here = 0
		for _, shelf in found:GetChildren() do
			here += #shelf:GetChildren()
		end
		if here >= need then
			break
		end
		task.wait(0.1)
	end
	for _, shelf in found:GetChildren() do
		local list = shelf:GetChildren()
		table.sort(list, function(a, b)
			return a.Name < b.Name
		end)
		shelves[shelf.Name] = list
	end
	if folder then
		folder:Destroy()
	end
	local home = Instance.new("Folder")
	home.Name, home.Parent = "Woods", workspace
	folder, kit, steps = home, found, if Land.valley() then Land.STEPS else found:GetAttribute("Steps") :: any
	total, parts, took, began = 0, 0, 0, os.clock()
	table.clear(squares)
	table.clear(changes)
	table.clear(queue)
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local eye = if root then root.Position else Vector3.zero
	for layer = 1, 2 do
		local step = if layer == 1 then steps.X else steps.Y
		local wide = math.ceil(Land.half() / step)
		for x = -wide, wide - 1 do
			for z = -wide, wide - 1 do
				table.insert(queue, { layer = layer, cell = Vector3.new(x, 0, z), far = 0 })
			end
		end
	end
	sort(eye)
end
ReplicatedStorage.ChildAdded:Connect(function(item)
	if item.Name == "ForestKit" then
		start(item)
	end
end)
local first = ReplicatedStorage:FindFirstChild("ForestKit")
if first then
	task.spawn(start, first)
end

-- Карту сменили без перезапуска: у «Мглистого лога» лес свой
local planted = Land.valley()
workspace:GetAttributeChangedSignal("Map"):Connect(function()
	Land.refresh()
	if kit and Land.valley() ~= planted and not Land.fields() then
		start(kit)
	end
	planted = Land.valley()
end)

local checked, looked, shown = 0, 0, 0
RunService.Heartbeat:Connect(function()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if #queue > 0 and not Land.fields() then
		if root and (root.Position - from).Magnitude > 500 then
			sort(root.Position) -- игрока перенесли далеко: сначала сажаем там
		end
		local clock = os.clock()
		local limit = if queue[#queue].far < 700 then HURRY else BUDGET
		while #queue > 0 and os.clock() - clock < limit do
			local job = table.remove(queue) :: any
			plant(job.layer, job.cell)
		end
		if #queue == 0 then
			took = os.clock() - began
		end
	end
	local eye = if root then root.Position else Vector3.zero
	if os.clock() - looked > 0.3 then
		looked = os.clock()
		look(eye)
		shown = if folder then #folder:GetChildren() else 0
	end
	local clock = os.clock()
	while #changes > 0 and os.clock() - clock < 0.002 do
		local change = table.remove(changes) :: any
		local square = squares[change.at]
		square.level = change.level
		for _, item in square.items do
			show(item, change.level)
		end
	end
	Report.woods = `стоит {total} из {parts} деталей, на виду {shown}, ждёт {#queue}, посажен за {math.round(took)} с, память {math.round(Stats:GetTotalMemoryUsageMb())} МБ`
	if root and os.clock() - checked > 1.5 and (workspace:GetAttribute("CaveReady") or Land.valley()) then
		checked = os.clock()
		if Land.fields() then
			return
		end
		undermined(root.Position)
	end
end)
