-- Время суток: сначала ночь, владелец переключает кнопкой DayToggle из меню (действует на всех).
-- Состояние видно другим изменениям в атрибуте workspace.IsDay.
local api = ...
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local before = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, OutdoorAmbient = Lighting.OutdoorAmbient }
local DAY = { ClockTime = 14, Brightness = 2.5, OutdoorAmbient = Color3.fromRGB(128, 128, 128) }
local NIGHT = { ClockTime = 24, Brightness = 1, OutdoorAmbient = Color3.fromRGB(70, 75, 110) }

local change
local function set(day) -- за 10 секунд солнце проходит весь путь
	if change then
		change:Cancel()
	end
	workspace:SetAttribute("IsDay", day)
	change = TweenService:Create(Lighting, TweenInfo.new(10, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), if day then DAY else NIGHT)
	change:Play()
end

local lastPress = 0
api.onInput(function(player, kind, value)
	if player.UserId == game.CreatorId and kind == "button" and value == "DayToggle" and os.clock() - lastPress > 0.4 then
		lastPress = os.clock()
		set(not workspace:GetAttribute("IsDay"))
	end
end)
api.onStop(function()
	change:Cancel()
	workspace:SetAttribute("IsDay", nil)
	for name, value in before do
		Lighting[name] = value
	end
end)
set(false)
return "Наступает ночь"
