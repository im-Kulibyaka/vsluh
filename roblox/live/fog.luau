-- Плотный туман. При отмене возвращается прежняя атмосфера.
local api = ...
local Lighting = game:GetService("Lighting")
for _, item in Lighting:GetChildren() do
	if item:IsA("Atmosphere") then
		item.Parent = nil
		api.onStop(function()
			item.Parent = Lighting
		end)
	end
end
local fog = Instance.new("Atmosphere")
fog.Density = 0
fog.Haze = 0
fog.Glare = 0
fog.Color = Color3.fromRGB(150, 155, 170)
fog.Decay = Color3.fromRGB(90, 95, 110)
api.add(fog, Lighting)
game:GetService("TweenService"):Create(fog, TweenInfo.new(5), { Density = 0.85, Haze = 10 }):Play()
return "Туман сгущается"
