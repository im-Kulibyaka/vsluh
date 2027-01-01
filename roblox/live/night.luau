-- Время суток: ползунок DayHour в меню ставит любой час, кнопка DayToggle - день или ночь (действует на всех).
-- Состояние видно другим изменениям в атрибутах workspace.IsDay (с 6 до 18) и DayHour (0..100 - сутки).
local api = ...
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local before = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, OutdoorAmbient = Lighting.OutdoorAmbient }

local hour = Instance.new("NumberValue") -- час, который сейчас на небе
hour.Value = Lighting.ClockTime
local function paint()
	-- 0 ночью, 1 днём, на рассвете и закате плавно
	local sun = math.clamp(math.sin((hour.Value - 6) / 12 * math.pi) / 0.6 + 0.25, 0, 1)
	Lighting.ClockTime = hour.Value % 24
	Lighting.Brightness = 1 + 1.5 * sun
	Lighting.OutdoorAmbient = Color3.fromRGB(70, 75, 110):Lerp(Color3.fromRGB(128, 128, 128), sun)
end
api.connect(hour.Changed, paint)
local change
local goal = 0 -- 0..100
local function set(part, long)
	goal = part
	if change then
		change:Cancel()
	end
	workspace:SetAttribute("DayHour", part)
	workspace:SetAttribute("IsDay", part >= 25 and part < 75)
	change = TweenService:Create(hour, TweenInfo.new(long, Enum.EasingStyle.Sine, if long > 2 then Enum.EasingDirection.InOut else Enum.EasingDirection.Out), { Value = part * 0.24 })
	change:Play()
end

-- Выбор помнится между серверами
local store = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local saved = true
local lastPress = 0
api.onInput(function(player, kind, value)
	if player.UserId ~= game.CreatorId or kind ~= "button" then
		return
	end
	local part = tonumber(value:match("^DayHour=(%d+)$"))
	if part then
		set(math.clamp(part, 0, 100), 0.6)
		saved = false
	elseif value == "DayToggle" and os.clock() - lastPress > 0.4 then
		lastPress = os.clock()
		set(if workspace:GetAttribute("IsDay") then 100 else 58, 10) -- за 10 секунд солнце проходит весь путь
		saved = false
	end
end)
api.onStop(function()
	change:Cancel()
	hour:Destroy()
	workspace:SetAttribute("IsDay", nil)
	workspace:SetAttribute("DayHour", nil)
	for name, value in before do
		Lighting[name] = value
	end
end)
local ok, last = pcall(store.GetAsync, store, "dayHour")
if not ok or type(last) ~= "number" then -- раньше помнился только день или ночь
	local _, day = pcall(store.GetAsync, store, "isDay")
	last = if day == true then 58 else 100
end
set(math.clamp(last, 0, 100), 3)
api.spawn(function()
	while true do
		task.wait(7)
		if not saved then
			saved = pcall(store.SetAsync, store, "dayHour", goal)
		end
	end
end)
return if workspace:GetAttribute("IsDay") then "День" else "Ночь"
