-- Время суток и небо: ползунок DayHour в меню ставит любой час, кнопка DayToggle - следующее время: рассвет, день, закат, ночь
-- (действует на всех). Краски неба для каждого часа в таблице KEYS; сервер красит свет, а небо, дымку и облака рисует
-- устройство (src/client/Sky) по атрибутам ReplicatedStorage.SkyNow: в густом тумане и под землёй они не нужны.
-- Состояние видно другим изменениям в атрибутах workspace: IsDay (с 6 до 18), DayHour (0..100 - сутки), DayPhase, FogTint.
local api = ...
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local before = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, OutdoorAmbient = Lighting.OutdoorAmbient, ColorShift_Top = Lighting.ColorShift_Top }

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
-- Light и Shade - яркость и цвет теней, Sun - оттенок солнечного света; Air, Away, Glare, Haze, Density - дымка у солнца и напротив;
-- Cloud, Cover - облака; Fog - цвет тумана; Tint, Color - оттенок и сочность картинки; Rays - лучи солнца
local NIGHT = {
	Light = 1, Shade = rgb(70, 75, 110), Sun = rgb(0, 0, 0), Air = rgb(62, 74, 112), Away = rgb(18, 22, 42), Glare = 0, Haze = 0.7, Density = 0.27,
	Cloud = rgb(58, 64, 88), Cover = 0.45, Fog = rgb(38, 41, 49), Tint = rgb(228, 234, 255), Color = -0.04, Rays = 0,
}
local DAY = {
	Light = 2.5, Shade = rgb(128, 128, 128), Sun = rgb(0, 0, 0), Air = rgb(199, 212, 228), Away = rgb(106, 128, 158), Glare = 0.2, Haze = 1.1, Density = 0.3,
	Cloud = rgb(255, 255, 255), Cover = 0.52, Fog = rgb(150, 156, 164), Tint = rgb(255, 255, 255), Color = 0.06, Rays = 0.04,
}
local KEYS = {
	{ 0, NIGHT }, { 4.5, NIGHT },
	{ 5.4, { -- небо светлеет
		Light = 1, Shade = rgb(92, 88, 122), Sun = rgb(0, 0, 0), Air = rgb(122, 106, 142), Away = rgb(66, 52, 88), Glare = 1.5, Haze = 1.6, Density = 0.31,
		Cloud = rgb(150, 122, 142), Cover = 0.5, Fog = rgb(74, 70, 84), Tint = rgb(246, 240, 255), Color = 0.02, Rays = 0,
	} },
	{ 6.3, { -- рассвет: розовый и золотой
		Light = 1.7, Shade = rgb(124, 108, 114), Sun = rgb(70, 38, 20), Air = rgb(240, 180, 148), Away = rgb(150, 88, 98), Glare = 5, Haze = 2.2, Density = 0.34,
		Cloud = rgb(255, 196, 178), Cover = 0.55, Fog = rgb(138, 116, 114), Tint = rgb(255, 242, 232), Color = 0.1, Rays = 0.12,
	} },
	{ 7.6, {
		Light = 2.2, Shade = rgb(128, 122, 120), Sun = rgb(38, 24, 10), Air = rgb(216, 206, 196), Away = rgb(130, 124, 132), Glare = 1.2, Haze = 1.6, Density = 0.32,
		Cloud = rgb(255, 240, 228), Cover = 0.54, Fog = rgb(152, 149, 150), Tint = rgb(255, 250, 244), Color = 0.08, Rays = 0.08,
	} },
	{ 10, DAY }, { 14.8, DAY },
	{ 16.6, { -- золотой час
		Light = 2.3, Shade = rgb(130, 122, 114), Sun = rgb(48, 28, 6), Air = rgb(234, 208, 168), Away = rgb(150, 120, 96), Glare = 2.2, Haze = 1.7, Density = 0.32,
		Cloud = rgb(255, 232, 202), Cover = 0.54, Fog = rgb(156, 144, 128), Tint = rgb(255, 246, 232), Color = 0.1, Rays = 0.1,
	} },
	{ 17.7, { -- закат: оранжевый у солнца, багровый напротив
		Light = 1.8, Shade = rgb(126, 100, 98), Sun = rgb(96, 44, 12), Air = rgb(255, 152, 92), Away = rgb(172, 64, 62), Glare = 8, Haze = 2.6, Density = 0.36,
		Cloud = rgb(255, 158, 118), Cover = 0.58, Fog = rgb(140, 98, 78), Tint = rgb(255, 238, 222), Color = 0.14, Rays = 0.16,
	} },
	{ 18.6, { -- сумерки: лиловые
		Light = 1.1, Shade = rgb(98, 82, 118), Sun = rgb(0, 0, 0), Air = rgb(156, 94, 128), Away = rgb(70, 46, 98), Glare = 3, Haze = 2, Density = 0.32,
		Cloud = rgb(142, 94, 122), Cover = 0.52, Fog = rgb(78, 64, 80), Tint = rgb(248, 238, 255), Color = 0.06, Rays = 0,
	} },
	{ 19.8, NIGHT }, { 24, NIGHT },
}
local sky = Instance.new("Configuration")
sky.Name = "SkyNow"
local function mix(at)
	local index = 2
	while KEYS[index][1] < at do
		index += 1
	end
	local a, b = KEYS[index - 1], KEYS[index]
	local part = (at - a[1]) / (b[1] - a[1])
	part = part * part * (3 - 2 * part)
	local now = {}
	for name, value in a[2] do
		now[name] = if typeof(value) == "Color3" then value:Lerp(b[2][name], part) else value + (b[2][name] - value) * part
	end
	return now
end
local hour = Instance.new("NumberValue") -- час, который сейчас на небе; больше 24 - уже следующие сутки
hour.Value = Lighting.ClockTime
local painted = 0
local function paint(force)
	if not force and os.clock() - painted < 1 / 25 then
		return
	end
	painted = os.clock()
	local at = hour.Value % 24
	local now = mix(at)
	Lighting.ClockTime, Lighting.Brightness, Lighting.OutdoorAmbient, Lighting.ColorShift_Top = at, now.Light, now.Shade, now.Sun
	workspace:SetAttribute("FogTint", now.Fog)
	for name, value in now do
		sky:SetAttribute(name, value)
	end
end
paint(true)
api.add(sky, game:GetService("ReplicatedStorage"))
api.connect(hour.Changed, function()
	paint(false)
end)
local change
local goal = 0 -- 0..100
local PHASES = { { 0, "Ночь" }, { 21, "Рассвет" }, { 32, "День" }, { 69, "Закат" }, { 82, "Ночь" } } -- с какой доли суток
local STOPS = { ["Рассвет"] = 58, ["День"] = 74, ["Закат"] = 100, ["Ночь"] = 26 } -- куда переводит кнопка из этого времени
local function phase()
	local name
	for _, info in PHASES do
		name = if goal >= info[1] then info[2] else name
	end
	return name
end
local function set(part, long)
	goal = part
	if change then
		change:Cancel()
	end
	workspace:SetAttribute("DayHour", part)
	workspace:SetAttribute("IsDay", part >= 25 and part < 75)
	workspace:SetAttribute("DayPhase", phase())
	local target = part * 0.24
	hour.Value %= 24
	if long > 2 and target < hour.Value then
		target += 24 -- солнце всегда идёт вперёд
	elseif long <= 2 and math.abs(target - hour.Value) > 12 then
		target += if target > hour.Value then -24 else 24 -- через полночь, а не через весь день
	end
	change = TweenService:Create(hour, TweenInfo.new(long, Enum.EasingStyle.Sine, if long > 2 then Enum.EasingDirection.InOut else Enum.EasingDirection.Out), { Value = target })
	change.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			paint(true)
		end
	end)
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
	local part = tonumber(value:match("^DayHour=(%d+%.?%d*)$"))
	if part then
		set(math.clamp(part, 0, 100), 0.6)
		saved = false
	elseif value == "HourBack" or value == "HourNext" then -- на пять минут назад или вперёд
		local minutes = math.round(goal * 14.4 / 5) * 5 + (if value == "HourNext" then 5 else -5)
		set(minutes % 1440 / 14.4, 0.4)
		saved = false
	elseif value == "DayToggle" and os.clock() - lastPress > 0.4 then
		lastPress = os.clock()
		set(STOPS[phase()], 10) -- за 10 секунд солнце проходит весь путь
		saved = false
	end
end)
api.onStop(function()
	change:Cancel()
	hour:Destroy()
	workspace:SetAttribute("IsDay", nil)
	workspace:SetAttribute("DayHour", nil)
	workspace:SetAttribute("DayPhase", nil)
	workspace:SetAttribute("FogTint", nil)
	for name, value in before do
		Lighting[name] = value
	end
end)
-- Режим «Мглистый лог» ведёт время сам; выбор владельца при этом не переписывается и возвращается, когда карту сменили
local own
api.connect(workspace:GetAttributeChangedSignal("HourAsk"), function()
	local part = workspace:GetAttribute("HourAsk")
	if type(part) == "number" then
		own = own or goal
		set(math.clamp(part, 0, 100), 8)
	elseif own then
		set(own, 8)
		own = nil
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
			saved = true -- до записи: она долгая, и за это время ползунок могут сдвинуть снова
			saved = pcall(store.SetAsync, store, "dayHour", goal) and saved
		end
	end
end)
return phase()
