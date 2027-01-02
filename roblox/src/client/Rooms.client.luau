--!strict
-- Бэкрумс на устройстве: строит комнаты вокруг камеры и убирает далёкие. Где что стоит, решает src/shared/Rooms по числу карты,
-- поэтому у всех одно и то же, а сервер ничего не присылает (для своих расчётов он держит те же стены: live/rooms.luau).
-- Части готовые, из моделей Creator Store: сервер приводит их к размеру и кладёт в ReplicatedStorage.RoomsKit, здесь они копируются.
-- Настоящий свет есть только у ближних ламп: сотню источников телефон не потянет.
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local Land = require(ReplicatedStorage:WaitForChild("Land")) :: any
local Rooms = require(ReplicatedStorage:WaitForChild("Rooms")) :: any

local SIDE, FLOOR, HEIGHT, CELL = Rooms.SIDE, Rooms.FLOOR, Rooms.HEIGHT, Rooms.CELL
local AROUND = 2.85 -- радиус построенного в кусках: чуть дальше, чем видно сквозь дымку
local LIGHTS, REACH = 12, 105 -- сколько источников света и как далеко от камеры
local WARM, GREY = Color3.fromRGB(254, 255, 228), Color3.fromRGB(120, 116, 98)
local LOOK: { [string]: { any } } = { -- вариант материала, материал, цвет; обои надевает dress
	wall = { "", Enum.Material.Plaster, Color3.fromRGB(215, 211, 162) },
	trim = { "", Enum.Material.SmoothPlastic, Color3.fromRGB(150, 132, 78) },
	carpet = { "", Enum.Material.Carpet, Color3.fromRGB(156, 147, 88) },
	ceiling = { "", Enum.Material.Plaster, Color3.fromRGB(186, 178, 142) },
	roof = { "", Enum.Material.SmoothPlastic, Color3.new() },
}
-- Набор частей: Skins (обои), Pillars, Niches, Floor, Ceiling, Wall, Ground, Roof (вещи). Пока он не приехал, стены простые
local kit: Instance? = nil
local shelves: { [string]: { Instance } } = {}
local function load(found: Instance)
	table.clear(shelves)
	for _, shelf in found:GetChildren() do
		local list = {}
		for _, item in shelf:GetChildren() do
			for _ = 1, (item:GetAttribute("Weight") or 1) :: any do -- частые вещи стоят в списке несколько раз
				table.insert(list, item)
			end
		end
		table.sort(list, function(a, b)
			return a.Name < b.Name
		end)
		shelves[shelf.Name] = list
	end
	kit = found
end
local function choose(shelf: string, luck: number): Instance?
	local list = shelves[shelf]
	return if list and #list > 0 then list[1 + math.min(luck * #list // 1, #list - 1)] else nil
end
local WIDE = { Enum.NormalId.Front, Enum.NormalId.Back }
local DEEP = { Enum.NormalId.Left, Enum.NormalId.Right }
type Lamp = { part: BasePart, state: string, lit: boolean, wait: number }
type Chunk = { model: Model, lamps: { Lamp }, at: Vector3 }
-- Цвет лампы с учётом ползунка яркости
local function tint(lit: boolean): (Enum.Material, Color3)
	local glow = math.min(Land.glow(), 1)
	if not lit or glow < 0.02 then
		return Enum.Material.SmoothPlastic, GREY
	end
	return Enum.Material.Neon, GREY:Lerp(WARM, glow)
end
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
local function dress(part: Part, source: Instance?, faces: { Enum.NormalId }, dirty: boolean)
	if not source then
		return
	end
	local look = source :: Part
	part.Material, part.MaterialVariant, part.Color = look.Material, look.MaterialVariant, look.Color
	for _, item in look:GetChildren() do
		for _, face in if item.Name ~= "Dirt" or dirty then faces else {} :: { Enum.NormalId } do
			local copy = item:Clone() :: Texture
			copy.Face = face
			copy.Parent = part
		end
	end
end
local function put(source: Instance?, at: CFrame, parent: Instance): boolean
	if not source then
		return false
	end
	local copy = source:Clone() :: Model
	copy:PivotTo(at)
	copy.Parent = parent
	return true
end
local function build(key: Vector3, seed: number)
	local blocks, lamps, props = Rooms.chunk(key.X, key.Z, seed)
	local model = Instance.new("Model")
	model.Name = `{key.X} {key.Z}`
	-- Кусок держит клетки от -0.5 до COUNT - 0.5
	local at = Vector3.new((key.X + 0.5) * SIDE - CELL / 2, 0, (key.Z + 0.5) * SIDE - CELL / 2)
	local carpet = make("carpet", Vector3.new(SIDE, 1, SIDE), at + Vector3.new(0, FLOOR - 0.5, 0), model)
	local ceiling = make("ceiling", Vector3.new(SIDE, 1, SIDE), at + Vector3.new(0, FLOOR + HEIGHT + 0.5, 0), model)
	dress(carpet, choose("Floor", 0), {}, false)
	dress(ceiling, choose("Ceiling", 0), { Enum.NormalId.Bottom }, false)
	for _, block in blocks do
		local flat = block.size.X > block.size.Z -- тянется вдоль X
		local low = block.at - Vector3.new(0, block.size.Y / 2, 0)
		if block.kind == "pillar" and put(choose("Pillars", block.luck), CFrame.new(low), model)
			or block.kind == "niche" and put(choose("Niches", block.luck), CFrame.new(low) * CFrame.Angles(0, if flat then 0 else math.pi / 2, 0), model) then
			continue
		end
		local skins = shelves.Skins
		local source = skins and skins[block.skin]
		local part = make(if block.kind == "trim" then "trim" else "wall", block.size, block.at, model)
		if block.kind == "trim" then
			part.Color = (source and source:GetAttribute("Trim") or part.Color) :: any
		else
			dress(part, source, if block.size.X == block.size.Z or Rooms.kane(seed) then { WIDE[1], WIDE[2], DEEP[1], DEEP[2] } elseif flat then WIDE else DEEP, block.luck < 0.14)
		end
	end
	for _, prop in props do
		local source = choose(if prop.kind == "wall" then "Wall" elseif prop.kind == "floor" then "Ground" else "Roof", prop.luck)
		if source then -- лицом от стены, вплотную к ней
			local deep = (source:GetAttribute("Deep") :: any or 0) / 2
			local lift = if prop.kind == "roof" then -(source:GetAttribute("Tall") :: any or 0) else source:GetAttribute("Lift") :: any or 0
			local out = if prop.kind == "wall" then prop.way * deep else Vector3.zero
			put(source, CFrame.lookAlong(prop.at + out + Vector3.new(0, lift, 0), prop.way), model)
		end
	end
	-- Крыша над тёмными клетками, выше потолка: не пускает туда общий свет, поэтому темно там с любого расстояния
	-- Толстая: сквозь тонкую свет с её верха просачивался на верх стен
	for i = 0, Rooms.COUNT - 1 do
		local from: number? = nil
		for k = 0, Rooms.COUNT do
			local x, z = key.X * Rooms.COUNT + i, key.Z * Rooms.COUNT + k
			if k < Rooms.COUNT and Rooms.dark(x * CELL, z * CELL, seed) > 0.5 then
				from = from or z
			elseif from then
				local roof = make("roof", Vector3.new(CELL, 24, (z - from) * CELL), Vector3.new(x * CELL, FLOOR + HEIGHT + 13, (from + z - 1) / 2 * CELL), model)
				roof.CastShadow, roof.CanCollide, roof.CanQuery, roof.CanTouch = true, false, false, false
				from = nil
			end
		end
	end
	local list: { Lamp } = {}
	for _, lamp in lamps do
		local part = Instance.new("Part") :: BasePart
		part.Name, part.Anchored, part.Locked, part.CastShadow = "lamp", true, true, false
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Size, part.Position = Vector3.new(5, 0.2, 10.6), lamp.at
		local lit = lamp.state ~= "off"
		part.Material, part.Color = tint(lit)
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
local function pictures(): string -- загрузились ли обои и потолок
	local text, seen = "", {}
	for _, name in { "Skins", "Ceiling" } do
		for _, item in shelves[name] or {} :: { Instance } do
			for _, image in item:GetChildren() do
				local id = (image :: Texture).Texture
				if not seen[id] then
					seen[id] = true
					text ..= ContentProvider:GetAssetFetchStatus(id).Name:sub(1, 4) .. " "
				end
			end
		end
	end
	return text
end
local looked, count, missing, total, said = 0, 0, 0, 0, 0
local near: { Lamp } = {}
workspace:GetAttributeChangedSignal("KaneLight"):Connect(function()
	for _, chunk in chunks do
		for _, lamp in chunk.lamps do
			lamp.part.Material, lamp.part.Color = tint(lamp.lit)
		end
	end
end)
RunService:BindToRenderStep("Rooms", Enum.RenderPriority.Camera.Value + 4, function(delta: number)
	local seed = Land.rooms()
	local found = ReplicatedStorage:FindFirstChild("RoomsKit")
	if found and found ~= kit and #found:GetDescendants() < (found:GetAttribute("Ready") or math.huge) :: any then
		found = nil -- ещё не весь приехал
	end
	local ready = Land.ready()
	if seed ~= current or found ~= kit then
		clear()
		current = seed
		kit = nil
		table.clear(shelves)
		if found then
			load(found)
		end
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
		if ready then -- готовая карта уже стоит в мире, здесь только свет её ламп
			missing = 0
			break
		end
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
		local map = ready and workspace:FindFirstChild("ReadyMap")
		local lamps = map and map:FindFirstChild("Lamps")
		for _, part in if lamps then lamps:GetChildren() else {} :: { Instance } do
			if part:IsA("BasePart") and (part.Position - eye).Magnitude < REACH then
				table.insert(near, { part = part, state = "on", lit = true, wait = 0 })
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
				lamp.part.Material, lamp.part.Color = tint(lamp.lit)
			end
		end
		local bulb = bulbs[index]
		if bulb then
			local at = lamp.part.Position
			bulb.part.Position = at - Vector3.new(0, 3.5, 0)
			local shades = index <= (Gait.shade or 0) -- тени бросают только ближние: src/client/Shaders
			if bulb.light.Shadows ~= shades then
				bulb.light.Shadows = shades
			end
			bulb.light.Brightness = if lamp.lit then (if workspace:GetAttribute("ShadersOn") then 1.35 else 0.85) * Land.glow() * math.clamp((REACH - (at - eye).Magnitude) / 35, 0, 1) else 0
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
	local goal = if ready then 0 else Rooms.dark(eye.X, eye.Z, seed)
	Gait.gloom = (Gait.gloom or 0) + math.clamp(goal - (Gait.gloom or 0), -delta * 0.8, delta * 0.8)
	if os.clock() - said < 0.25 then
		return
	end
	said = os.clock()
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	Gait.rooms = `кусков {count}, ждёт {missing}, деталей {total}, светит {shining}, темнота {math.round(Gait.gloom * 100)}%, яркость {Land.glow()}, свет {Lighting.Ambient} / {Lighting.OutdoorAmbient}, дымка от {math.round(Lighting.FogStart)}, место {if ready then `готовая {ready} {workspace:GetAttribute("ReadyState")}` else Rooms.place(math.round(eye.X / CELL), math.round(eye.Z / CELL), seed)}, дымка {math.round(Lighting.FogEnd)}, серверных {workspace:FindFirstChild("RoomsServer") and #(workspace:FindFirstChild("RoomsServer") :: Instance):GetDescendants() or "нет"}, набор {kit ~= nil}, картинки {pictures()}, над полом {root and math.round((root.Position.Y - FLOOR) * 10) / 10}`
end)
