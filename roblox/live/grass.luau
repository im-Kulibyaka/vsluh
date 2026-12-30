-- Вся карта под травой: рельеф Grass, стебельки включены в файле игры (Terrain.Decoration), их качает ветер.
local api = ...
local terrain = workspace.Terrain
local base, spawn = workspace.Baseplate, workspace.SpawnLocation
local before = { base = base.Position, color = terrain:GetMaterialColor(Enum.Material.Grass), wind = workspace.GlobalWind, look = spawn.Transparency }

api.onStop(function()
	terrain:Clear()
	base.Position = before.base
	spawn.Transparency, spawn.CanCollide = before.look, true
	terrain:SetMaterialColor(Enum.Material.Grass, before.color)
	workspace.GlobalWind = before.wind
end)

terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(74, 98, 48))
-- Верх травы там же, где был верх плиты
local top = before.base.Y + base.Size.Y / 2
terrain:FillBlock(CFrame.new(0, top - 4, 0), Vector3.new(2048, 8, 2048), Enum.Material.Grass)
base.Position = before.base - Vector3.new(0, 5, 0) -- плита остаётся опорой под травой
spawn.Transparency, spawn.CanCollide = 1, false -- точка появления работает, но не видна
workspace.GlobalWind = Vector3.new(9, 0, 5)
return "Карта покрыта травой"
