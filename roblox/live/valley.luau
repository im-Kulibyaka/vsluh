-- «Мглистый лог»: вечная ночь, лес без дорог и один брошенный дом без света. Ни заданий, ни табло, ни вещей: только темнота и Мглец
-- (ум - live/mglets.luau). Дверь дома закрывается, но он может её выбить; через три минуты она снова на месте. Иногда ложится Мгла:
-- видно ещё хуже, а он смелее. Земля и места - Land.PLACES, лес - src/client/Woods, страх и звуки - src/client/Mglets, карты - maps.luau.
local api = ...
local Players, Lighting, Debris, RunService = game:GetService("Players"), game:GetService("Lighting"), game:GetService("Debris"), game:GetService("RunService")
local Land = require(game:GetService("ReplicatedStorage"):WaitForChild("Land"))
local random = Random.new()
local M = Enum.Material
local WOOD, DARKWOOD, ROT, RUST, IRON = Color3.fromRGB(74, 62, 50), Color3.fromRGB(46, 38, 31), Color3.fromRGB(58, 56, 48), Color3.fromRGB(78, 50, 38), Color3.fromRGB(44, 46, 48)
local DOOR_BACK = 180 -- через сколько секунд выбитая дверь снова цела

local world -- папка построек
local function block(size, frame, color, material, properties)
	local item = Instance.new("Part")
	item.Anchored, item.Size, item.CFrame, item.Color, item.Material = true, size, frame, color, material
	item.TopSurface, item.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for name, value in properties or {} do
		item[name] = value
	end
	item.Parent = item.Parent or world
	return item
end
local function aged(color, spread) -- доски все разные
	local k = 1 + random:NextNumber(-spread, spread)
	return Color3.new(math.clamp(color.R * k, 0, 1), math.clamp(color.G * k, 0, 1), math.clamp(color.B * k * random:NextNumber(0.94, 1.04), 0, 1))
end
local function noise(part, id, volume, pitch, far)
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Volume, sound.PlaybackSpeed = "rbxassetid://" .. id, volume, pitch * random:NextNumber(0.92, 1.08)
	sound.RollOffMode, sound.RollOffMinDistance, sound.RollOffMaxDistance, sound.Parent = Enum.RollOffMode.InverseTapered, 8, far, part
	sound:Play()
	Debris:AddItem(sound, 7)
end
-- Старая кровь: плоские круги внахлёст, по краю мелкие капли. frame - середина пятна, Y смотрит от поверхности; long - вытянуто по Z
local function stain(frame, wide, long, drops)
	local function round(x, z, size, lift)
		local k = random:NextNumber(0.75, 1.2)
		block(Vector3.new(0.02, size, size), frame * CFrame.new(x, 0.012 + lift * 0.004, z) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(58 * k, 7 * k, 7 * k), M.SmoothPlastic, { Name = "OldBlood", Shape = Enum.PartType.Cylinder, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Reflectance = 0.03 })
	end
	for index = 1, 9 do
		local turn, far = random:NextNumber(0, 6.28), random:NextNumber(0, 0.34)
		round(math.cos(turn) * far * wide, math.sin(turn) * far * long, wide * random:NextNumber(0.28, 0.55), index)
	end
	for _ = 1, drops do
		local turn, far = random:NextNumber(0, 6.28), random:NextNumber(0.45, 0.85)
		round(math.cos(turn) * far * wide, math.sin(turn) * far * long, wide * random:NextNumber(0.03, 0.12), 0)
	end
end
local function drip(frame, count, tall) -- потёки по стене: -Z смотрит от стены, вниз по -Y
	for _ = 1, count do
		local long, thin = tall * random:NextNumber(0.3, 1), random:NextNumber(0.08, 0.2)
		local x = random:NextNumber(-1, 1) * count * 0.17
		local k = random:NextNumber(0.75, 1.2)
		block(Vector3.new(thin, long, 0.02), frame * CFrame.new(x, -long / 2, -0.02), Color3.fromRGB(58 * k, 7 * k, 7 * k), M.SmoothPlastic, { Name = "OldBlood", CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Reflectance = 0.03 })
		block(Vector3.new(0.02, thin * 1.5, thin * 1.5), frame * CFrame.new(x, -long, -0.022) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(58 * k, 7 * k, 7 * k), M.SmoothPlastic, { Name = "OldBlood", Shape = Enum.PartType.Cylinder, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	end
end
-- Стена вдоль X из досок, с проёмами { середина, ширина, низ, верх }
local ROW = 1.15
local function wall(frame, long, tall, holes)
	for row = 0, math.ceil(tall / ROW) - 1 do
		local low, high = row * ROW, math.min((row + 1) * ROW, tall)
		local from, cuts = -long / 2, {}
		for _, hole in holes do
			if low >= hole[3] - 0.01 and high <= hole[4] + 0.01 then
				table.insert(cuts, hole)
			end
		end
		table.insert(cuts, { long / 2 + 1, 2, 0, 0 })
		for _, hole in cuts do
			local till = hole[1] - hole[2] / 2
			if till - from > 0.05 then
				block(Vector3.new(till - from, high - low - 0.03, 0.55 + random:NextNumber(0, 0.14)), frame * CFrame.new((from + till) / 2, (low + high) / 2, 0) * CFrame.Angles(random:NextNumber(-0.03, 0.03), 0, 0), aged(WOOD, 0.22), M.WoodPlanks)
			end
			from = hole[1] + hole[2] / 2
		end
	end
end

local home -- { at, size, windows, doors, door, print, visit }
-- Грязный след его руки: ладонь и четыре слишком длинных пальца с размазанными концами. frame - место на поверхности, -Z смотрит от неё
local prints = {} -- старые уступают место новым
local function handprint(frame)
	local model = Instance.new("Model")
	model.Name = "Handprint"
	local look = { Transparency = 0.28, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Parent = model }
	local function dab(x, y, size, lift) -- круглое пятно
		local k = random:NextNumber(0.8, 1.25)
		local part = block(Vector3.new(0.02, size, size), frame * CFrame.new(x, y, -0.012 - lift * 0.003) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(38 * k, 30 * k, 24 * k), M.SmoothPlastic, look)
		part.Shape = Enum.PartType.Cylinder
	end
	local function smear(x, y, turn, long, wide, lift) -- полоса от точки вверх с наклоном turn
		local k = random:NextNumber(0.8, 1.25)
		block(Vector3.new(wide, long, 0.02), frame * CFrame.new(x, y, -0.012 - lift * 0.003) * CFrame.Angles(0, 0, turn) * CFrame.new(0, long / 2, 0), Color3.fromRGB(38 * k, 30 * k, 24 * k), M.SmoothPlastic, look)
	end
	for index, info in { { 0, 0, 0.42 }, { -0.12, 0.1, 0.3 }, { 0.12, 0.1, 0.3 }, { 0.03, -0.14, 0.34 } } do
		dab(info[1], info[2], info[3], index)
	end
	for index, turn in { 0.36, 0.12, -0.12, -0.38, -1.15 } do -- последний - большой палец
		local long, bend = if index == 5 then 0.55 else random:NextNumber(1.1, 1.3), random:NextNumber(-0.1, 0.1)
		local x, y = -math.sin(turn) * 0.16, math.cos(turn) * 0.16
		for bone = 1, 3 do -- фаланги с просветами на суставах
			local part = long * (0.42 - bone * 0.045)
			smear(x, y, turn + bend * (bone - 1), part - 0.03, 0.125 - bone * 0.014, index + bone)
			x, y = x - math.sin(turn + bend * (bone - 1)) * part, y + math.cos(turn + bend * (bone - 1)) * part
		end
		dab(x, y, 0.13, index)
	end
	for _ = 1, 3 do -- рука съехала вниз
		smear(random:NextNumber(-0.2, 0.2), -0.1, math.pi + random:NextNumber(-0.06, 0.06), random:NextNumber(0.3, 0.8), random:NextNumber(0.03, 0.09), 0)
	end
	model.Parent = world
	table.insert(prints, model)
	local old = #prints > 4 and table.remove(prints, 1)
	if old then
		old:Destroy()
	end
end
-- Дверь: пять досок на петле. hit - удар снаружи, smash - вылетает внутрь, set - открыть или закрыть
local function door(frame)
	local item = { frame = frame, open = false, broken = false }
	local folder = Instance.new("Model")
	folder.Name, folder.Parent = "Door", world
	local hinge = frame * CFrame.new(-2.4, 0, 0)
	local planks, solid, prompt
	local function build()
		folder:ClearAllChildren()
		planks = {}
		solid = block(Vector3.new(4.8, 8.1, 0.4), frame * CFrame.new(0, 4.1, 0), DARKWOOD, M.Wood, { Name = "Block", Transparency = 1, Parent = folder })
		for index = 0, 4 do
			table.insert(planks, block(Vector3.new(0.93, 8.1, 0.28), frame * CFrame.new(-1.92 + index * 0.96, 4.1, 0), aged(RUST:Lerp(WOOD, 0.6), 0.2), M.WoodPlanks, { CanCollide = false, CanQuery = false, Parent = folder }))
		end
		for _, high in { 1.6, 6.7 } do
			table.insert(planks, block(Vector3.new(4.5, 0.55, 0.2), frame * CFrame.new(0, high, 0.24), aged(DARKWOOD, 0.1), M.Wood, { CanCollide = false, CanQuery = false, Parent = folder }))
		end
		table.insert(planks, block(Vector3.new(0.2, 0.9, 0.6), frame * CFrame.new(1.9, 4, 0), IRON, M.CorrodedMetal, { CanCollide = false, CanQuery = false, Parent = folder }))
		prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText, prompt.ActionText, prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Parent = "", "Открыть", 0.15, 9, false, solid
		prompt.Triggered:Connect(function(player)
			if not player:GetAttribute("IsMonster") then
				item.set(not item.open)
			end
		end)
		for _, part in folder:GetChildren() do
			part:SetAttribute("Seat", hinge:ToObjectSpace(part.CFrame))
		end
		item.open, item.broken = false, false
	end
	local turn, moving = 0, 0
	local function pose(angle, shove)
		turn = angle
		local at = hinge * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, shove or 0)
		for _, part in folder:GetChildren() do
			part.CFrame = at * part:GetAttribute("Seat")
		end
	end
	function item.set(open)
		if item.broken or item.open == open then
			return
		end
		item.open, prompt.ActionText = open, if open then "Закрыть" else "Открыть"
		moving += 1
		local mine, from, goal, began = moving, turn, if open then -1.75 else 0, os.clock()
		noise(solid, if random:NextNumber() < 0.5 then 9120839010 else 9120838740, 1.1, 0.8, 90)
		solid.CanCollide = false
		while mine == moving and not item.broken and folder.Parent do
			local part = math.min((os.clock() - began) / 0.55, 1)
			pose(from + (goal - from) * part * part * (3 - 2 * part))
			if part >= 1 then
				solid.CanCollide = true
				if not open then
					noise(solid, 9114141047, 0.9, 0.8, 80)
				end
				return
			end
			RunService.Heartbeat:Wait()
		end
	end
	function item.hit(power) -- дверь содрогается, летят щепки и пыль
		if item.broken then
			return
		end
		noise(solid, if random:NextNumber() < 0.5 then 9114140374 else 9126239755, 2.6, 0.62, 260)
		task.spawn(function()
			for index = 1, 7 do
				if item.broken or not folder.Parent then
					return
				end
				pose(turn, (if index % 2 == 0 then -0.05 else 0.3) * power * (1 - index / 8))
				task.wait(0.035)
			end
			pose(turn, 0)
		end)
		local x, y = random:NextNumber(-1.2, 1.2), random:NextNumber(2.4, 6) -- свежие борозды; останутся на ней, пока не выбьют
		for index = 0, 3 do
			local groove = block(Vector3.new(0.07, random:NextNumber(0.9, 2), 0.03), frame * CFrame.new(x + index * 0.24, y - index * 0.1, -0.15) * CFrame.Angles(0, 0, -0.3), Color3.fromRGB(18, 14, 11), M.Wood, { Name = "Groove", CanCollide = false, CanQuery = false, CastShadow = false })
			groove:SetAttribute("Seat", hinge:ToObjectSpace(groove.CFrame))
			groove.CFrame = hinge * CFrame.Angles(0, turn, 0) * groove:GetAttribute("Seat")
			groove.Parent = folder
		end
		for _ = 1, 4 do
			local chip = block(Vector3.new(0.12, random:NextNumber(0.4, 1.1), 0.1), frame * CFrame.new(random:NextNumber(-2, 2), random:NextNumber(2, 7), 0.5) * CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0), aged(WOOD, 0.2), M.Wood, { Anchored = false, CanCollide = false, CanQuery = false })
			chip.AssemblyLinearVelocity = frame:VectorToWorldSpace(Vector3.new(random:NextNumber(-6, 6), random:NextNumber(3, 12), random:NextNumber(6, 18)))
			Debris:AddItem(chip, 3)
		end
	end
	function item.smash()
		if item.broken then
			return
		end
		item.broken = true
		moving += 1
		local spot = block(Vector3.one, frame * CFrame.new(0, 4, 0), DARKWOOD, M.Wood, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }) -- сама дверь сейчас исчезнет, и звук пропал бы с ней
		noise(spot, 9120805690, 3, 0.8, 380)
		noise(spot, 9120805470, 3, 0.7, 380)
		Debris:AddItem(spot, 8)
		for _, part in planks do
			local piece = part:Clone()
			piece.Anchored, piece.CanCollide, piece.Parent = false, true, world
			piece.AssemblyLinearVelocity = frame:VectorToWorldSpace(Vector3.new(random:NextNumber(-9, 9), random:NextNumber(4, 16), random:NextNumber(22, 46)))
			piece.AssemblyAngularVelocity = Vector3.new(random:NextNumber(-9, 9), random:NextNumber(-9, 9), random:NextNumber(-9, 9))
			Debris:AddItem(piece, DOOR_BACK)
		end
		folder:ClearAllChildren()
		task.delay(DOOR_BACK, function()
			if folder.Parent then
				build()
				pose(0)
			end
		end)
	end
	build()
	return item
end

local function house(at, wide, deep)
	local tall = ROW * 10
	local this: any = { at = at * CFrame.new(0, tall / 2, 0), size = Vector3.new(wide, tall, deep), windows = {}, doors = {}, top = tall }
	home = this
	function this.print(window, inside) -- рука на стекле: снаружи или, что хуже, изнутри
		local spot = CFrame.new(random:NextNumber(0.95, 1.15) * (if random:NextNumber() < 0.5 then -1 else 1), if random:NextNumber() < 0.5 then -1.5 else 0.5, 0) * CFrame.Angles(0, 0, random:NextNumber(-0.2, 0.2)) -- вся рука в одной створке
		handprint(window * (if inside then CFrame.Angles(0, math.pi, 0) else CFrame.identity) * spot * CFrame.new(0, 0, -0.06))
	end
	function this.visit() -- он был здесь, пока никого не было: дверь нараспашку и след руки на стекле изнутри
		this.print(this.windows[random:NextInteger(1, 3)], true) -- эти окна не заколочены
		if not this.door.broken then
			this.door.set(true)
		end
	end
	block(Vector3.new(wide + 0.6, 7, deep + 0.6), at * CFrame.new(0, -3.75, 0), Color3.fromRGB(72, 72, 68), M.Cobblestone)
	for index = 0, math.floor(deep / 1.9) - 1 do -- пол; одной доски нет
		if index ~= 7 then
			block(Vector3.new(wide - 0.6, 0.25, 1.86), at * CFrame.new(0, -0.12, -deep / 2 + 1.1 + index * 1.9), aged(ROT, 0.2), M.WoodPlanks)
		end
	end
	local sides = { { CFrame.new(0, 0, -deep / 2), wide, true }, { CFrame.new(0, 0, deep / 2) * CFrame.Angles(0, math.pi, 0), wide }, { CFrame.new(-wide / 2, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), deep }, { CFrame.new(wide / 2, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), deep } }
	for index, side in sides do
		local frame, holes = at * side[1], {}
		for _, x in if side[3] then { -side[2] * 0.32, side[2] * 0.32 } else { 0 } do
			table.insert(holes, { x, 4.2, ROW * 3, ROW * 7 })
			table.insert(home.windows, frame * CFrame.new(x, ROW * 5, 0))
			local pane = frame * CFrame.new(x, ROW * 5, 0)
			block(Vector3.new(4.2, ROW * 4, 0.12), pane, Color3.fromRGB(86, 96, 98), M.Glass, { Transparency = 0.8, CanQuery = false, CastShadow = false })
			block(Vector3.new(0.22, ROW * 4, 0.3), pane, DARKWOOD, M.Wood, { CanQuery = false })
			block(Vector3.new(4.2, 0.22, 0.26), pane, DARKWOOD, M.Wood, { CanQuery = false })
			for _, edge in { -1, 1 } do
				block(Vector3.new(0.45, ROW * 4 + 0.9, 0.95), pane * CFrame.new(edge * 2.3, 0, 0), aged(DARKWOOD, 0.15), M.Wood)
				block(Vector3.new(5, 0.45, 1), pane * CFrame.new(0, edge * (ROW * 2 + 0.2), 0), aged(DARKWOOD, 0.15), M.Wood)
			end
			if index >= 3 then -- боковые окна наспех заколочены
				for _, high in { -0.9, 1 } do
					block(Vector3.new(5.2, 0.75, 0.25), pane * CFrame.new(0, high, 0.55) * CFrame.Angles(0, 0, random:NextNumber(-0.2, 0.2)), aged(WOOD, 0.25), M.WoodPlanks, { CanQuery = false })
				end
			end
		end
		if side[3] then
			table.insert(holes, { 0, 5, 0, ROW * 7 + 0.3 })
			table.insert(home.doors, frame)
			home.door = door(frame)
			for _, edge in { -1, 1 } do
				block(Vector3.new(0.5, ROW * 7 + 0.6, 1), frame * CFrame.new(edge * 2.65, ROW * 3.6, 0), aged(DARKWOOD, 0.15), M.Wood)
			end
		end
		table.sort(holes, function(a, b)
			return a[1] < b[1]
		end)
		wall(frame, side[2], tall, holes)
	end
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do -- столбы по углам
			block(Vector3.new(1.1, tall + 0.4, 1.1), at * CFrame.new(x * wide / 2, tall / 2, z * deep / 2), aged(DARKWOOD, 0.1), M.Wood)
		end
	end
	-- Двускатная крыша из рваных досок со свесом, под ней стропила
	local half, rise = deep / 2 + 2.4, 7
	local slope, angle = math.sqrt(half * half + rise * rise), math.atan(rise / half)
	for _, sign in { -1, 1 } do
		local plane = at * CFrame.new(0, tall + rise, 0) * CFrame.Angles(0, if sign < 0 then 0 else math.pi, 0) * CFrame.Angles(-angle, 0, 0)
		for index = 0, 15 do
			if not (sign > 0 and index == 4) then
				local long = slope - random:NextNumber(0, 1.3)
				block(Vector3.new((wide + 4) / 16 - 0.06, 0.35, long), plane * CFrame.new(-wide / 2 - 2 + (index + 0.5) * (wide + 4) / 16, 0.1 + random:NextNumber(0, 0.12), -long / 2), aged(RUST:Lerp(DARKWOOD, 0.6), 0.25), M.WoodPlanks)
			end
		end
		for x = -wide / 2, wide / 2, wide / 4 do
			block(Vector3.new(0.45, 0.55, slope), plane * CFrame.new(x * 0.98, -0.35, -slope / 2), DARKWOOD, M.Wood, { CanCollide = false })
		end
	end
	for _, x in { -1, 1 } do -- фронтоны
		for row = 0, 5 do
			local long = deep * (1 - (row + 0.4) / 6.4)
			block(Vector3.new(0.5, ROW, long), at * CFrame.new(x * wide / 2, tall + (row + 0.5) * ROW, 0), aged(WOOD, 0.22), M.WoodPlanks)
		end
	end
	for x = -wide / 2, wide / 2, wide / 4 do
		block(Vector3.new(0.5, 0.6, deep), at * CFrame.new(x * 0.98, tall - 0.1, 0), DARKWOOD, M.Wood, { CanCollide = false })
	end
	-- Крыльцо
	block(Vector3.new(10, 0.5, 6), at * CFrame.new(0, -0.35, -deep / 2 - 3.2), aged(ROT, 0.1), M.WoodPlanks)
	block(Vector3.new(8, 0.8, 2), at * CFrame.new(0, -0.82, -deep / 2 - 7), aged(ROT, 0.1), M.WoodPlanks)
	for _, x in { -4.4, 4.4 } do
		block(Vector3.new(0.6, 9.4, 0.6), at * CFrame.new(x, 4.4, -deep / 2 - 5.6), DARKWOOD, M.Wood)
	end
	block(Vector3.new(11, 0.4, 7.4), at * CFrame.new(0, 9.6, -deep / 2 - 3.2) * CFrame.Angles(-0.16, 0, 0.03), aged(DARKWOOD, 0.1), M.WoodPlanks)
end
local function furnish(at, wide, deep) -- дом бросили в спешке, и не все успели
	local function put(size, x, y, z, turn, color, material, tilt)
		return block(size, at * CFrame.new(x, y, z) * CFrame.Angles(tilt or 0, math.rad(turn or 0), 0), color, material)
	end
	local x0, z1 = wide / 2, deep / 2
	-- Кровать у дальней стены: голый матрас в бурых пятнах
	put(Vector3.new(5.2, 0.6, 8), x0 - 4, 1.3, z1 - 5, 0, DARKWOOD, M.Wood)
	local bed = put(Vector3.new(4.8, 0.8, 7.6), x0 - 4, 1.95, z1 - 5, 2, Color3.fromRGB(104, 98, 84), M.Fabric)
	stain(bed.CFrame * CFrame.new(0.3, 0.4, -0.6), 3.6, 4.6, 8)
	put(Vector3.new(5.2, 3.6, 0.4), x0 - 4, 2, z1 - 1, 0, DARKWOOD, M.WoodPlanks)
	-- Печь с трубой
	put(Vector3.new(4, 4.4, 4), -x0 + 3.2, 2.2, z1 - 3.2, 0, Color3.fromRGB(62, 56, 52), M.Brick)
	put(Vector3.new(1.8, 1.5, 0.3), -x0 + 3.2, 1.7, z1 - 5.25, 0, IRON, M.CorrodedMetal)
	put(Vector3.new(1.5, 20, 1.5), -x0 + 3.2, 14, z1 - 3.2, 0, Color3.fromRGB(56, 50, 47), M.Brick)
	-- Стол, упавший стул, шкаф
	local top = put(Vector3.new(6, 0.4, 3.4), -4, 2.9, 0.5, 12, aged(WOOD, 0.1), M.WoodPlanks)
	stain(top.CFrame * CFrame.new(1.2, 0.2, 0), 2.2, 1.8, 6)
	for _, x in { -2.5, 2.5 } do
		block(Vector3.new(0.4, 2.8, 2.8), top.CFrame * CFrame.new(x, -1.5, 0), DARKWOOD, M.Wood)
	end
	put(Vector3.new(1.9, 0.3, 1.9), 1.4, 1, 1.6, 40, aged(WOOD, 0.1), M.Wood, 1.5)
	put(Vector3.new(1.9, 0.3, 2.4), 1.9, 0.5, 2.5, 40, aged(WOOD, 0.1), M.Wood, 0.1)
	put(Vector3.new(4.4, 7.6, 2), -x0 + 1.5, 3.8, -3, 90, aged(DARKWOOD, 0.1), M.WoodPlanks)
	put(Vector3.new(2, 7.2, 0.25), -x0 + 2.9, 3.7, -4.7, 30, aged(WOOD, 0.1), M.WoodPlanks) -- приоткрытая створка
	put(Vector3.new(9, 0.06, 6), 0, 0.04, -3, 8, Color3.fromRGB(62, 40, 36), M.Fabric)
	local function log(frame, long, wide, color, material, properties) -- лежит вдоль X своего места
		properties = properties or {}
		properties.Shape = Enum.PartType.Cylinder
		return block(Vector3.new(long, wide, wide), frame, color, material, properties)
	end
	local up = CFrame.Angles(0, 0, math.pi / 2)
	-- Тряпки на передних окнах: рваные полосы разной длины
	for _, window in { home.windows[1], home.windows[2] } do
		for index = 0, 4 do
			if random:NextNumber() < 0.8 then
				local long = random:NextNumber(1.6, 4.4)
				block(Vector3.new(0.85, long, 0.06), window * CFrame.new(-1.85 + index * 0.92, 2.5 - long / 2, 0.62 + index % 2 * 0.07) * CFrame.Angles(0, 0, random:NextNumber(-0.05, 0.05)), aged(Color3.fromRGB(74, 70, 62), 0.15), M.Fabric, { CanCollide = false, CanQuery = false })
			end
		end
	end
	-- Полка с банками между печью и окном; одна упала и разбилась
	put(Vector3.new(5, 0.25, 1.2), -6, 5, z1 - 1, 0, aged(WOOD, 0.1), M.Wood)
	for index, x in { -8, -7, -5.7, -4.3 } do
		local tall = random:NextNumber(0.8, 1.3)
		log(at * CFrame.new(x, 5.13 + tall / 2, z1 - 1 + index % 2 * 0.2) * up, tall, 0.72, aged(Color3.fromRGB(84, 92, 80), 0.3), M.Glass, { Transparency = 0.35, CanQuery = false })
		log(at * CFrame.new(x, 5.18 + tall, z1 - 1 + index % 2 * 0.2) * up, 0.14, 0.76, RUST, M.CorrodedMetal, { CanCollide = false, CanQuery = false })
	end
	for _ = 1, 7 do
		put(Vector3.new(random:NextNumber(0.1, 0.4), 0.05, random:NextNumber(0.1, 0.5)), -5 + random:NextNumber(-0.9, 0.9), 0.06, z1 - 2.4 + random:NextNumber(-0.6, 0.6), random:NextNumber(0, 180), Color3.fromRGB(96, 104, 96), M.Glass)
	end
	-- Кто-то считал дни зарубками на стене у печи. Последний пяток не дочерчен
	for group = 0, 8 do
		local spot = at * CFrame.new(-x0 + 0.38, 6.3 - group // 3 * 1.05, 5.75 - group % 3 * 1.25) * CFrame.Angles(0, math.pi / 2, 0)
		for index = 0, if group == 8 then 1 else 4 do
			block(Vector3.new(0.06, if index == 4 then 1.15 else 0.72, 0.05), if index == 4 then spot * CFrame.Angles(0, 0, 1.15) else spot * CFrame.new(0.3 - index * 0.2, 0, 0) * CFrame.Angles(0, 0, random:NextNumber(-0.09, 0.09)), Color3.fromRGB(18, 14, 11), M.Wood, { CanCollide = false, CanQuery = false, CastShadow = false })
		end
	end
	-- Дрова у печи, опрокинутое ведро, сапоги у двери
	for _, spot in { { 0, 0.35 }, { 0.75, 0.35 }, { 0.37, 1 } } do
		log(at * CFrame.new(-x0 + 7, spot[2], z1 - 2.6 + spot[1]) * CFrame.Angles(0, random:NextNumber(-0.1, 0.1), 0), 2.4, 0.66, aged(DARKWOOD, 0.3), M.Wood)
	end
	log(at * CFrame.new(-7.5, 0.55, -6.5) * CFrame.Angles(0, 0.7, 0), 1.3, 1.1, IRON, M.CorrodedMetal)
	for _, x in { 3.6, 4.3 } do
		put(Vector3.new(0.5, 0.35, 1.2), x, 0.2, -z1 + 1.5, x * 20, Color3.fromRGB(32, 27, 24), M.Fabric)
		put(Vector3.new(0.5, 1.1, 0.55), x, 0.9, -z1 + 1.85, x * 20, Color3.fromRGB(32, 27, 24), M.Fabric)
	end
	-- Кровь: лужа у кровати и след волоком к двери, брызги и потёки на стене
	stain(at * CFrame.new(x0 - 8, 0.02, z1 - 7), 6.5, 6, 16)
	for index = 0, 11 do
		local part = index / 11
		local x, z = (x0 - 8) * (1 - part) ^ 1.4, (z1 - 9) * (1 - part) + (-z1 + 1.5) * part
		stain(at * CFrame.new(x, 0.03, z) * CFrame.Angles(0, math.rad(35 - 30 * part), 0), random:NextNumber(1.2, 2), 3.6, 3)
	end
	-- Стены у кровати и у двери: брызги веером, из них потёки
	for _, info in { { CFrame.new(x0 - 0.42, 5.6, z1 - 6) * CFrame.Angles(0, math.pi / 2, 0), 4, 7 }, { CFrame.new(5.4, 5.4, -z1 + 0.42) * CFrame.Angles(0, math.pi, 0), 2, 4 }, { CFrame.new(5, 6.4, z1 - 0.42), 3.4, 6 } } do
		local sheet = at * info[1]
		stain(sheet * CFrame.Angles(-math.pi / 2, 0, 0), info[2], info[2] * 0.75, 22)
		drip(sheet * CFrame.new(0, -info[2] * 0.15, 0), info[3], 3.6)
	end
	for index = 0, 3 do -- четыре борозды от когтей: на двери снаружи и на стене у кровати
		block(Vector3.new(0.12, 4.6 - index * 0.4, 0.08), at * CFrame.new(3.4 + index * 0.42, 4.6, -deep / 2 - 0.36) * CFrame.Angles(0, 0, 0.35), Color3.fromRGB(16, 12, 10), M.Wood, { CanCollide = false, CanQuery = false })
		block(Vector3.new(0.12, 3.8 - index * 0.3, 0.08), at * CFrame.new(x0 - 9 + index * 0.4, 4.8, z1 - 0.38) * CFrame.Angles(0, 0, -0.5), Color3.fromRGB(16, 12, 10), M.Wood, { CanCollide = false, CanQuery = false })
	end
end

-- Двор: поленница у стены и старый забор, местами повален. Монстр его не замечает: перешагивает
local function yard(at, wide, deep)
	for row = 0, 2 do
		for index = 0, 3 - row do
			block(Vector3.new(4.2, 1, 1), at * CFrame.new(wide / 2 + 3, 0.05 + row * 0.88, deep / 2 - 6.5 + index + row * 0.5) * CFrame.Angles(0, random:NextNumber(-0.06, 0.06), 0), aged(DARKWOOD, 0.3), M.Wood, { Shape = Enum.PartType.Cylinder })
		end
	end
	local x1, z0, z1 = wide / 2 + 9, -deep / 2 - 14, deep / 2 + 8
	local corners = { Vector3.new(-5, 0, z0), Vector3.new(-x1, 0, z0), Vector3.new(-x1, 0, z1), Vector3.new(x1, 0, z1), Vector3.new(x1, 0, z0), Vector3.new(5, 0, z0) }
	local function ground(point)
		local spot = at * point
		return Vector3.new(spot.X, Land.height(spot.X, spot.Z) + 2, spot.Z)
	end
	for side = 1, #corners - 1 do
		local from, till = corners[side], corners[side + 1]
		local count = math.round((till - from).Magnitude / 6.5)
		local last
		for index = 0, count do
			local low = ground(from:Lerp(till, index / count) + Vector3.new(random:NextNumber(-0.3, 0.3), 0, random:NextNumber(-0.3, 0.3)))
			local stands = random:NextNumber() < 0.84
			if stands and (index > 0 or side == 1) then
				local tall = random:NextNumber(3.6, 4.6)
				block(Vector3.new(0.5, tall, 0.5), CFrame.new(low) * CFrame.Angles(random:NextNumber(-0.14, 0.14), random:NextNumber(0, 3), random:NextNumber(-0.14, 0.14)) * CFrame.new(0, tall / 2 - 1, 0), aged(DARKWOOD, 0.25), M.Wood, { CanQuery = false })
			end
			if last then
				for _, high in { 1, 2.3 } do
					local luck = random:NextNumber()
					local a, b = last + Vector3.new(0, high, 0), low + Vector3.new(0, if luck < 0.18 then 0.15 else high, 0) -- у некоторых один конец упал
					if luck < 0.72 then
						block(Vector3.new(0.16, 0.5, (b - a).Magnitude + 0.5), CFrame.lookAt((a + b) / 2, b) * CFrame.new(random:NextNumber(-0.1, 0.1), 0, 0), aged(WOOD, 0.25), M.WoodPlanks, { CanQuery = false })
					end
				end
			end
			last = low
		end
	end
end

-- Появляются в темноте поодаль от дома, каждый раз в другом месте: куда идти, неизвестно
local trees
local function wake(character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or not world then
		return
	end
	trees = trees or Land.trees()
	local spot = Land.PLACES.house
	local beast = workspace:FindFirstChild("Mglets")
	for _ = 1, 40 do
		local turn, far = random:NextNumber(0, 2 * math.pi), random:NextNumber(62, 135)
		local x, z = spot[1] + math.cos(turn) * far, spot[2] + math.sin(turn) * far
		local good = Land.height(x, z) > Land.WATER + 2 and not (beast and beast.PrimaryPart and (beast.PrimaryPart.Position - Vector3.new(x, beast.PrimaryPart.Position.Y, z)).Magnitude < 110)
		for _, tree in if good then trees else {} do
			if (tree.at.X - x) ^ 2 + (tree.at.Z - z) ^ 2 < 90 then
				good = false
				break
			end
		end
		if good then
			task.wait()
			character:PivotTo(CFrame.new(x, Land.height(x, z) + 6, z) * CFrame.Angles(0, random:NextNumber(0, 6), 0))
			return
		end
	end
end
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, function(character)
		if world and not player:GetAttribute("IsMonster") then
			task.wait(0.2)
			wake(character)
		end
	end)
end)

local grade
local function raise()
	world = Instance.new("Folder")
	world.Name = "Valley"
	world:SetAttribute("Keep", true) -- «Очистка» (restart.luau) дом не трогает
	local place = Land.PLACES.house
	local at = CFrame.new(place[1], place[4] + 2.6, place[2]) * CFrame.Angles(0, math.rad(205), 0)
	house(at, 32, 24)
	furnish(at, 32, 24)
	yard(at, 32, 24)
	shared.Homes = { home }
	api.add(world, workspace)
	grade = Instance.new("ColorCorrectionEffect") -- холодная мёртвая картинка
	grade.Name, grade.Saturation, grade.Contrast, grade.TintColor = "ValleyGrade", -0.5, 0.12, Color3.fromRGB(206, 220, 232)
	api.add(grade, Lighting)
	workspace:SetAttribute("HourAsk", 97)
	workspace:SetAttribute("ValleyNight", true)
	workspace:SetAttribute("MgletsAt", Vector3.new(-190, 0, 150))
	workspace:SetAttribute("MgletsOn", 1)
end
local function clear()
	workspace:SetAttribute("MgletsOn", 0)
	workspace:SetAttribute("ValleyNight", nil)
	workspace:SetAttribute("HourAsk", nil)
	shared.Homes = nil
	table.clear(prints)
	for _, item in { world or false, grade or false } do
		if item then
			item:Destroy()
		end
	end
	world, grade, home = nil, nil, nil
end
api.onStop(clear)
api.spawn(function()
	local turn = math.huge -- когда Мгла ляжет или уйдёт
	while true do
		task.wait(0.5)
		local here = Land.valley and Land.valley() and workspace:GetAttribute("ValleyReady")
		if here and not world then
			raise()
			workspace:SetAttribute("ValleyBuilt", #world:GetChildren())
			turn = os.clock() + random:NextNumber(150, 300)
			for _, player in Players:GetPlayers() do
				if player.Character and not player:GetAttribute("IsMonster") then
					task.spawn(wake, player.Character)
				end
			end
		elseif world and not here then
			clear()
		elseif world and os.clock() > turn then
			local thick = workspace:GetAttribute("MgletsOn") == 2
			workspace:SetAttribute("MgletsOn", if thick then 1 else 2)
			turn = os.clock() + (if thick then random:NextNumber(170, 340) else random:NextNumber(60, 110))
		end
	end
end)
return "Мглистый лог: ночь, дом и тот, кто в лесу"
