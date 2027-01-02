-- Фоновые звуки: днём птицы, ночью сверчки и тревожный гул, в тумане жуткий ветер, в пещере глухой гул.
-- Звуки лежат в PlayerGui, поэтому каждый слышит своё: в пещере улица приглушена. Переходы плавные.
local api = ...
local TweenService = game:GetService("TweenService")
-- Лицензированная библиотека Roblox (Pro Sound Effects)
local LAYERS = {
	Birds = { id = 9112832288 }, Crickets = { id = 9112764573 }, Night = { id = 9112775175 },
	Fog = { id = 9112775414, speed = 0.85 }, Cave = { id = 9112775901, speed = 0.6 },
	Hum = { id = 9112889082 }, Buzz = { id = 9112823813 }, -- гул и треск ламп в бэкрумс
}

local function levels(player)
	if workspace:GetAttribute("Map") == "rooms" then
		return { Birds = 0, Crickets = 0, Night = 0, Fog = 0, Cave = 0.12, Hum = 0.4, Buzz = 0.07 }
	end
	local day, fog = workspace:GetAttribute("IsDay") == true, workspace:GetAttribute("FogOn") == true
	local cave = math.clamp(player:GetAttribute("CaveLevel") or 0, 0, 1)
	local outside = 1 - 0.85 * cave
	return {
		Birds = if day then (if fog then 0.08 else 0.3) * outside else 0,
		Crickets = if day then 0 else (if fog then 0.12 else 0.28) * outside,
		Night = if day then 0 else 0.22 * outside,
		Fog = if fog then 0.35 * outside else 0,
		Cave = 0.3 * cave, Hum = 0, Buzz = 0,
	}
end

api.eachPlayer(function(player)
	local folder = Instance.new("Folder")
	folder.Name = "Ambient"
	local sounds, goals = {}, {}
	for name, info in LAYERS do
		local item = Instance.new("Sound")
		item.Name, item.SoundId, item.Looped, item.Volume = name, `rbxassetid://{info.id}`, true, 0
		item.PlaybackSpeed, item.Playing, item.Parent = info.speed or 1, true, folder
		sounds[name] = item
	end
	-- Папка в PlayerGui очищается при возрождении, а ScreenGui с ResetOnSpawn = false остаётся
	local holder = Instance.new("ScreenGui")
	holder.Name, holder.ResetOnSpawn = "AmbientSounds", false
	folder.Parent = holder
	api.add(holder, player:WaitForChild("PlayerGui"))
	local function update()
		for name, volume in levels(player) do
			if goals[name] ~= volume then
				goals[name] = volume
				TweenService:Create(sounds[name], TweenInfo.new(3, Enum.EasingStyle.Sine), { Volume = volume }):Play()
			end
		end
	end
	update()
	for _, name in { "IsDay", "FogOn", "Map" } do
		api.connect(workspace:GetAttributeChangedSignal(name), update)
	end
	api.connect(player:GetAttributeChangedSignal("CaveLevel"), update)
end)
return "Фоновые звуки включены"
