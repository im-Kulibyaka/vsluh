-- Личное восприятие игрока. Сервер присылает только данные, код с него здесь не исполняется.
--   Remotes.View: свои настройки света и тумана, видимые одному игроку; пустая таблица возвращает общие.
--   Атрибуты игрока: MuteSteps (заглушить обычные шаги), AnimSpeed (темп ходьбы, 1 — обычный).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Report = require(script.Parent:WaitForChild("Gait")) :: any -- сюда же пишет показания тело, читает Report
local viewRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("View") :: RemoteEvent

local ALLOWED = {
	FogStart = "number", FogEnd = "number", Brightness = "number", ExposureCompensation = "number",
	FogColor = "Color3", Ambient = "Color3", OutdoorAmbient = "Color3",
}
local lighting = Lighting :: any
local wanted: { [string]: any } = {}
local shared: { [string]: any } = {} -- общее значение с сервера
local placed: { [string]: any } = {} -- что последним поставили сами
local hidden: { [string]: boolean } = {}
local applying = false
local Land = require(ReplicatedStorage:WaitForChild("Land")) :: any
local deep = 0 -- 1 под землёй: там туман непроглядный всегда, у всех и при любых настройках
local BURIED = { FogStart = 0, FogEnd = 13, FogColor = Color3.fromRGB(16, 15, 15) }
local clear = 0 -- 0 в гуще тумана .. 1 над ним, см. ниже

local lit = 0 -- 1, когда игрок светит фонарём туда, куда смотрит: свет раздвигает туман

local CLEAR_VIEW = 9000
-- Поля строятся вокруг игроков, поэтому даль на них всегда уходит в дымку: края построенного не видно
local HAZE = 1250
local function hazy(): boolean
	return Land.fields() and (workspace:GetAttribute("FogAmount") or 0) :: any <= 0
end
-- В комнатах ни солнца, ни неба. Темнота привязана к месту, а не к камере: там, где лампы не горят, над потолком лежит крыша
-- (Rooms.client), под ней движок берёт Ambient, а под остальным потолком, который тени не даёт, - OutdoorAmbient.
-- Дымка в темноте тоже тёмная, её цвет зависит от того, где камера (gloom)
local DIM = Color3.fromRGB(15, 14, 11)
local INDOOR = {
	Brightness = 0, ExposureCompensation = 0, Ambient = DIM, OutdoorAmbient = Color3.fromRGB(128, 120, 92), FogColor = Color3.fromRGB(146, 135, 82),
}
-- У карты Kane Pixels обои и пол темнее, поэтому общий свет там сильнее; ползунком ламп он меняется от темноты до WHITE
local GOLDEN = { OutdoorAmbient = Color3.fromRGB(182, 174, 140), FogColor = Color3.fromRGB(178, 163, 100) }
local WHITE = { OutdoorAmbient = Color3.fromRGB(255, 250, 222), FogColor = Color3.fromRGB(236, 222, 160) }
local DARK = { OutdoorAmbient = DIM, FogColor = Color3.fromRGB(9, 8, 6) }
local function golden(): boolean
	return (Land.rooms() or 0) >= 65536 or Land.ready() == 2
end
-- «Мглистый лог»: ночью чёрный редкий туман, за сотней шагов не видно ничего, вблизи еле различимо; в Мгле ещё ближе. Вечером серые сумерки
local DUSK = { FogStart = 20, FogEnd = 300, FogColor = Color3.fromRGB(46, 51, 58), Ambient = Color3.fromRGB(30, 33, 40), OutdoorAmbient = Color3.fromRGB(92, 98, 110), Brightness = 0.7, ExposureCompensation = 0 }
local DEEP_NIGHT = { FogStart = 10, FogEnd = 100, FogColor = Color3.fromRGB(2, 3, 4), Ambient = Color3.fromRGB(12, 14, 18), OutdoorAmbient = Color3.fromRGB(50, 57, 70), Brightness = 0.25, ExposureCompensation = 0 }
local MURK = { FogStart = 2, FogEnd = 52 }
local dark, murk = 0, 0 -- 0 вечер .. 1 ночь; 1 - пришла Мгла
local ROOM_VIEW, ROOM_CLEAR = 250, 110 -- где дымка кончается и откуда начинается: ближе тёмные места видны как есть
local gloom = 0
local function apply(name: string)
	local value = if wanted[name] ~= nil then wanted[name] else shared[name]
	if Land.rooms() and wanted[name] == nil and INDOOR[name] then
		value = if golden() and GOLDEN[name] then GOLDEN[name] else INDOOR[name]
		if DARK[name] then
			local glow = Land.glow()
			value = if glow < 1 then DARK[name]:Lerp(value, glow) else value:Lerp(WHITE[name], glow - 1)
		end
		if name == "FogColor" then
			value = value:Lerp(DARK.FogColor, gloom)
		elseif name == "ExposureCompensation" then
			value += math.max(Land.glow() - 1, 0) * 0.6
		end
	end
	if Land.valley() and wanted[name] == nil and DUSK[name] then
		local from, to = DUSK[name], DEEP_NIGHT[name]
		if typeof(from) == "Color3" then
			value = from:Lerp(to, dark)
		elseif name == "FogEnd" then
			value = from * (to / from) ^ dark -- туман подходит равномерно на глаз
		else
			value = from + (to - from) * dark
		end
		if MURK[name] then
			value += (MURK[name] - value) * murk
		end
	end
	if name == "FogEnd" and clear > 0 and value < CLEAR_VIEW then
		value *= (CLEAR_VIEW / value) ^ clear
	end
	if name == "FogStart" and Land.rooms() and wanted[name] == nil then
		value = ROOM_CLEAR
	elseif name == "FogEnd" and Land.fields() then
		value = math.min(value, if Land.rooms() then ROOM_VIEW else HAZE)
	elseif name == "FogColor" and wanted.FogColor == nil and hazy() and not Land.rooms() then
		value = workspace:GetAttribute("FogTint") or if workspace:GetAttribute("IsDay") then Color3.fromRGB(150, 156, 164) else Color3.fromRGB(38, 41, 49)
	end
	if name == "FogEnd" and lit > 0 and not Land.valley() then -- слабый фонарь лога чёрный туман не раздвигает
		value += (70 + value * 1.2) * lit * Land.lamp(workspace:GetAttribute("LampClear"))
	end
	if deep > 0 and BURIED[name] ~= nil then
		value = if name == "FogColor" then value:Lerp(BURIED.FogColor, deep)
			elseif name == "FogEnd" then math.min(value, value * (BURIED.FogEnd / math.max(value, 1)) ^ deep)
			else value * (1 - deep)
	end
	applying = true -- сигнал об изменении может прийти прямо во время записи
	lighting[name] = value
	placed[name] = lighting[name]
	applying = false
end
for name in ALLOWED do
	-- Сервер поменял общий туман: запоминаем новое значение, но у игрока остаётся своё.
	shared[name] = lighting[name]
	Lighting:GetPropertyChangedSignal(name):Connect(function()
		if not applying and lighting[name] ~= placed[name] then
			shared[name] = lighting[name]
			if wanted[name] ~= nil or name == "FogEnd" and (clear > 0 or lit > 0) or deep > 0 or Land.fields() or Land.valley() then
				apply(name)
			end
		end
	end)
end

for _, name in { "Map", "MapSeed", "FogAmount", "IsDay", "FogTint", "KaneLight" } do
	workspace:GetAttributeChangedSignal(name):Connect(function()
		Land.refresh()
		for item in ALLOWED do
			apply(item)
		end
	end)
end
if Land.fields() or Land.valley() then
	for item in ALLOWED do
		apply(item)
	end
end

local function particles(item: Instance)
	if item:IsA("ParticleEmitter") and item.Parent then
		if hidden[item.Parent.Name] then
			item.Enabled = false
			item:Clear()
			item:SetAttribute("HiddenHere", true)
		elseif item:GetAttribute("HiddenHere") then
			item.Enabled = true
			item:SetAttribute("HiddenHere", nil)
		end
	end
end
workspace.DescendantAdded:Connect(function(item)
	if next(hidden) then
		particles(item)
	end
end)

viewRemote.OnClientEvent:Connect(function(settings: { [string]: any })
	table.clear(wanted)
	table.clear(hidden)
	for name, kind in ALLOWED do
		if typeof(settings[name]) == kind then
			wanted[name] = settings[name]
		end
		apply(name)
	end
	if type(settings.HideParticles) == "table" then
		for _, name in settings.HideParticles do
			hidden[name] = true
		end
	end
	for _, item in workspace:GetDescendants() do
		particles(item)
	end
end)

-- Высота тумана: внизу густой, к отметке FogTop плавно сходит в чистый воздух. Сверху видно лежащую пелену:
-- это несколько полупрозрачных слоёв, каждый проявляется, когда камера поднимается над ним.
local LAYERS = { { 0.12, 0.5 }, { 0.3, 0.42 }, { 0.5, 0.32 }, { 0.7, 0.22 }, { 0.9, 0.12 } } -- { доля высоты, плотность }
local sheets: { { parts: { BasePart }, high: number, thick: number } } = {}
local function sheet()
	local folder = Instance.new("Folder")
	folder.Name = "FogSheets"
	for _, info in LAYERS do
		local parts = {}
		for _, x in { -2048, 0, 2048 } do
			for _, z in { -2048, 0, 2048 } do
				local part = Instance.new("Part")
				part.Anchored, part.CastShadow = true, false
				part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
				part.Material, part.Transparency = Enum.Material.Neon, 1
				part.Size, part.Position = Vector3.new(2048, 0.2, 2048), Vector3.new(x, 0, z)
				part:SetAttribute("X", x)
				part:SetAttribute("Z", z)
				part.Parent = folder
				table.insert(parts, part)
			end
		end
		table.insert(sheets, { parts = parts, high = info[1], thick = info[2] })
	end
	folder.Parent = workspace
end
local function smooth(value: number): number
	value = math.clamp(value, 0, 1)
	return value * value * (3 - 2 * value)
end
-- Коробка цвета тумана вокруг камеры: из ямы не видно неба
local walls: { BasePart } = {}
local function burrow(at: Vector3)
	local now = Land.deep(at)
	if math.abs(now - deep) > 0.002 or (now == 0 or now == 1) and now ~= deep then
		deep = now
		for name in BURIED do
			apply(name)
		end
	end
	if deep > 0 and #walls == 0 then
		for _, way in Enum.NormalId:GetEnumItems() do
			local side = Vector3.fromNormalId(way)
			local part = Instance.new("Part")
			part.Name, part.Anchored, part.CastShadow = "DeepFog", true, false
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.Material, part.Size = Enum.Material.SmoothPlastic, Vector3.one * 82 - side:Abs() * 81
			part:SetAttribute("Side", side * 40)
			table.insert(walls, part)
		end
	end
	for _, part in walls do
		part.Parent = if deep > 0 then workspace.CurrentCamera else nil
		part.Position, part.Transparency, part.Color = at + part:GetAttribute("Side") :: any, 1 - deep, Lighting.FogColor
	end
	Report.deep = math.round(deep * 100) / 100
end
-- В логе туман закрывает и небо: вокруг камеры коробка его цвета сразу за краем видимости
local shroud: { BasePart } = {}
local function cover(eye: Vector3, delta: number)
	local here = Land.valley()
	if here then
		local stage = workspace:GetAttribute("MgletsOn") or 0
		local wantDark, wantMurk = if stage :: any > 0 or workspace:GetAttribute("ValleyNight") then 1 else 0, if stage == 2 then 1 else 0
		if dark ~= wantDark or murk ~= wantMurk then
			dark += math.clamp(wantDark - dark, -delta / 14, delta / 14)
			murk += math.clamp(wantMurk - murk, -delta / 9, delta / 9)
			for item in DUSK do
				apply(item)
			end
		end
		Report.veil = 1
	end
	if here and #shroud == 0 then
		for _, way in Enum.NormalId:GetEnumItems() do
			local part = Instance.new("Part")
			part.Name, part.Anchored, part.CastShadow, part.Material = "Shroud", true, false, Enum.Material.SmoothPlastic
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part:SetAttribute("Side", Vector3.fromNormalId(way))
			table.insert(shroud, part)
		end
	end
	local far = Lighting.FogEnd * 1.12 + 6
	for _, part in shroud do
		part.Parent = if here then workspace.CurrentCamera else nil
		if here then
			local side = part:GetAttribute("Side") :: any
			part.Size, part.Position, part.Color = Vector3.one * far * 2 - side:Abs() * (far * 2 - 1), eye + side * far, Lighting.FogColor
		end
	end
end
-- Коробка тумана и его слои стоят вокруг начала карты, а поля бесконечные: там они едут за камерой
local homes: { [BasePart]: Vector3 } = {}
local shift, moved = Vector3.zero, nil :: Instance?
local function follow(eye: Vector3)
	local now = if Land.fields() then Vector3.new(math.round(eye.X / 512), 0, math.round(eye.Z / 512)) * 512 else Vector3.zero
	local shell = workspace:FindFirstChild("FogShell")
	if now == shift and shell == moved then
		return
	end
	if shell ~= moved then
		table.clear(homes)
	end
	shift, moved = now, shell
	for _, part in if shell then shell:GetChildren() else {} do
		local side = part :: BasePart
		homes[side] = homes[side] or side.Position
		side.Position = homes[side] + shift
	end
end
-- Фонарь в руках включён - туман впереди редеет, а клубы вокруг игрока тают. Вдоль узкого луча видно
-- дальше, чем в стороне от него; фонарь, который светит во все стороны, действует везде одинаково. Чужой фонарь рядом помогает слабее. Под землёй не действует.
workspace:GetAttributeChangedSignal("LampClear"):Connect(function()
	if lit > 0 then
		apply("FogEnd")
	end
end)
local melted: { [ParticleEmitter]: boolean } = {}
local function lamp(delta: number)
	if Land.valley() then -- слабый фонарь лога чёрный туман не раздвигает
		lit = 0
		return
	end
	local look = (workspace.CurrentCamera :: Camera).CFrame.LookVector
	local mine = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local goal = 0
	for _, other in if mine then Players:GetPlayers() else {} do
		local tool = other.Character and other.Character:FindFirstChild("Фонарик")
		local lens = tool and tool:FindFirstChild("Lens") :: BasePart?
		local beam = lens and lens:FindFirstChildOfClass("SpotLight")
		local bulb = lens and lens:FindFirstChildOfClass("PointLight")
		if lens and bulb and bulb.Enabled then
			local aim = if beam then 0.5 + 0.5 * smooth((look:Dot(lens.CFrame.LookVector) + 0.1) / 0.8) else 1
			local close = if other == player then 1 else 0.6 * smooth(1 - (lens.Position - (mine :: BasePart).Position).Magnitude / 45)
			goal = math.max(goal, aim * close)
		end
	end
	if lit == goal then
		return
	end
	local before = lit
	lit += math.clamp(goal - lit, -delta * 1.4, delta * 1.4)
	apply("FogEnd")
	if (before > 0.3) == (lit > 0.3) then
		return
	end
	for item in melted do
		item.Enabled = true
	end
	table.clear(melted)
	if lit > 0.3 then
		for _, name in { "Mist", "HighMist" } do
			for _, item in workspace:GetDescendants() do
				local puff = item.Name == name and item:FindFirstChildOfClass("ParticleEmitter")
				if puff and puff.Enabled and ((item :: BasePart).Position - (mine :: BasePart).Position).Magnitude < 60 then
					puff.Enabled = false
					puff:Clear()
					melted[puff] = true
				end
			end
		end
	end
end
RunService:BindToRenderStep("FogHeight", Enum.RenderPriority.Camera.Value + 5, function(delta)
	Report.veil = math.max((workspace:GetAttribute("FogAmount") or 0) :: any * (1 - clear), deep) -- закрыто ли небо: Sky
	if Land.rooms() then
		Report.veil = 1
		if math.abs((Report.gloom or 0) - gloom) > 0.004 then
			gloom = Report.gloom
			apply("FogColor")
		end
	end
	local top, amount = workspace:GetAttribute("FogTop"), workspace:GetAttribute("FogAmount") or 0
	local eye = (workspace.CurrentCamera :: Camera).CFrame.Position
	local high = eye.Y
	burrow(eye)
	cover(eye, delta)
	lamp(delta)
	follow(eye)
	local now = if type(top) == "number" and amount > 0 and not Land.rooms() and not Land.valley() then smooth((high / top - 0.25) / 0.85) else 0
	if now == 0 and clear == 0 then
		return
	end
	if #sheets == 0 then
		sheet()
	end
	if math.abs(now - clear) > 0.002 or (now == 0 or now == 1) and now ~= clear then
		clear = now
		apply("FogEnd")
	end
	local color, force = Lighting.FogColor, amount * math.clamp((workspace:GetAttribute("FogPower") or 74) / 74, 0.25, 1.2)
	for _, item in sheets do
		local level = (top or 0) * item.high
		local shown = 1 - math.min(item.thick * force, 0.9) * smooth((high - level) / math.max((top or 0) * 0.35, 6))
		for _, part in item.parts do
			part.Transparency, part.Color = shown, color
			part.Position = Vector3.new(part:GetAttribute("X") :: any + shift.X, level, part:GetAttribute("Z") :: any + shift.Z)
		end
	end
	-- Коробка-пелена вокруг карты сверху не нужна: открывает небо
	local shell = workspace:FindFirstChild("FogShell")
	for _, part in if shell then shell:GetChildren() else {} do
		(part :: BasePart).LocalTransparencyModifier = clear
	end
	Report.fog = `верх {math.round(top or 0)} камера {math.round(high)} чисто {math.round(clear * 100)}% вид {math.round(Lighting.FogEnd)}`
end)

local volumes: { [any]: number } = {}
local speeds: { [AnimationTrack]: number } = {}
RunService.Heartbeat:Connect(function()
	for _, other in Players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		local steps: any = root and root:FindFirstChild("Running")
		if steps and (steps:IsA("Sound") or steps:IsA("AudioPlayer")) then
			if other:GetAttribute("MuteSteps") then
				if steps.Volume > 0 then
					volumes[steps] = steps.Volume
					steps.Volume = 0
				end
			elseif volumes[steps] then
				steps.Volume = volumes[steps]
				volumes[steps] = nil
			end
		end
	end
	local rate = player:GetAttribute("AnimSpeed")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if type(rate) ~= "number" or not animator then
		table.clear(speeds)
		return
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		-- Стандартный Animate сам меняет скорость шага; замедляем каждое новое значение один раз.
		if track.Priority == Enum.AnimationPriority.Core and math.abs(track.Speed - (speeds[track] or -1)) > 0.001 then
			local slowed = track.Speed * math.clamp(rate, 0.1, 5)
			track:AdjustSpeed(slowed)
			speeds[track] = track.Speed
		end
	end
end)
