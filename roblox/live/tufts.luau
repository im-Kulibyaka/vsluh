-- Высокая густая трава поверх обычной. Здесь только заготовки: пучки тонких острых стеблей, слитые в одну деталь.
-- Расставляет их вокруг камеры каждое устройство само (src/client/Grass), сервер о стеблях на земле не знает.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local api = ...
local KINDS, BLADES, WIDE = 4, 46, 5.6 -- сколько разных пучков, стеблей в пучке, ширина пучка
local TALL = NumberRange.new(4, 7.5)
local DEEP = 1.2 -- насколько пучок уходит в землю, чтобы на склонах не висел
local COLORS = { Color3.fromRGB(74, 98, 48), Color3.fromRGB(66, 90, 44), Color3.fromRGB(84, 104, 54), Color3.fromRGB(78, 94, 50) }

local folder = Instance.new("Folder")
folder.Name = "GrassTufts"
api.onStop(function()
	folder:Destroy()
end)
local random = Random.new(77)
for kind = 1, KINDS do
	local blades = {}
	for index = 1, BLADES do
		local blade = Instance.new("WedgePart")
		local tall = random:NextNumber(TALL.Min, TALL.Max) + DEEP
		blade.Size = Vector3.new(0.05, tall, random:NextNumber(0.1, 0.17))
		local spot = CFrame.new(random:NextNumber(-WIDE, WIDE) / 2, -DEEP, random:NextNumber(-WIDE, WIDE) / 2)
		local lean = CFrame.Angles(math.rad(random:NextNumber(-13, 13)), random:NextNumber(0, math.pi * 2), math.rad(random:NextNumber(-13, 13)))
		blade.CFrame = spot * lean * CFrame.new(0, tall / 2, 0)
		blades[index] = blade
	end
	local first = table.remove(blades, 1)
	first.Anchored, first.Parent = true, game:GetService("ServerStorage") -- слияние работает только с деталью, лежащей в игре
	local tuft = first:UnionAsync(blades, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Automatic)
	tuft.Name = "Tuft"
	tuft.UsePartColor, tuft.Color, tuft.Material = true, COLORS[kind], Enum.Material.Grass
	tuft.Anchored, tuft.CastShadow = true, false
	tuft.CanCollide, tuft.CanQuery, tuft.CanTouch = false, false, false
	tuft:SetAttribute("Offset", tuft.CFrame) -- где середина детали относительно точки на земле
	tuft:SetAttribute("Tall", TALL.Max)
	tuft.Parent = folder
	first:Destroy()
	for _, blade in blades do
		blade:Destroy()
	end
end
local old = ReplicatedStorage:FindFirstChild("GrassTufts")
if old then
	old:Destroy()
end
folder.Parent = ReplicatedStorage
return `Пучков травы: {#folder:GetChildren()}, стеблей в каждом {BLADES}`
