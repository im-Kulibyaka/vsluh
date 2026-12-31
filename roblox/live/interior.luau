-- Убранство пещеры: лагерь у костра, крепь в проходе, озерцо под лучом луны, колонны, грибы, корни и мох.
-- Костёр, сталактиты, кристаллы и факелы ставит cave.luau, саму пещеру вырезает grass.luau.
-- Мелочь сквозная, середина зала и проход свободны: там ходят монстры.
local api = ...
local FLOOR = 10
local STONES = { Color3.fromRGB(88, 84, 82), Color3.fromRGB(66, 67, 74), Color3.fromRGB(76, 72, 70) }
local WOOD, DARKWOOD, IRON = Color3.fromRGB(98, 68, 44), Color3.fromRGB(66, 45, 30), Color3.fromRGB(44, 43, 45)
local HIDE, FUR, CLOTH = Color3.fromRGB(122, 96, 68), Color3.fromRGB(84, 66, 52), Color3.fromRGB(92, 40, 36)
local BONE, WARM, COLD = Color3.fromRGB(206, 196, 172), Color3.fromRGB(255, 160, 80), Color3.fromRGB(90, 200, 215)
local M = Enum.Material

local function decorate(decor)
	local dice = Random.new(23)
	local rays = RaycastParams.new()
	rays.FilterType, rays.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain }
	local function cast(from, direction)
		return workspace:Raycast(from, direction, rays)
	end
	local function put(size, cframe, color, material, solid)
		local item = Instance.new("Part")
		item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, solid == true, false, false
		item.Size, item.CFrame, item.Color, item.Material = size, cframe, color, material
		item.TopSurface, item.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		item.CastShadow = size.X * size.Y * size.Z > 4
		item.Parent = decor
		return item
	end
	local function oval(size, cframe, color, material, solid)
		local item = put(size, cframe, color, material, solid)
		Instance.new("SpecialMesh", item).MeshType = Enum.MeshType.Sphere
		return item
	end
	local function drum(tall, wide, cframe, color, material, solid) -- стоячий цилиндр
		local item = put(Vector3.new(tall, wide, wide), cframe * CFrame.Angles(0, 0, math.pi / 2), color, material, solid)
		item.Shape = Enum.PartType.Cylinder
		return item
	end
	local function pole(from, to, wide, color, material, solid)
		local item = put(Vector3.new((to - from).Magnitude, wide, wide), CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0), color, material, solid)
		item.Shape = Enum.PartType.Cylinder
		return item
	end
	local function glow(parent, color, range, brightness)
		local item = Instance.new("PointLight")
		item.Color, item.Range, item.Brightness, item.Parent = color, range, brightness, parent
	end
	local function spin(limit)
		return CFrame.Angles(dice:NextNumber(-limit, limit), dice:NextNumber(0, 6), dice:NextNumber(-limit, limit))
	end
	local function lantern(place, bright) -- place - верх ручки
		drum(0.12, 0.9, place * CFrame.new(0, -0.7, 0), IRON, M.Metal)
		drum(0.35, 0.55, place * CFrame.new(0, -0.5, 0), IRON, M.Metal)
		local glass = drum(1, 0.7, place * CFrame.new(0, -1.25, 0), WARM, M.Neon)
		glass.Transparency = 0.15
		drum(0.2, 0.95, place * CFrame.new(0, -1.85, 0), IRON, M.Metal)
		for turn = 0, 3 do
			local side = place * CFrame.Angles(0, turn * math.pi / 2, 0)
			put(Vector3.new(0.08, 1.1, 0.08), side * CFrame.new(0.4, -1.25, 0), IRON, M.Metal)
		end
		glow(glass, WARM, 24, bright or 1.3)
	end
	local function mushroom(spot, tall, color)
		local lean = CFrame.new(spot) * CFrame.Angles(dice:NextNumber(-0.25, 0.25), dice:NextNumber(0, 6), dice:NextNumber(-0.25, 0.25))
		drum(tall, tall * 0.2, lean * CFrame.new(0, tall / 2, 0), Color3.fromRGB(196, 206, 200), M.SmoothPlastic)
		oval(Vector3.new(tall * 0.95, tall * 0.5, tall * 0.95), lean * CFrame.new(0, tall, 0), color, M.Neon).Transparency = 0.12
		oval(Vector3.new(tall * 0.8, tall * 0.16, tall * 0.8), lean * CFrame.new(0, tall * 0.86, 0), Color3.fromRGB(150, 172, 168), M.SmoothPlastic)
	end
	local function mushrooms(spot, count, color, lit)
		for index = 1, count do
			local far = if index == 1 then 0 else dice:NextNumber(0.8, 2.4)
			local turn = dice:NextNumber(0, 6.28)
			mushroom(spot + Vector3.new(math.cos(turn) * far, 0, math.sin(turn) * far), if index == 1 then 2.1 else dice:NextNumber(0.6, 1.5), color)
		end
		if lit then
			local lamp = put(Vector3.one * 0.2, CFrame.new(spot + Vector3.new(0, 2.6, 0)), color, M.SmoothPlastic)
			lamp.Transparency = 1
			glow(lamp, color, 15, 1.1)
		end
	end
	local function wallAt(degrees, up) -- стена зала; 0 - от входа вглубь, 180 - ко входу
		local angle = math.rad(degrees)
		local way = Vector3.new(math.sin(angle), 0, math.cos(angle))
		return cast(Vector3.new(0, FLOOR + (up or 3), 0), way * 60), way
	end

	-- Дорожка из плоских камней от входа к костру
	for step = 0, 15 do
		local side = if step % 2 == 0 then 1 else -1
		oval(Vector3.new(dice:NextNumber(2.6, 3.8), 0.5, dice:NextNumber(2, 3)), CFrame.new(side * dice:NextNumber(0.5, 1.7), FLOOR, -80 + step * 3.7) * CFrame.Angles(0, dice:NextNumber(0, 3), 0),
			STONES[dice:NextInteger(1, 3)], M.Slate)
	end
	-- Тёплая зола вокруг кострища
	oval(Vector3.new(12, 0.2, 12), CFrame.new(0, FLOOR, -17), Color3.fromRGB(46, 42, 40), M.Ground)

	-- Котелок на треноге
	local fire = Vector3.new(0, FLOOR, -17)
	local top = fire + Vector3.new(0, 9, 0)
	for leg = 0, 2 do
		local turn = leg / 3 * 2 * math.pi + 0.4
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		pole(fire + out * 4.7, top - out * 0.5 + Vector3.new(0, 0.8, 0), 0.35, DARKWOOD, M.Wood)
	end
	drum(0.7, 0.8, CFrame.new(top - Vector3.new(0, 0.2, 0)), HIDE, M.Fabric)
	pole(top, fire + Vector3.new(0, 6.3, 0), 0.12, IRON, M.Metal)
	oval(Vector3.new(2.6, 2.1, 2.6), CFrame.new(fire + Vector3.new(0, 4.9, 0)), IRON, M.Metal)
	drum(0.25, 2.5, CFrame.new(fire + Vector3.new(0, 5.6, 0)), Color3.fromRGB(62, 60, 60), M.Metal)
	drum(0.1, 2.1, CFrame.new(fire + Vector3.new(0, 5.72, 0)), Color3.fromRGB(112, 74, 40), M.SmoothPlastic)

	-- Навес из шкур и лежанки под ним, открыт к огню
	local tent = CFrame.new(-23, FLOOR, 1) * CFrame.Angles(0, math.rad(-90), 0) -- вперёд (-Z) смотрит на середину зала
	for _, side in { -6, 6 } do
		pole((tent * CFrame.new(side, 0, -4)).Position, (tent * CFrame.new(side, 8.4, -4)).Position, 0.5, WOOD, M.Wood, true)
		pole((tent * CFrame.new(side, 7.8, -4.2)).Position, (tent * CFrame.new(side, 0, 6)).Position, 0.35, DARKWOOD, M.Wood)
	end
	pole((tent * CFrame.new(-7, 8, -4)).Position, (tent * CFrame.new(7, 8, -4)).Position, 0.45, WOOD, M.Wood)
	for strip = -2, 2 do -- полотнища внахлёст, чуть разной высоты
		local a, b = (tent * CFrame.new(strip * 2.7, 8.3 + strip % 2 * 0.12, -4.6)).Position, (tent * CFrame.new(strip * 2.7, 0.2, 6.2)).Position
		put(Vector3.new(2.95, 0.16, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), HIDE:Lerp(FUR, (strip % 3) * 0.3), M.Fabric)
		put(Vector3.new(2.5, dice:NextNumber(0.9, 1.7), 0.12), tent * CFrame.new(strip * 2.7, 7.6, -4.65), HIDE:Lerp(CLOTH, if strip % 2 == 0 then 0.7 else 0.1), M.Fabric)
	end
	for index, side in { -3, 2.6 } do
		local bed = tent * CFrame.new(side, 0, -0.6) * CFrame.Angles(0, math.rad(if index == 1 then 4 else -6), 0)
		oval(Vector3.new(4.6, 0.5, 8), bed, FUR, M.Fabric)
		put(Vector3.new(3.1, 0.45, 6.4), bed * CFrame.new(0, 0.35, 0), HIDE, M.Fabric)
		put(Vector3.new(3.2, 0.3, 3.6), bed * CFrame.new(0, 0.62, -1.3), if index == 1 then CLOTH else Color3.fromRGB(52, 64, 58), M.Fabric)
		oval(Vector3.new(2.5, 0.9, 1.3), bed * CFrame.new(0, 0.85, 2.4), Color3.fromRGB(150, 138, 116), M.Fabric)
	end
	lantern(tent * CFrame.new(0, 7.8, -4), 1.2)
	-- Шкура перед костром
	for _, blot in { { 0, 0, 8, 5.5 }, { -3.4, 2, 3, 2 }, { 3.4, 2, 3, 2 }, { -3.2, -2.2, 3, 2 }, { 3.2, -2.2, 3, 2 }, { 4.7, 0, 2.6, 2 } } do
		oval(Vector3.new(blot[3], 0.24, blot[4]), CFrame.new(blot[1], FLOOR + 0.05, blot[2] - 5.5), FUR, M.Fabric)
	end

	-- Запасы справа от входа: ящики, бочки, мешки, поленница
	local store = CFrame.new(23, FLOOR, -9) * CFrame.Angles(0, math.rad(68), 0)
	local function crate(place, size)
		local box = put(Vector3.one * size, place * CFrame.new(0, size / 2, 0), WOOD, M.WoodPlanks, true)
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				put(Vector3.new(0.3, size + 0.12, 0.3), box.CFrame * CFrame.new(x * size / 2, 0, z * size / 2), DARKWOOD, M.Wood)
			end
			for _, y in { -1, 1 } do
				put(Vector3.new(size + 0.12, 0.3, 0.3), box.CFrame * CFrame.new(0, y * size / 2, x * size / 2), DARKWOOD, M.Wood)
				put(Vector3.new(0.3, 0.3, size + 0.12), box.CFrame * CFrame.new(x * size / 2, y * size / 2, 0), DARKWOOD, M.Wood)
			end
		end
	end
	crate(store * CFrame.new(-2.2, 0, 0) * CFrame.Angles(0, 0.12, 0), 3.4)
	crate(store * CFrame.new(1.6, 0, 0.5) * CFrame.Angles(0, -0.2, 0), 3)
	crate(store * CFrame.new(-0.9, 3.4, 0.2) * CFrame.Angles(0, 0.5, 0), 2.4)
	lantern(store * CFrame.new(1.7, 4.95, 0.4), 1.2)
	for _, place in { store * CFrame.new(5, 0, 0), store * CFrame.new(6.6, 0, 3) } do
		drum(4, 2.6, place * CFrame.new(0, 2, 0), WOOD, M.WoodPlanks, true)
		oval(Vector3.new(3.2, 3.6, 3.2), place * CFrame.new(0, 2, 0), WOOD, M.WoodPlanks)
		for _, up in { 0.6, 1.4, 2.6, 3.4 } do
			drum(0.22, if up > 1 and up < 3 then 3.18 else 2.86, place * CFrame.new(0, up, 0), IRON, M.Metal)
		end
	end
	for index, x in { -5.6, -7.4, -6.4 } do
		oval(Vector3.new(2.4, 2.8, 2), store * CFrame.new(x, if index == 3 then 2.5 else 1, 0.4) * CFrame.Angles(0, index, if index == 3 then 1.3 else 0.1), Color3.fromRGB(134, 116, 86), M.Fabric)
	end
	local stack = CFrame.new(-19, FLOOR, -18) * CFrame.Angles(0, math.rad(58), 0)
	for line = 0, 3 do
		for index = 1, 6 - line do
			local log = put(Vector3.new(dice:NextNumber(4.4, 5), 1, 1), stack * CFrame.new(dice:NextNumber(-0.2, 0.2), 0.5 + line * 0.87, (index - (7 - line) / 2)), WOOD:Lerp(DARKWOOD, dice:NextNumber()), M.Wood)
			log.Shape = Enum.PartType.Cylinder
		end
	end

	-- Озерцо: светлая вода, галька, луч луны из трещины в своде
	local pool = Vector3.new(15, FLOOR, 13)
	for index = 1, 26 do
		local turn = index / 26 * 2 * math.pi
		local size = dice:NextNumber(0.8, 2)
		oval(Vector3.new(size * 1.3, size * 0.8, size), CFrame.new(pool + Vector3.new(math.cos(turn) * 7.2 - 0.6, 0.1, math.sin(turn) * 5.4 + 0.3)) * spin(0.3), STONES[dice:NextInteger(1, 3)], M.Slate)
	end
	oval(Vector3.new(9, 0.3, 6.6), CFrame.new(pool + Vector3.new(-0.4, 0.02, 0.3)), Color3.fromRGB(60, 150, 170), M.Neon).Transparency = 0.45
	local roof = cast(pool + Vector3.new(0, 4, 0), Vector3.new(0, 45, 0))
	local high = if roof then roof.Position.Y - FLOOR else 20
	local crack = put(Vector3.new(4.5, 0.3, 1.1), CFrame.new(pool + Vector3.new(0, high - 0.3, 0)) * CFrame.Angles(0, 0.5, 0.1), Color3.fromRGB(190, 220, 255), M.Neon)
	crack.Transparency = 0.1
	local moon = Instance.new("SpotLight")
	moon.Color, moon.Range, moon.Brightness, moon.Angle, moon.Face, moon.Parent = Color3.fromRGB(150, 200, 255), 40, 3, 50, Enum.NormalId.Bottom, crack
	for index, shape in { { 2.5, 9, 0 }, { 1.4, 6, 1.2 }, { 1, 5, -1.5 } } do
		local from, to = Instance.new("Attachment"), Instance.new("Attachment")
		from.Parent, to.Parent = crack, crack
		from.WorldPosition, to.WorldPosition = pool + Vector3.new(shape[3] * 0.5, high - 0.5, 0), pool + Vector3.new(shape[3], 0.3, index - 2)
		local ray = Instance.new("Beam")
		ray.Attachment0, ray.Attachment1, ray.Width0, ray.Width1 = from, to, shape[1], shape[2]
		ray.FaceCamera, ray.LightEmission, ray.LightInfluence, ray.Segments = true, 1, 0, 1
		ray.Color = ColorSequence.new(Color3.fromRGB(150, 195, 255))
		ray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(0.7, 0.9), NumberSequenceKeypoint.new(1, 1) })
		ray.Parent = crack
	end
	mushrooms(pool + Vector3.new(7.4, 0, -4), 6, COLD, true)
	mushrooms(pool + Vector3.new(-6.5, 0, 6.5), 5, COLD)

	-- Каменные колонны от пола до свода у стен
	for _, degrees in { 24, 146, 214, 322 } do
		local wall, way = wallAt(degrees, 6)
		if wall then
			local foot = Vector3.new(wall.Position.X, FLOOR, wall.Position.Z) - way * 4.5
			local up = cast(foot + Vector3.new(0, 3, 0), Vector3.new(0, 45, 0))
			local tall = if up then up.Position.Y - FLOOR else 16
			local color = STONES[dice:NextInteger(1, 3)]
			drum(tall + 2, 2.6, CFrame.new(foot + Vector3.new(0, tall / 2, 0)), color, M.Slate, true)
			for lobe = 1, 7 do -- натёки: снизу и сверху толще, посередине тонко
				local turn, low = lobe / 7 * 2 * math.pi, lobe % 2 == 0
				local out = Vector3.new(math.cos(turn), 0, math.sin(turn)) * dice:NextNumber(0.9, 1.7)
				local long, wide = tall * dice:NextNumber(0.8, 1.5), dice:NextNumber(2, 3.2)
				oval(Vector3.new(wide, long, wide), CFrame.new(foot + out + Vector3.new(0, if low then 0 else tall, 0)) * CFrame.Angles(0, turn, 0),
					color:Lerp(STONES[lobe % 3 + 1], 0.6), M.Slate)
			end
			oval(Vector3.new(8, 2.4, 7.4), CFrame.new(foot), color, M.Slate)
			if degrees ~= 24 then
				mushrooms(foot - way * 3.6, 4, if degrees == 214 then Color3.fromRGB(130, 235, 150) else COLD)
			end
		end
	end

	-- Мох на стенах и корни со свода
	for index = 1, 30 do
		local hit, way
		if index <= 20 then
			hit, way = wallAt(index * 18 + dice:NextNumber(-6, 6), dice:NextNumber(2, 13))
		else
			way = Vector3.new(if index % 2 == 0 then 1 else -1, 0, 0)
			hit = cast(Vector3.new(0, FLOOR + dice:NextNumber(3, 13), dice:NextNumber(-80, -36)), way * 40)
		end
		if hit and (index > 20 or math.abs(hit.Position.X) > 12 or hit.Position.Z > 0) then
			for _ = 1, 3 do
				local shift = Vector3.new(dice:NextNumber(-1.6, 1.6), dice:NextNumber(-1.6, 1.6), dice:NextNumber(-1.6, 1.6))
				oval(Vector3.new(dice:NextNumber(2.5, 5), dice:NextNumber(1.6, 3.4), 0.6), CFrame.lookAlong(hit.Position + shift - hit.Normal * shift:Dot(hit.Normal), hit.Normal) * CFrame.Angles(0, 0, dice:NextNumber(0, 3)), Color3.fromRGB(58, 78, 42):Lerp(Color3.fromRGB(82, 92, 50), dice:NextNumber()), M.Grass)
			end
		end
	end
	for index = 1, 22 do
		local x, z = dice:NextNumber(-25, 25), dice:NextNumber(-22, 25)
		if index > 13 then
			x, z = dice:NextNumber(-9, 9), dice:NextNumber(-82, -34)
		end
		local hit = cast(Vector3.new(x, FLOOR + 7, z), Vector3.new(0, 45, 0))
		if hit and (Vector3.new(x, 0, z) - Vector3.new(0, 0, -17)).Magnitude > 9 then
			local at, wide = hit.Position + Vector3.new(0, 0.5, 0), dice:NextNumber(0.25, 0.5)
			for _ = 1, 4 do
				local to = at + Vector3.new(dice:NextNumber(-0.9, 0.9), -dice:NextNumber(1, 2.1), dice:NextNumber(-0.9, 0.9))
				pole(at, to, wide, DARKWOOD, M.Wood)
				at, wide = to, wide * 0.72
			end
			if index % 2 == 0 then
				oval(Vector3.new(1, 0.7, 1), CFrame.new(hit.Position - Vector3.new(0, 0.4, 0)), Color3.fromRGB(70, 88, 46), M.Grass)
			end
		end
	end

	-- Крепь в проходе: столбы, балка, раскосы и фонарь. Сквозная, монстры выше балки. Плиты входа на -66
	for index, z in { -43, -57 } do
		local left, right = cast(Vector3.new(0, FLOOR + 5, z), Vector3.new(-30, 0, 0)), cast(Vector3.new(0, FLOOR + 5, z), Vector3.new(30, 0, 0))
		if left and right then
			local a, b = math.max(left.Position.X + 1, -13), math.min(right.Position.X - 1, 13)
			local up = 13.5
			for _, x in { a, b } do
				local side = if x == a then 1 else -1
				put(Vector3.new(1.3, up, 1.3), CFrame.new(x, FLOOR + up / 2, z) * CFrame.Angles(0, 0.06, side * -0.03), WOOD, M.Wood)
				put(Vector3.new(0.7, 4.6, 0.7), CFrame.new(x + side * 1.6, FLOOR + up - 1.7, z) * CFrame.Angles(0, 0, side * -0.8), DARKWOOD, M.Wood)
				put(Vector3.new(1.5, 0.35, 1.5), CFrame.new(x, FLOOR + up - 0.9, z), IRON, M.Metal)
			end
			put(Vector3.new(b - a + 3.4, 1.3, 1.4), CFrame.new((a + b) / 2, FLOOR + up + 0.5, z) * CFrame.Angles(0, 0, 0.02 * (index - 1.5)), WOOD, M.Wood)
			local hook = Vector3.new(if index == 1 then a + 4.2 else b - 4.2, FLOOR + up, z)
			pole(hook, hook - Vector3.new(0, 1.6, 0), 0.1, IRON, M.Metal)
			lantern(CFrame.new(hook - Vector3.new(0, 1.3, 0)), 1.3)
		end
	end
	for _, z in { -39, -53, -71 } do -- грибы вдоль стен прохода
		local side = if z == -53 then -1 else 1
		local hit = cast(Vector3.new(0, FLOOR + 2, z), Vector3.new(side * 30, 0, 0))
		if hit then
			mushrooms(Vector3.new(hit.Position.X - side * 1.8, FLOOR, z), 5, COLD, z == -53)
		end
	end

	-- Кости в дальнем углу: здесь кто-то жил до нас
	local wall, way = wallAt(345, 3)
	if wall then
		local lair = CFrame.lookAlong(Vector3.new(wall.Position.X, FLOOR, wall.Position.Z) - way * 5, -way)
		oval(Vector3.new(9, 0.4, 7), lair, Color3.fromRGB(58, 48, 40), M.Ground)
		for rib = 1, 5 do
			for _, side in { -1, 1 } do
				local root = lair * CFrame.new(-2 + rib * 0.9, 0.3, 1)
				local bend, tip = (root * CFrame.new(0, 1.5 - rib * 0.1, side * 1.3)).Position, (root * CFrame.new(0.2, 2.6 - rib * 0.2, side * 0.5)).Position
				pole((root * CFrame.new(0, 0.1, side * 0.2)).Position, bend, 0.24, BONE, M.Limestone)
				pole(bend, tip, 0.18, BONE, M.Limestone)
			end
		end
		pole((lair * CFrame.new(-2, 0.3, 1)).Position, (lair * CFrame.new(3.2, 0.3, 1)).Position, 0.4, BONE, M.Limestone)
		for index = 1, 7 do
			pole((lair * CFrame.new(dice:NextNumber(-4, 4), 0.25, dice:NextNumber(-3, 0))).Position, (lair * CFrame.new(dice:NextNumber(-4, 4), 0.35, dice:NextNumber(-3, 0))).Position, 0.24, BONE, M.Limestone)
		end
		local skull = lair * CFrame.new(-2.9, 0.9, -1) * CFrame.Angles(0.1, -0.4, 0)
		oval(Vector3.new(1.7, 1.6, 2), skull, BONE, M.Limestone)
		put(Vector3.new(1, 0.7, 1.1), skull * CFrame.new(0, -0.55, -0.6), BONE, M.Limestone)
		for _, side in { -1, 1 } do
			oval(Vector3.new(0.45, 0.5, 0.4), skull * CFrame.new(side * 0.38, -0.05, -0.88), Color3.fromRGB(20, 16, 14), M.SmoothPlastic)
			pole((skull * CFrame.new(side * 0.6, 0.6, 0.1)).Position, (skull * CFrame.new(side * 1.7, 1.9, 0.4)).Position, 0.24, FUR, M.Wood) -- рога
			pole((skull * CFrame.new(side * 1.7, 1.9, 0.4)).Position, (skull * CFrame.new(side * 1.5, 3, 0)).Position, 0.16, FUR, M.Wood)
		end
	end
	-- Светлячки у воды
	local air = put(Vector3.new(16, 6, 14), CFrame.new(pool + Vector3.new(0, 4, 0)), Color3.new(), M.SmoothPlastic)
	air.Transparency = 1
	local flies = Instance.new("ParticleEmitter")
	flies.Texture, flies.Rate, flies.LightEmission, flies.LightInfluence = "rbxasset://textures/particles/sparkles_main.dds", 2.5, 1, 0
	flies.Color, flies.Size = ColorSequence.new(Color3.fromRGB(150, 240, 225)), NumberSequence.new(0.2)
	flies.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.1), NumberSequenceKeypoint.new(1, 1) })
	flies.Lifetime, flies.Speed, flies.SpreadAngle = NumberRange.new(5, 8), NumberRange.new(0.3, 0.9), Vector2.new(180, 180)
	flies.Parent = air
end

local decor
local function furnish()
	if decor then
		decor:Destroy()
		decor = nil
	end
	if workspace:GetAttribute("CaveReady") then -- стены уже есть: места ищем лучами по ним
		decor = Instance.new("Model")
		decor.Name = "CaveInterior"
		decorate(decor)
		decor.Parent = workspace
	end
end
furnish()
api.connect(workspace:GetAttributeChangedSignal("CaveReady"), furnish)
api.onStop(function()
	if decor then
		decor:Destroy()
	end
end)
return "Пещера обставлена"
