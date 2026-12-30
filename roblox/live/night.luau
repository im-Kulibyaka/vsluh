-- Ночь: плавный переход, при отмене возвращается прежнее время.
local api = ...
local Lighting = game:GetService("Lighting")
local before = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, OutdoorAmbient = Lighting.OutdoorAmbient }
api.onStop(function()
	for name, value in before do
		Lighting[name] = value
	end
end)
game:GetService("TweenService"):Create(Lighting, TweenInfo.new(4), {
	ClockTime = 24, Brightness = 1, OutdoorAmbient = Color3.fromRGB(70, 75, 110),
}):Play()
return "Наступает ночь"
