--!strict
-- Бэкрумс на устройстве: строит комнаты вокруг камеры и убирает далёкие. Где что стоит, решает src/shared/Rooms по числу карты,
-- поэтому у всех одно и то же, а сервер ничего не присылает (для своих расчётов он держит те же стены: live/rooms.luau).
-- Настоящий свет есть только у ближних ламп: сотню источников телефон не потянет.
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local Land = require(ReplicatedStorage:WaitForChild("Land")) :: any
local Rooms = require(ReplicatedStorage:WaitForChild("Rooms")) :: any

local SIDE, FLOOR, HEIGHT, CELL = Rooms.SIDE, Rooms.FLOOR, Rooms.HEIGHT, Rooms.CELL
local AROUND = 2.85 -- радиус построенного в кусках: чуть дальше, чем видно сквозь дымку
local LIGHTS, REACH = 12, 105 -- сколько источников света и как далеко от камеры
local WARM, GREY = Color3.fromRGB(255, 249, 224), Color3.fromRGB(120, 116, 98)
local LOOK: { [string]: { any } } = { -- материал из файла игры (MaterialService), основа, оттенок
	wall = { "RoomWall", Enum.Material.Plaster, Color3.fromRGB(255, 238, 190) },
	trim = { "", Enum.Material.SmoothPlastic, Color3.fromRGB(150, 132, 78) },
	carpet = { "RoomCarpet", Enum.Material.Carpet, Color3.fromRGB(255, 240, 205) },
	ceiling = { "RoomCeiling", Enum.Material.Plaster, Color3.fromRGB(232, 220, 178) },
}
type Lamp = { part: BasePart, state: string, lit: boolean, wait: number }
type Chunk = { model: Model, lamps: { Lamp }, at: Vector3 }
local chunks: { [Vector3]: Chunk } = {}
local home: Folder? = nil
local current: number? = nil

local function make(kind: string, size: Vector3, at: Vector3, parent: Instance): Part
	local look = LOOK[kind]
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Locked, part.CastShadow = kind, true, true, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Material, part.MaterialVariant, part.Color = look[2], look[1], look[3]
	part.Size, part.Position = size, at
	if kind == "trim" then
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	end
	part.Parent = parent
	return part
end
local function build(key: Vector3, seed: number)
	local blocks, lamps = Rooms.chunk(key.X, key.Z, seed)
	local model = Instance.new("Model")
	model.Name = `{key.X} {key.Z}`
	-- Кусок держит клетки от -0.5 до COUNT - 0.5
	local at = Vector3.new((key.X + 0.5) * SIDE - CELL / 2, 0, (key.Z + 0.5) * SIDE - CELL / 2)
	make("carpet", Vector3.new(SIDE, 1, SIDE), at + Vector3.new(0, FLOOR - 0.5, 0), model)
	make("ceiling", Vector3.new(SIDE, 1, SIDE), at + Vector3.new(0, FLOOR + HEIGHT + 0.5, 0), model)
	for _, block in blocks do
		make(block.kind, block.size, block.at, model)
	end
	local list: { Lamp } = {}
	for _, lamp in lamps do
		local part = Instance.new("Part") :: BasePart
		part.Name, part.Anchored, part.Locked, part.CastShadow = "lamp", true, true, false
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Size, part.Position = Vector3.new(4.3, 0.3, 8.6), lamp.at
		local lit = lamp.state ~= "off"
		part.Material, part.Color = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic, if lit then WARM else GREY
		part.Parent = model
		table.insert(list, { part = part, state = lamp.state, lit = lit, wait = 0 })
	end
	model.Parent = home
	chunks[key] = { model = model, lamps = list, at = at }
end

-- Источники света переходят от лампы к лампе
local bulbs: { { part: Part, light: PointLight } } = {}
-- За построенным: стены цвета дымки, чтобы в щель между полом и потолком не светило небо
local veil: { Part } = {}
local function furnish(parent: Instance)
	table.clear(bulbs)
	table.clear(veil)
	for _ = 1, LIGHTS do
		local part = Instance.new("Part")
		part.Name, part.Anchored, part.Transparency, part.Size = "bulb", true, 1, Vector3.one * 0.2
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		local light = Instance.new("PointLight")
		light.Range, light.Color, light.Brightness, light.Shadows = 34, WARM, 0, false
		light.Parent, part.Parent = part, parent
		table.insert(bulbs, { part = part, light = light })
	end
	for index = 1, 4 do
		local part = Instance.new("Part")
		part.Name, part.Anchored, part.CastShadow = "veil", true, false
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Material = Enum.Material.SmoothPlastic
		part.Size = if index <= 2 then Vector3.new(2, HEIGHT + 8, 720) else Vector3.new(720, HEIGHT + 8, 2)
		part.Parent = parent
		table.insert(veil, part)
	end
end
local SIDES = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }

local function clear()
	if home then
		home:Destroy()
	end
	home = nil
	table.clear(chunks)
	Gait.gloom, Gait.rooms = 0, nil
end
local function gap(key: Vector3, eye: Vector3): number -- в кусках, до середины
	return Vector2.new((key.X + 0.5) * SIDE - CELL / 2 - eye.X, (key.Z + 0.5) * SIDE - CELL / 2 - eye.Z).Magnitude / SIDE
end
local function pictures(): string -- загрузились ли обои, ковёр и потолок
	local text = ""
	for name, id in { RoomWall = 9717554258, RoomCarpet = 120656604575603, RoomCeiling = 70876728424057 } do -- сам ColorMap скриптам не виден
		text ..= `{if MaterialService:FindFirstChild(name, true) then "" else "нет материала "}{ContentProvider:GetAssetFetchStatus(`rbxassetid://{id}`).Name} `
	end
	return text
end
local looked, count, missing, total, said = 0, 0, 0, 0, 0
local near: { Lamp } = {}
RunService:BindToRenderStep("Rooms", Enum.RenderPriority.Camera.Value + 4, function(delta: number)
	local seed = Land.rooms()
	if seed ~= current then
		clear()
		current = seed
	end
	if not seed then
		return
	end
	if not home then
		local folder = Instance.new("Folder")
		folder.Name = "Rooms"
		folder.Parent = workspace
		home = folder
		furnish(folder)
	end
	local camera = workspace.CurrentCamera :: Camera
	local eye = camera.CFrame.Position
	-- Ближний недостроенный кусок; первые - сразу, чтобы никто не оказался в пустоте
	local cx, cz = (eye.X + CELL / 2) // SIDE, (eye.Z + CELL / 2) // SIDE
	local clock = os.clock()
	repeat
		local best: Vector3?, least = nil, AROUND
		missing = 0
		for x = -3, 3 do
			for z = -3, 3 do
				local key = Vector3.new(cx + x, 0, cz + z)
				if not chunks[key] then
					local far = gap(key, eye)
					missing += if far < AROUND then 1 else 0
					if far < least then
						best, least = key, far
					end
				end
			end
		end
		if best then
			build(best, seed)
		end
	until not best or os.clock() - clock > (if least < 1 then 0.02 else 0.003)

	if os.clock() - looked > 0.25 then
		looked = os.clock()
		count, total = 0, if home then #home:GetDescendants() else 0
		table.clear(near)
		for key, chunk in chunks do
			if gap(key, eye) > AROUND + 0.5 then
				chunk.model:Destroy()
				chunks[key] = nil
			else
				count += 1
				for _, lamp in chunk.lamps do
					if lamp.state ~= "off" and (lamp.part.Position - eye).Magnitude < REACH then
						table.insert(near, lamp)
					end
				end
			end
		end
		table.sort(near, function(a, b)
			return (a.part.Position - eye).Magnitude < (b.part.Position - eye).Magnitude
		end)
	end
	local shining = 0
	for index, lamp in near do
		if lamp.state == "blink" then -- неровно мигает: то долго горит, то гаснет на мгновение
			lamp.wait -= delta
			if lamp.wait <= 0 then
				lamp.lit = not lamp.lit
				lamp.wait = if lamp.lit then math.random(4, 30) / 10 else math.random(10, 60) / 100
				lamp.part.Material, lamp.part.Color = if lamp.lit then Enum.Material.Neon else Enum.Material.SmoothPlastic, if lamp.lit then WARM else GREY
			end
		end
		local bulb = bulbs[index]
		if bulb then
			local at = lamp.part.Position
			bulb.part.Position = at - Vector3.new(0, 3.5, 0)
			bulb.light.Brightness = if lamp.lit then 0.85 * math.clamp((REACH - (at - eye).Magnitude) / 35, 0, 1) else 0
			shining += if lamp.lit then 1 else 0
		end
	end
	for index = #near + 1, LIGHTS do
		bulbs[index].light.Brightness = 0
	end
	local center = Vector3.new((cx + 0.5) * SIDE - CELL / 2, FLOOR + HEIGHT / 2, (cz + 0.5) * SIDE - CELL / 2)
	for index, part in veil do
		part.Position, part.Color = center + SIDES[index] * 345, Lighting.FogColor
	end
	local goal = Rooms.dark(eye.X, eye.Z, seed)
	Gait.gloom = (Gait.gloom or 0) + math.clamp(goal - (Gait.gloom or 0), -delta * 0.8, delta * 0.8)
	if os.clock() - said < 0.25 then
		return
	end
	said = os.clock()
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	Gait.rooms = `кусков {count}, ждёт {missing}, деталей {total}, светит {shining}, темнота {math.round(Gait.gloom * 100)}%, место {Rooms.place(math.round(eye.X / CELL), math.round(eye.Z / CELL), seed)}, дымка {math.round(Lighting.FogEnd)}, серверных {workspace:FindFirstChild("RoomsServer") and #(workspace:FindFirstChild("RoomsServer") :: Instance):GetDescendants() or "нет"}, картинки {pictures()}, над полом {root and math.round((root.Position.Y - FLOOR) * 10) / 10}`
end)
