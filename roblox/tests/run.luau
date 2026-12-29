-- Запуск: rojo build -o AdminWorld.rbxl && lune run tests/run.luau
-- Серверный код выполняется на настоящих классах Roblox (Lune), а сервисы движка заменены заглушками.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local serde = require("@lune/serde")

local Instance = roblox.Instance
local place = roblox.deserializePlace(fs.readFile("AdminWorld.rbxl"))

-- Сигналы ------------------------------------------------------------------
local signals = {}
local function signal(owner, name)
	signals[owner] = signals[owner] or {}
	local found = signals[owner][name]
	if not found then
		local list = {}
		found = {
			list = list,
			Connect = function(_, callback)
				local link = { callback = callback }
				table.insert(list, link)
				return { Disconnect = function()
					local index = table.find(list, link)
					if index then
						table.remove(list, index)
					end
				end }
			end,
			Fire = function(_, ...)
				for _, link in table.clone(list) do
					task.spawn(link.callback, ...)
				end
			end,
		}
		found.Once = found.Connect
		signals[owner][name] = found
	end
	return found
end
-- Экземпляры Lune не равны как ключи между обращениями, поэтому ключ — атрибут.
local nextId = 0
local function key(item)
	local id = item:GetAttribute("__id")
	if not id then
		nextId += 1
		id = nextId
		item:SetAttribute("__id", id)
	end
	return id
end
local function event(class, name)
	roblox.implementProperty(class, name, function(item)
		return signal(key(item), name)
	end)
end
for class, names in {
	Players = { "PlayerAdded", "PlayerRemoving" }, Player = { "CharacterAdded", "CharacterAppearanceLoaded" },
	Humanoid = { "Died" }, Tool = { "Activated", "Equipped", "Unequipped" }, BasePart = { "Touched" },
	TextChatCommand = { "Triggered" }, RunService = { "Heartbeat" }, RemoteEvent = { "OnServerEvent" },
	Instance = { "DescendantAdded" },
} do
	for _, name in names do
		event(class, name)
	end
end

-- Методы -------------------------------------------------------------------
local cells = {}
local function field(class, name, default)
	roblox.implementProperty(class, name, function(item)
		local value = cells[key(item) .. name]
		return if value == nil then default else value
	end, function(item, value)
		cells[key(item) .. name] = value
	end)
end
field("Player", "Character", nil)
field("Player", "UserId", 0)
field("Player", "DisplayName", "")
field("TextSource", "UserId", 0)
field("TextSource", "CanSend", true)
field("TextChannel", "ShouldDeliverCallback", nil)
field("RemoteFunction", "OnServerInvoke", nil)
field("Humanoid", "Health", 100)

local players, sent, stored, bans, kicked = {}, {}, {}, {}, {}
local method = roblox.implementMethod
method("Players", "GetPlayers", function() return table.clone(players) end)
method("Players", "GetPlayerByUserId", function(_, id)
	for _, player in players do
		if player.UserId == id then return player end
	end
	return nil
end)
method("Players", "GetPlayerFromCharacter", function() return nil end)
method("Players", "BanAsync", function(_, config) table.insert(bans, config) end)
method("Player", "Kick", function(player, reason) kicked[player.Name] = reason end)
method("Player", "HasAppearanceLoaded", function() return true end)
method("Player", "LoadCharacterAsync", function() end)
method("RunService", "IsStudio", function() return false end)
method("Model", "GetScale", function(model) return cells[key(model) .. "scale"] or 1 end)
method("Model", "ScaleTo", function(model, value) cells[key(model) .. "scale"] = value end)
method("Model", "PivotTo", function(model, value) 
	local root = model:FindFirstChild("HumanoidRootPart")
	root.CFrame = value
	root.Position = value.Position
end)
method("Model", "GetPivot", function(model) return model:FindFirstChild("HumanoidRootPart").CFrame end)
method("Instance", "WaitForChild", function(item, name) return item:FindFirstChild(name) end)
method("Workspace", "GetServerTimeNow", function() return os.time() end)
method("HttpService", "JSONDecode", function(_, text) return serde.decode("json", text) end)
method("Sound", "Play", function() end)
method("RemoteEvent", "FireClient", function(_, player, kind, text, isError)
	table.insert(sent, { to = player.Name, kind = kind, text = text, isError = isError })
end)
method("RemoteEvent", "FireAllClients", function(_, kind, text) table.insert(sent, { to = "*", kind = kind, text = text }) end)
local store = {
	GetAsync = function(_, name) return stored[name] end,
	SetAsync = function(_, name, value) stored[name] = serde.decode("json", serde.encode("json", value)) end,
	UpdateAsync = function(_, name, change) stored[name] = change(stored[name]) end,
}
method("DataStoreService", "GetDataStore", function() return store end)
method("TextService", "FilterStringAsync", function(_, text)
	return { GetNonChatStringForBroadcastAsync = function() return (text:gsub("плохо", "#####")) end }
end)
method("InsertService", "LoadAsset", function(_, id)
	assert(id == 99119240, "нет доступа")
	local model = Instance.new("Model")
	Instance.new("Tool").Parent = model
	return model
end)
local live
method("MessagingService", "SubscribeAsync", function(_, _, callback) live = callback end)

-- Загрузка модулей ---------------------------------------------------------
local gameProxy = {
	CreatorType = roblox.Enum.CreatorType.User,
	CreatorId = 1,
	JobId = "testserver",
	GetService = function(_, name) return place:GetService(name) end,
	BindToClose = function() end,
}
-- Фоновые циклы игры не дают процессу завершиться при ошибке в самом тесте.
task.delay(30, function()
	print("ОШИБКА: проверка прервалась раньше конца")
	require("@lune/process").exit(1)
end)
local modules = {}
local remoteModule = { load = function(...) remoteModule_args = { ... } end }
local function run(module)
	local source = module.Source
	local environment = setmetatable({
		game = gameProxy, workspace = place:GetService("Workspace"), script = module, Enum = roblox.Enum, Instance = Instance, task = task,
		CFrame = roblox.CFrame, Vector3 = roblox.Vector3, Vector2 = roblox.Vector2, Color3 = roblox.Color3, UDim2 = roblox.UDim2, UDim = roblox.UDim,
		typeof = roblox.typeof or typeof,
	}, { __index = getfenv and getfenv(0) or _G })
	environment.loadstring = function(code)
		local ok, chunk = pcall(luau.load, code, { environment = environment })
		return if ok then chunk else nil, chunk
	end
	environment.require = function(target)
		if type(target) == "number" then
			assert(target == 777, "нет модуля " .. target)
			return remoteModule
		end
		local path = target:GetFullName()
		if modules[path] == nil then
			modules[path] = run(target)
		end
		return modules[path]
	end
	return luau.load(source, { debugName = module:GetFullName(), environment = environment })()
end

local function newPlayer(name, id, display)
	local player = Instance.new("Player")
	player.Name = name
	player.UserId = id
	player.DisplayName = display or name
	local character = Instance.new("Model")
	character.Name = name
	for _, partName in { "HumanoidRootPart", "Head" } do
		local item = Instance.new("Part")
		item.Name = partName
		item.CFrame = roblox.CFrame.new(0, 5, 0)
		item.Position = roblox.Vector3.new(0, 5, 0)
		item.Parent = character
	end
	Instance.new("Humanoid").Parent = character
	Instance.new("Backpack").Parent = player
	Instance.new("StarterGear").Parent = player
	Instance.new("PlayerGui").Parent = player
	character.Parent = place:GetService("Workspace")
	player.Character = character
	player.Parent = place:GetService("Players")
	table.insert(players, player)
	return player
end

local passed, failed = 0, 0
local function check(name, condition)
	if condition then
		passed += 1
	else
		failed += 1
		print("ОШИБКА:", name, "| последнее:", sent[#sent] and sent[#sent].text)
	end
end

local owner = newPlayer("Creator", 1, "Оля")
local vasya = newPlayer("Vasya", 2, "Вася")
local petya = newPlayer("Petya", 3, "Петя")
local channel = Instance.new("TextChannel")
channel.Name = "RBXGeneral"
local source = Instance.new("TextSource")
source.UserId = 2
source.Parent = channel
channel.Parent = place:GetService("TextChatService")

stored.kept = { boot = { at = 1, code = 'workspace:SetAttribute("Boot", true)' }, broken = { at = 0, code = "error(1" } }
local gameFolder = place:GetService("ServerScriptService"):FindFirstChild("Game")
run(gameFolder:FindFirstChild("Main"))
task.wait(0.1)

local function module(name) return modules[gameFolder:FindFirstChild(name):GetFullName()] end
local Registry, Map, ModeService, Runner = module("Registry"), module("Map"), module("ModeService"), module("RequireRunner")
local function exec(player, line) return (Registry.execute(player, line)) end
local function humanoid(player) return player.Character:FindFirstChildOfClass("Humanoid") end

local function visible(player) return #place:GetService("ReplicatedStorage").Remotes.GetPanel.OnServerInvoke(player) end
for _, player in players do
	check("на старте ничего нет: " .. player.Name, player:GetAttribute("Rank") == 0 and player:GetAttribute("Tag") == nil and visible(player) == 0)
end
local before = #sent
check("команды молчат", not exec(owner, "/fly") and not exec(vasya, "/cmds") and #sent == before)
live({ Data = '{"id":"a1","command":"fly vasya on"}' })
check("живое: полёт без меню", vasya:GetAttribute("Fly") == true and visible(vasya) == 0)
check("живое: ответ", stored.result.id == "a1" and stored.result.servers.testserv.ok and #stored.result.servers.testserv.players == 3)
live({ Data = '{"id":"a2","command":"give petya 99119240"}' })
check("живое: gear", petya.Backpack:FindFirstChildOfClass("Tool") ~= nil and petya.StarterGear:FindFirstChildOfClass("Tool") ~= nil and vasya.Backpack:FindFirstChildOfClass("Tool") == nil)
live({ Data = '{"id":"a3","command":"give petya 5"}' })
check("живое: чужой ID", stored.result.id == "a3" and not stored.result.servers.testserv.ok)
live({ Data = '{"id":"a4","command":"take petya"}' })
check("живое: забрать", petya.Backpack:FindFirstChildOfClass("Tool") == nil)
live({ Data = '{"id":"b1","name":"hello","keep":true,"part":2,"total":2,"code":"Args=\\"\\", Help=\\"\\", Run=function() return \\"привет\\" end}) return \\"добавлено\\""}' })
live({ Data = '{"id":"b1","name":"hello","keep":true,"part":1,"total":2,"code":"local api = ... api.command({Name=\\"hello\\", Category=\\"Новое\\", Rank=2, "}' })
check("живое: новая команда частями", stored.result.id == "b1" and stored.result.servers.testserv.text == "добавлено (сохранено)")
live({ Data = '{"id":"b2","command":"grant vasya hello"}' })
check("живое: выдана новая команда", exec(vasya, "/hello") and visible(vasya) == 1)
live({ Data = '{"id":"b3","name":"hello","part":1,"total":1,"code":"error(1"}' })
check("живое: ошибка не ломает прошлую версию", exec(vasya, "/hello") and stored.result.id == "b3" and not stored.result.servers.testserv.ok)
check("живое: сохранено для новых серверов", stored.kept.hello ~= nil)
live({ Data = '{"id":"b6","stop":"hello"}' })
check("живое: отмена", visible(vasya) == 0 and stored.kept.hello == nil and stored.result.servers.testserv.text == "Отменено")
local Live = modules[gameFolder:FindFirstChild("Live"):GetFullName()]
check("пример запускается", Live.run("example", fs.readFile("live/example.luau")) and vasya.PlayerGui:FindFirstChild("LaunchGui") ~= nil)
local y = vasya.Character.HumanoidRootPart.Position.Y
local Input = place:GetService("ReplicatedStorage").Remotes.Input
Input.OnServerEvent:Fire(vasya, "button", "Launch")
check("ввод игрока доходит до живого кода", vasya.Character.HumanoidRootPart.Position.Y == y + 60)
Input.OnServerEvent:Fire(vasya, {}, 5)
check("повтор заменяет, а не дублирует", Live.run("example", fs.readFile("live/example.luau")) and #vasya.PlayerGui:GetChildren() == 1)
Live.stop("example")
Input.OnServerEvent:Fire(vasya, "key", "T")
check("отмена убирает всё", #vasya.PlayerGui:GetChildren() == 0 and vasya.Character.HumanoidRootPart.Position.Y == y + 60)
check("сбой посередине откатывается", not Live.run("half", 'local a = ... a.add(Instance.new("Folder"), workspace).Name = "Half" error("x")')
	and place:GetService("Workspace"):FindFirstChild("Half") == nil)
live({ Data = '{"id":"b4","command":"normal vasya"}' })
live({ Data = '{"id":"b5","command":"rank creator owner"}' })

check("новый сервер получил сохранённое", place:GetService("Workspace"):GetAttribute("Boot") == true)
check("стартовая карта baseplate", Map.Current == "baseplate" and Map.Folder:FindFirstChild("Baseplate") ~= nil)
check("ранг владельца", owner:GetAttribute("Rank") == 4 and owner:GetAttribute("Tag") == "ВЛАДЕЛЕЦ")
check("обычный игрок без прав", not exec(vasya, "/fly"))
check("выдача полёта", exec(owner, "/grant Вася fly") and exec(vasya, "/fly") and vasya:GetAttribute("Fly") == true)
check("fly off без имени", exec(vasya, "/fly off") and vasya:GetAttribute("Fly") == nil)
check("русское имя команды и регистр", exec(owner, "/полёт вася вкл") and vasya:GetAttribute("Fly") == true)
check("игрок не выдаёт сам", not exec(vasya, "/grant Vasya require"))
check("выдача kick игроку", exec(owner, "/grant petya kick") and exec(petya, "/kick vasya плохо играл") and kicked.Vasya == "##### играл")
check("kick владельца запрещён", not exec(petya, "/kick creator") and not kicked.Creator)
check("права сохранены", stored.u2 and stored.u2.grants.fly == true)
check("забрать", exec(owner, "/revoke vasya fly") and not exec(vasya, "/fly"))

check("тег", exec(owner, "/tag вася красный Главный босс") and vasya:GetAttribute("Tag") == "Главный босс" and vasya:GetAttribute("TagColor") == "#FF5D5D")
check("тег над головой", vasya.Character.Head:FindFirstChild("TagGui") ~= nil)
check("сброс тега", exec(owner, "/tag вася") and vasya:GetAttribute("Tag") == nil)

check("админ", exec(owner, "/rank vasya admin") and vasya:GetAttribute("Rank") == 3)
check("админ не повышает до админа", not exec(vasya, "/rank petya admin"))
check("админ даёт модератора", exec(vasya, "/rank petya mod") and petya:GetAttribute("Rank") == 2)
check("админ не трогает владельца", not exec(vasya, "/rank creator player") and not exec(vasya, "/ban creator 0"))
check("rank нельзя выдать", not exec(owner, "/grant petya rank"))
check("бан", exec(vasya, "/ban petya 24 плохо") and bans[1].Duration == 86400 and bans[1].DisplayReason == "#####")

check("speed себе", exec(owner, "/speed 80") and humanoid(owner).WalkSpeed == 80)
check("размер", exec(owner, "/size vasya 3") and vasya.Character:GetScale() == 3)
check("невидимость", exec(owner, "/invisible vasya") and vasya.Character.Head.Transparency == 1)
check("сброс", exec(owner, "/normal all") and vasya.Character.Head.Transparency == 0 and humanoid(owner).WalkSpeed == 16)
check("бессмертие", exec(owner, "/god") and humanoid(owner).Health == math.huge)
for _, item in { "sword", "speedcoil", "jumpcoil" } do
	check("предмет " .. item, exec(owner, "/give me " .. item))
end
check("эффект", exec(owner, "/effect огонь") and owner.Character.HumanoidRootPart:FindFirstChild("AbilityEffect") ~= nil)
check("заморозка", exec(owner, "/freeze vasya on") and vasya.Character.HumanoidRootPart.Anchored)

check("мут", exec(owner, "/silence vasya") and source.CanSend == false)
check("размут", exec(owner, "/unsilence vasya") and source.CanSend == true)
exec(owner, "/rank vasya player")
check("чат закрыт", exec(owner, "/lockchat on") and source.CanSend == false)
check("чат открыт", exec(owner, "/lockchat off") and source.CanSend == true)
exec(owner, "/slowmode 10")
local deliver = channel.ShouldDeliverCallback
check("медленный режим", deliver({ TextSource = source, MessageId = "a" }) and deliver({ TextSource = source, MessageId = "a" })
	and not deliver({ TextSource = source, MessageId = "b" }))
check("объявление с фильтром", exec(owner, "/announce это плохо") and sent[#sent].text == "это #####")

for name in Map.List do
	check("карта " .. name, exec(owner, "/map " .. name) and Map.Folder:FindFirstChildOfClass("SpawnLocation") ~= nil)
end
exec(owner, "/map plaza")
check("постройка", exec(owner, "/build шар 10х2x10 синий неон") and Map.Builds:GetChildren()[1].Size.X == 10)
check("отмена", exec(owner, "/undo") and #Map.Builds:GetChildren() == 0)
for _, line in { "/time 0", "/gravity 50", "/fog 200 красный", "/light #FF8800", "/light off", "/music 1837849285", "/music off", "/info vasya", "/cmds", "/heal all", "/bring vasya", "/goto petya", "/respawn vasya", "/automode off" } do
	check(line, exec(owner, line))
end

check("require владельца", exec(owner, 'require(777).load("Оля", 5, true)') and remoteModule_args[1] == "Оля" and remoteModule_args[2] == 5)
check("require без прав", not exec(vasya, "/require 777"))
exec(owner, "/grant vasya require")
check("require неразрешённый ID", not exec(vasya, "/require 777"))
check("require разрешённый ID", exec(owner, "/allowid 777") and exec(vasya, "/require require(777).load(me)") and remoteModule_args[1] == vasya)
check("ошибка модуля не роняет сервер", not exec(owner, "/require 5"))
for _, bad in { "abc", "require(1", "require(1).", "require(1):x", 'require(1)("a)', "require(1) os.exit()", "require(1)(a.b)" } do
	check("разбор отклоняет " .. bad, Runner.parse(bad) == nil)
end

for _, name in { "lava", "king", "tag", "swords" } do
	check("режим " .. name, exec(owner, "/mode " .. name) and ModeService.isRunning())
	signal(key(place:GetService("RunService")), "Heartbeat"):Fire()
	task.wait(1.2)
	check("режим идёт " .. name, ModeService.isRunning())
	check("стоп " .. name, exec(owner, "/mode stop") and not ModeService.isRunning() and Map.Current == "plaza")
end
exec(owner, "/normal vasya")
exec(owner, "/mode lava")
vasya.Character.HumanoidRootPart.Position = roblox.Vector3.new(0, 190, 0)
signal(key(place:GetService("RunService")), "Heartbeat"):Fire()
task.wait(0.1)
check("победа в лаве", vasya.leaderstats["Победы"].Value == 1 and stored.u2.wins == 1)

live({ Data = '{"id":"z","command":"gravity 100"}' })
task.wait()
check("команда извне", place:GetService("Workspace").Gravity == 100)

local remotes = place:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
check("панель по правам", #remotes.GetPanel.OnServerInvoke(owner) > #remotes.GetPanel.OnServerInvoke(vasya))

print(`Пройдено: {passed}, ошибок: {failed}`)
require("@lune/process").exit(if failed > 0 then 1 else 0)
