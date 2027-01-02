-- HD Admin (официальная модель ForeverHD, 857927023) только для владельца игры: у него роль Owner и все команды,
-- у остальных нет ни команд, ни значка. Саму модель не меняем и у себя не храним: грузим её из Roblox и настраиваем
-- через Config, как разрешает лицензия. Модель должна быть в инвентаре владельца.
-- Выключить на ходу нельзя: команды пропадут на новом сервере.
local api = ...
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local InsertService = game:GetService("InsertService")
local MODEL, NAME = 857927023, "HD Admin"
local running = ServerStorage:FindFirstChild(NAME) ~= nil or ServerScriptService:FindFirstChild(NAME) ~= nil

-- Таблицы настроек общие для всех, кто их подключит, поэтому правим их до запуска
local function restrict(config)
	for _, item in config.Roles:GetChildren() do
		local role = require(item)
		if item.Name ~= "Owner" then
			for key in role do
				if key:match("^giveTo") and key ~= "giveToEveryone" then
					role[key] = nil
				end
			end
		end
		if item.Name == "Player" then
			role.inheritCommandsWithTags, role.mayViewPages = {}, {}
			role.mayViewIcon, role.mayEditSettingsYou = "None", false
			role.promptAll, role.promptWarnings, role.promptWelcome = false, false, false
			role.permitTargetingOthers, role.permitMultipleTargets = false, false
		elseif item.Name ~= "Owner" then
			role.giveToEveryone = nil
		end
	end
	local system = require(config.Settings).SystemSettings
	system.ChartsNotice = false -- окно «Join the HD Admin…» с просьбой включить HTTP
	system.DisableBoosterBundles = true -- не предлагать игрокам купить команды
end

local function start()
	local model, problem
	for attempt = 1, 6 do -- Roblox иногда отказывает с первого раза
		local ok, result = pcall(InsertService.LoadAsset, InsertService, MODEL)
		if ok then
			model = result
			break
		end
		problem = result
		task.wait(attempt)
	end
	local admin = model and model:FindFirstChild(NAME)
	if not admin then
		return false, problem or "в модели нет папки HD Admin"
	end
	local ok, reason = pcall(restrict, admin.Config)
	if not ok then
		model:Destroy()
		return false, reason -- без ограничений не запускаем: команды достались бы всем
	end
	admin.Parent = ServerScriptService
	model:Destroy()
	return true
end

-- Скрытая роль Booster достаётся тем, кто где-либо купил набор у автора HD Admin, поэтому чужим команды ещё и запрещаем
local function guard()
	local server = require(ServerScriptService:WaitForChild(NAME):WaitForChild("Core"):WaitForChild("ServerAPI"))
	api.eachPlayer(function(player)
		if player.UserId == game.CreatorId then
			return
		end
		api.spawn(function()
			server.disableCommands(player)
			server.getRolesAsync(player) -- ждёт, пока загрузятся данные игрока; повторяем, чтобы они не вернули доступ
			if player.Parent then
				server.disableCommands(player)
				player:SetAttribute("HdBlocked", true)
			end
		end)
	end)
end

-- Окно «Join the HD Admin...» открывается по сигналу PromptJoinGroup. Вместо него игрокам достаётся пустышка с тем же
-- именем: остальное продолжает работать, а окно не появляется
local function hush(item)
	if item.Name == "PromptJoinGroup" and item:IsA("RemoteEvent") and not item:GetAttribute("Muted") then
		task.defer(function()
			local place = item.Parent
			if place then
				local mute = Instance.new("RemoteEvent")
				mute.Name = item.Name
				mute:SetAttribute("Muted", true)
				item.Parent = nil
				mute.Parent = place
			end
		end)
	end
end
local shared = game:GetService("ReplicatedStorage")
api.connect(shared.DescendantAdded, hush)
for _, item in shared:GetDescendants() do
	hush(item)
end

api.spawn(function()
	local ok, problem = true, nil
	if not running then
		ok, problem = start()
	end
	workspace:SetAttribute("HdAdmin", if ok then "запущен" else `не запущен: {problem}`)
	if not ok then
		warn("[HD Admin]", problem)
		return
	end
	guard()
end)
return if running then "HD Admin уже работает" else "HD Admin запускается"
