--!strict
-- Лес вокруг игрока. Места деревьев, кустов и камней считаются по номеру клетки, поэтому у всех они одинаковые,
-- а на телефоне одновременно стоит только то, что рядом. Заготовки готовит live/woods.luau.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Land = require(ReplicatedStorage:WaitForChild("Land")) :: any
local Report = require(script.Parent:WaitForChild("Gait")) :: any

-- step: сторона клетки (в ней не больше одного предмета), far: как далеко видно.
-- Дальше near остаётся часть деревьев (sparse из 100): листва - самое тяжёлое для телефона.
-- Настоящие числа приходят с заготовками (атрибут Layers, live/woods.luau), здесь запасные.
local LAYERS = {
	{ step = 22, far = 620, near = 260, sparse = 16, seed = 11, trees = true },
	{ step = 9, far = 105, near = 70, sparse = 45, seed = 29, trees = false },
}
local BUDGET = 0.003 -- секунд на расстановку в одном кадре
type Item = { model: Model?, at: Vector3, tree: boolean, solid: boolean? }
local active: { { [Vector3]: Item } } = { {}, {} }
local queue: { { layer: number, cell: Vector3, far: number } } = {}
local folder = Instance.new("Folder")
folder.Name = "Woods"
folder.Parent = workspace
local kit: Instance? = nil
local total = 0
local quality = 1 -- множитель дальности: телефон не успевает - лес ближе, успевает с запасом - дальше

-- Большие монстры в чаще застревали бы между стволами, поэтому для них деревья проходимы. Камни и холмы нет.
local me = Players.LocalPlayer
local function soften(model: Model)
	local ghost = me:GetAttribute("IsMonster") == true
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			if part.CanCollide and ghost then
				part.CanCollide = false
				part:SetAttribute("Solid", true)
			elseif not ghost and part:GetAttribute("Solid") then
				part.CanCollide = true
			end
		end
	end
end
me:GetAttributeChangedSignal("IsMonster"):Connect(function()
	for _, cells in active do
		for _, item in cells do
			if item.model and item.solid then
				soften(item.model)
			end
		end
	end
end)

local function choose(dice: Random, layer: number, x: number, z: number): (string?, number)
	local center = math.sqrt(x * x + z * z)
	if center < Land.CAVE + 12 and not (layer == 2 and center > 70 and z > -20) or math.abs(x) < 20 and z < 0 and z > -330 then
		return nil, 0 -- у пещеры и перед входом свободно
	end
	local high = Land.height(x, z)
	local slope = math.max(math.abs(Land.height(x + 4, z) - high), math.abs(Land.height(x, z + 4) - high)) / 4
	local thick, kind = Land.forest(x, z)
	local luck, sort = dice:NextNumber(), dice:NextNumber()
	if high < Land.WATER + 0.8 then
		return nil, high
	elseif layer == 1 then
		local stony = if high > 95 then 0.16 else 0.02
		if luck < stony then
			return "stone", high
		elseif slope > 0.95 or high > 190 then
			return nil, high
		elseif luck < stony + 0.3 + thick * 0.68 then
			return if sort < 0.2 then "young" elseif kind + (sort - 0.5) * 0.5 + (if high > 70 then 0.3 else 0) > 0 then "pine" else "leafy", high
		end
		return nil, high
	end
	if slope > 1.1 or high > 170 or luck > 0.55 + thick * 0.4 then
		return nil, high
	elseif thick < 0.35 then
		return if sort < 0.62 then "flower" elseif sort < 0.9 then "bush" else "fern", high
	end
	return if sort < 0.45 then "fern" elseif sort < 0.84 then "bush" elseif sort < 0.93 then "flower" elseif sort < 0.975 then "log" else "stone", high
end

local function plant(layer: number, cell: Vector3)
	local info = LAYERS[layer]
	local dice = Random.new((cell.X * 73856093 + cell.Z * 19349663 + info.seed * 83492791) % 2147483647)
	local x = (cell.X + 0.5 + dice:NextNumber(-0.36, 0.36)) * info.step
	local z = (cell.Z + 0.5 + dice:NextNumber(-0.36, 0.36)) * info.step
	local item: Item = { model = nil, at = Vector3.new(x, 0, z), tree = info.trees }
	active[layer][cell] = item
	if math.abs(x) > Land.HALF - 30 or math.abs(z) > Land.HALF - 30 then
		return
	end
	local kind, high = choose(dice, layer, x, z)
	local shelf = kind and (kit :: Instance):FindFirstChild(kind)
	local list = if shelf then shelf:GetChildren() else {}
	if #list == 0 then
		return
	end
	local source = list[dice:NextInteger(1, #list)] :: Model
	local model = source:Clone()
	local lean = if kind == "stone" then 0.25 else 0.035
	item.at = Vector3.new(x, high, z)
	model:PivotTo(CFrame.new(x, high - (source:GetAttribute("Sink") :: any or 0), z)
		* CFrame.Angles(dice:NextNumber(-lean, lean), dice:NextNumber(0, 2 * math.pi), dice:NextNumber(-lean, lean)))
	item.solid = kind ~= "stone"
	if item.solid then
		soften(model)
	end
	model.Parent = folder
	item.model = model
	total += 1
end
local function remove(layer: number, cell: Vector3)
	local item = active[layer][cell]
	active[layer][cell] = nil
	if item and item.model then
		item.model:Destroy()
		total -= 1
	end
end
local function reach(layer: number): number -- в густом тумане дальние деревья всё равно не видны
	return math.min(LAYERS[layer].far * quality, math.max(Lighting.FogEnd * 1.1, 120))
end
local function range(layer: number, cell: Vector3): number
	local info = LAYERS[layer]
	local far = reach(layer)
	return if (cell.X * 7919 + cell.Z * 104729) % 100 < info.sparse then far else math.min(far, info.near * quality)
end

local last: Vector3? = nil
local lastReach = 0
local function plan(eye: Vector3)
	table.clear(queue)
	for layer, info in LAYERS do
		local far = reach(layer) -- самое большее; у каждой клетки своя дальность
		local cells = active[layer]
		for cell in cells do
			local away = Vector2.new((cell.X + 0.5) * info.step - eye.X, (cell.Z + 0.5) * info.step - eye.Z).Magnitude
			if away > range(layer, cell) + info.step * 2 then
				remove(layer, cell)
			end
		end
		local wide = math.ceil(far / info.step)
		local cx, cz = eye.X // info.step, eye.Z // info.step
		for dx = -wide, wide do
			for dz = -wide, wide do
				local cell = Vector3.new(cx + dx, 0, cz + dz)
				if not cells[cell] then
					local away = Vector2.new((cell.X + 0.5) * info.step - eye.X, (cell.Z + 0.5) * info.step - eye.Z).Magnitude
					if away < range(layer, cell) then
						table.insert(queue, { layer = layer, cell = cell, far = away })
					end
				end
			end
		end
	end
	table.sort(queue, function(a, b)
		return a.far > b.far -- берём с конца: сначала ближние
	end)
end

-- Подкопанное дерево не висит в воздухе: прячем, пока под ним яма
local soil = RaycastParams.new()
soil.FilterType, soil.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain }
local function undermined(eye: Vector3)
	for _, cells in active do
		for _, item in cells do
			if item.model and (item.at - eye).Magnitude < 45 then
				local hit = workspace:Raycast(item.at + Vector3.new(0, 5, 0), Vector3.new(0, -11, 0), soil)
				local home = if hit then folder else nil
				if item.model.Parent ~= home then
					item.model.Parent = home
				end
			end
		end
	end
end

local function ready(found: Instance)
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
	for layer, cells in active do
		for cell in table.clone(cells) do
			remove(layer, cell)
		end
	end
	local text = found:GetAttribute("Layers")
	if type(text) == "string" then
		for layer, info in game:GetService("HttpService"):JSONDecode(text) do
			for name, value in info do
				(LAYERS[layer] :: any)[name] = value
			end
		end
	end
	quality = 1
	kit, last = found, nil
end
ReplicatedStorage.ChildAdded:Connect(function(item)
	if item.Name == "WoodsKit" then
		ready(item)
	end
end)
local first = ReplicatedStorage:FindFirstChild("WoodsKit")
if first then
	task.spawn(ready, first)
end

local checked = 0
local frame, judged = 1 / 60, 0
RunService.RenderStepped:Connect(function(delta)
	frame += (math.min(delta, 0.2) - frame) * 0.03
	if #queue > 0 then
		judged = os.clock() -- пока лес достраивается, скорость не показательна
	elseif os.clock() - judged > 4 then
		judged = os.clock()
		if frame > 1 / 36 then
			quality = math.max(quality - 0.12, 0.45)
		elseif frame < 1 / 52 then
			quality = math.min(quality + 0.06, 1)
		end
	end
end)
RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera or not kit then
		return
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local eye = camera.CFrame.Position
	if root and (root.Position - eye).Magnitude > 300 then
		eye = root.Position -- камера смотрит со стороны, а опора под ногами нужна у тела
	end
	local far = reach(1)
	if not last or (eye - last).Magnitude > 9 or math.abs(far - lastReach) > 25 then
		last, lastReach = eye, far
		plan(eye)
	end
	local began = os.clock()
	while #queue > 0 and os.clock() - began < BUDGET do
		local job = table.remove(queue) :: any
		if not active[job.layer][job.cell] then
			plant(job.layer, job.cell)
		end
	end
	if os.clock() - checked > 1.5 and workspace:GetAttribute("CaveReady") then
		checked = os.clock()
		undermined(if root then root.Position else eye)
	end
	Report.woods = `стоит {total}, ждёт {#queue}, видно на {math.round(far)}{if me:GetAttribute("IsMonster") then ", стволы проходимы" else ""}, качество {math.round(quality * 100)}`
end)
