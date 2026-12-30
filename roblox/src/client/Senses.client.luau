-- Личное восприятие игрока. Сервер присылает только данные, код с него здесь не исполняется.
--   Remotes.View: свои настройки света и тумана, видимые одному игроку; пустая таблица возвращает общие.
--   Атрибуты игрока: MuteSteps (заглушить обычные шаги), AnimSpeed (темп ходьбы, 1 — обычный).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local viewRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("View") :: RemoteEvent

local ALLOWED = {
	FogStart = "number", FogEnd = "number", Brightness = "number", ExposureCompensation = "number",
	FogColor = "Color3", Ambient = "Color3", OutdoorAmbient = "Color3",
}
local lighting = Lighting :: any
local wanted: { [string]: any } = {}
local shared: { [string]: any } = {} -- общее значение, чтобы вернуть его потом
local hidden: { [string]: boolean } = {}
local applying = false

local function apply(name: string)
	applying = true
	lighting[name] = wanted[name]
	applying = false
end
for name in ALLOWED do
	-- Сервер поменял общий туман: запоминаем новое значение, но у игрока остаётся своё.
	Lighting:GetPropertyChangedSignal(name):Connect(function()
		if not applying and wanted[name] ~= nil and lighting[name] ~= wanted[name] then
			shared[name] = lighting[name]
			apply(name)
		end
	end)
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
	for name, value in shared do
		wanted[name] = nil
		lighting[name] = value
	end
	table.clear(shared)
	table.clear(hidden)
	for name, kind in ALLOWED do
		if typeof(settings[name]) == kind then
			shared[name] = lighting[name]
			wanted[name] = settings[name]
			apply(name)
		end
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
