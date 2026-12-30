-- Вся карта под травой с холмами. Стебельки включены в файле игры (Terrain.Decoration), их качает ветер.
-- Холмы считаются по шуму с постоянным числом SEED, поэтому на каждом сервере карта одинаковая.
local api = ...
local terrain = workspace.Terrain
local base, spawn = workspace.Baseplate, workspace.SpawnLocation
local before = { base = base.Position, color = terrain:GetMaterialColor(Enum.Material.Grass), wind = workspace.GlobalWind, look = spawn.Transparency, place = spawn.Position }
local SEED, HEIGHT = 41.7, 92
local GROUND = before.base.Y + base.Size.Y / 2 -- верх плиты

api.onStop(function()
	terrain:Clear()
	base.Position = before.base
	spawn.Transparency, spawn.Position = before.look, before.place
	terrain:SetMaterialColor(Enum.Material.Grass, before.color)
	workspace.GlobalWind = before.wind
end)

local function smooth(value)
	value = math.clamp(value, 0, 1)
	return value * value * (3 - 2 * value)
end
local function heightAt(x, z)
	local hills = smooth((math.noise(x / 400, z / 400, SEED) + 0.12) / 0.7) * HEIGHT
	local bumps = (math.noise(x / 75, z / 75, SEED + 9) + 0.5) * 4
	-- Вокруг точки появления ровно
	return GROUND + (hills + bumps) * smooth((math.sqrt(x * x + z * z) - 50) / 160)
end

terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(74, 98, 48))
base.Position = before.base - Vector3.new(0, 5, 0) -- плита остаётся опорой под травой
-- Невидимая твёрдая опора вровень с травой: появившийся игрок стоит, пока телефон загружает землю
spawn.Transparency, spawn.CanCollide = 1, true
spawn.Position = Vector3.new(0, GROUND + 2 - spawn.Size.Y / 2, 0)
workspace.GlobalWind = Vector3.new(9, 0, 5)

local CELL, CHUNK = 4, 64
local LAYERS = math.ceil((GROUND + HEIGHT + 8) / CELL)
local grass, air = Enum.Material.Grass, Enum.Material.Air
local top = 0
for cx = -1024, 1023, CHUNK * CELL do
	for cz = -1024, 1023, CHUNK * CELL do
		local heights = {}
		for i = 1, CHUNK do
			heights[i] = {}
			for k = 1, CHUNK do
				heights[i][k] = heightAt(cx + (i - 0.5) * CELL, cz + (k - 0.5) * CELL)
				top = math.max(top, heights[i][k])
			end
		end
		local materials, amounts = table.create(CHUNK), table.create(CHUNK)
		for i = 1, CHUNK do
			materials[i], amounts[i] = table.create(LAYERS), table.create(LAYERS)
			for j = 1, LAYERS do
				local material, amount = table.create(CHUNK), table.create(CHUNK)
				for k = 1, CHUNK do
					local fill = math.clamp((heights[i][k] - (j - 1) * CELL) / CELL, 0, 1)
					amount[k] = fill
					material[k] = if fill > 0 then grass else air
				end
				materials[i][j], amounts[i][j] = material, amount
			end
		end
		local region = Region3.new(Vector3.new(cx, 0, cz), Vector3.new(cx + CHUNK * CELL, LAYERS * CELL, cz + CHUNK * CELL))
		terrain:WriteVoxels(region, CELL, materials, amounts)
		task.wait()
	end
end

-- Страховка: кто оказался под землёй (например, телефон ещё не загрузил холмы), того поднимаем наверх.
api.spawn(function()
	while true do
		for _, player in game:GetService("Players"):GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and humanoid then
				local ground = heightAt(root.Position.X, root.Position.Z)
				local feet = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
				if feet < ground - 4 and root.Position.Y > GROUND - 60 then
					root.AssemblyLinearVelocity = Vector3.zero
					character:PivotTo(root.CFrame + Vector3.new(0, ground + 6 - feet, 0))
				end
			end
		end
		task.wait(1)
	end
end)
return `Карта с холмами, самый высокий {math.round(top - GROUND)}`
