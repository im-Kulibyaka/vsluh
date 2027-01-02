-- Запуск: rojo build -o kulibyaka-basplate.rbxl && lune run tests/run.luau
-- Серверный код выполняется на настоящих классах Roblox (Lune), а сервисы движка заменены заглушками.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local serde = require("@lune/serde")

local Instance = roblox.Instance
local place = roblox.deserializePlace(fs.readFile("kulibyaka-basplate.rbxl"))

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
		print("ОШИБКА:", name, "| ответ:", stored.result and stored.result.servers.testserv.text)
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
-- Код, вшитый в версию: новый ставится и сохраняется, более старый уступает сохранённому
local pack = Instance.new("Folder")
pack.Name = "LivePack"
for name, at in { fresh = 50, boot = 0 } do
	local item = Instance.new("Folder")
	item.Name = name
	item:SetAttribute("At", at)
	for part, code in { `workspace:SetAttribute("{name}", `, '"вшито")' } do
		local piece = Instance.new("StringValue")
		piece.Name, piece.Value, piece.Parent = `Part{part}`, code, item
	end
	item.Parent = pack
end
pack.Parent = place:GetService("ServerStorage")
local gameFolder = place:GetService("ServerScriptService"):FindFirstChild("Live")
run(gameFolder:FindFirstChild("Main"))
task.wait(0.1)

local Live = modules[gameFolder:FindFirstChild("Live"):GetFullName()]
local world = place:GetService("Workspace")
local Input = place:GetService("ReplicatedStorage").Remotes.Input
local example = fs.readFile("tests/example.luau")
local function answer() return stored.result.servers.testserv end
local count = 0
local function send(name, code, extra)
	count += 1
	live({ Data = serde.encode("json", { id = "t" .. count, name = name, part = 1, total = 1, code = code, keep = extra }) })
	return stored.result.id == "t" .. count and answer().ok
end

check("чистая карта", world:FindFirstChild("Baseplate") ~= nil and world:FindFirstChild("SpawnLocation") ~= nil and world:FindFirstChild("Map") == nil)
check("новый сервер получил сохранённое", world:GetAttribute("Boot") == true)
check("код из версии", world:GetAttribute("fresh") == "вшито" and stored.kept.fresh.at == 50 and world:GetAttribute("boot") == nil and stored.kept.boot.at == 1)
for _, player in players do
	check("ничего нет у " .. player.Name, #player.PlayerGui:GetChildren() == 0 and #player.Backpack:GetChildren() == 0 and player:FindFirstChild("leaderstats") == nil and player:GetAttribute("Rank") == nil)
end
check("команд нет", place:GetService("TextChatService"):FindFirstChildOfClass("TextChatCommand") == nil)

check("полёт", send("fly", 'local a = ... a.player("vas"):SetAttribute("Fly", true)') and vasya:GetAttribute("Fly") == true and petya:GetAttribute("Fly") == nil)
check("список игроков в ответе", #answer().players == 3)
check("нет такого игрока", not send("x", 'local a = ... a.player("zzz")') and answer().text:find("не найден") ~= nil)
check("gear", send("gear", 'local a = ... a.gear(a.player("Петя"), 99119240)') and petya.Backpack:FindFirstChildOfClass("Tool") ~= nil and petya.StarterGear:FindFirstChildOfClass("Tool") ~= nil and #vasya.Backpack:GetChildren() == 0)
live({ Data = '{"id":"s1","stop":"gear"}' })
check("забрать gear", #petya.Backpack:GetChildren() == 0 and #petya.StarterGear:GetChildren() == 0)
check("чужой gear", not send("gear", 'local a = ... a.gear(a.player("petya"), 5)'))

live({ Data = '{"id":"b1","name":"two","keep":true,"part":2,"total":2,"code":"return \\"готово\\""}' })
live({ Data = '{"id":"b1","name":"two","keep":true,"part":1,"total":2,"code":"workspace:SetAttribute(\\"Two\\", 1) "}' })
check("код частями и сохранение", world:GetAttribute("Two") == 1 and answer().text == "готово (сохранено)" and stored.kept.two ~= nil)
live({ Data = '{"id":"l1","list":true}' })
check("список изменений", answer().text:find("two") ~= nil and answer().text:find("fly") ~= nil)
live({ Data = '{"id":"s2","stop":"two"}' })
check("отмена сохранённого", answer().text == "Отменено" and stored.kept.two == nil)
live({ Data = '{"id":"s3","stop":"fresh"}' })
check("отменённое не вернётся из версии", stored.kept.fresh.code == "" and stored.kept.fresh.at > 50)

check("пример", send("example", example) and vasya.PlayerGui:FindFirstChild("LaunchGui") ~= nil)
local y = vasya.Character.HumanoidRootPart.Position.Y
local function height() return vasya.Character.HumanoidRootPart.Position.Y end
Input.OnServerEvent:Fire(vasya, "button", "Launch")
check("ввод игрока", height() == y + 60)
Input.OnServerEvent:Fire(vasya, {}, 5)
check("повтор заменяет", send("example", example) and #vasya.PlayerGui:GetChildren() == 1)
check("опечатка не ломает прошлую версию", not send("example", "error(1") and #vasya.PlayerGui:GetChildren() == 1)
Live.stop("example")
Input.OnServerEvent:Fire(vasya, "key", "T")
check("отмена убирает всё", #vasya.PlayerGui:GetChildren() == 0 and height() == y + 60)
check("сбой откатывается", not send("half", 'local a = ... a.add(Instance.new("Folder"), workspace).Name = "Half" error("x")') and world:FindFirstChild("Half") == nil)
send("loop", 'local a = ... a.spawn(function() while true do workspace:SetAttribute("N", (workspace:GetAttribute("N") or 0) + 1) task.wait(0.05) end end)')
task.wait(0.2)
Live.stop("loop")
local n = world:GetAttribute("N")
task.wait(0.2)
check("цикл останавливается", n > 1 and world:GetAttribute("N") == n)

local One = luau.load(fs.readFile("src/client/OneStick.luau"))()
check("один джойстик на сторону", One.take("L") and not One.take("Fly") and not One.take("SwingL") and One.take("Look") and not One.take("TurnR"))
One.free("Fly") -- чужой джойстик место не освобождает
check("свободно после отпускания", not One.take("Fly") and (One.free("L") or One.take("Fly")))

-- Лабиринт: от начала карты обход доходит до каждой клетки вокруг
local Rooms = luau.load(luau.compile(fs.readFile("src/shared/Rooms.luau")), { environment = { Vector3 = roblox.Vector3 }, injectGlobals = true })()
local function lost(seed)
	local seen, line, left = { ["0 0"] = true }, { { 0, 0 } }, 41 * 41
	for _, cell in line do
		local x, z = cell[1], cell[2]
		left -= if math.abs(x) <= 20 and math.abs(z) <= 20 then 1 else 0
		for _, to in { { x + 1, z, Rooms.edge(x, z, 1, seed) }, { x - 1, z, Rooms.edge(x - 1, z, 1, seed) }, { x, z + 1, Rooms.edge(x, z, 2, seed) }, { x, z - 1, Rooms.edge(x, z - 1, 2, seed) } } do
			local key = `{to[1]} {to[2]}`
			if to[3] ~= 1 and not seen[key] and math.max(math.abs(to[1]), math.abs(to[2])) <= 36 then
				seen[key] = true
				table.insert(line, to)
			end
		end
	end
	return left
end
check("в лабиринте нет запертых мест", lost(73792) == 0 and lost(65600) == 0 and lost(123136) == 0)

-- Кожа паука: куда бы он ни смотрел и что бы ни делал, соседние кости не скручиваются друг относительно друга
local function part(path)
	return luau.load(luau.compile(fs.readFile(path)), { environment = { Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3 }, injectGlobals = true })()
end
local Spider, Bind = part("src/shared/Spider.luau"), part("src/shared/SpiderBind.luau")
local function twisted()
	local worst, pairs = 0, { { "Shoulder", "Upper" }, { "Upper", "Elbow" }, { "Elbow", "Fore" }, { "Fore", "Wrist" }, { "Wrist", "Prong1" }, { "Maw", "Jaw1" } }
	for index = 1, 6 do
		for _, names in { { "Coxa", "Knuckle" }, { "Knuckle", "Femur" }, { "Femur", "Knee" }, { "Knee", "Tibia" }, { "Tibia", "Toe" } } do
			table.insert(pairs, { names[1] .. index, names[2] .. index })
		end
	end
	for _, yaw in { 0, 90, 180, 270 } do
		for _, clip in { "idle", "stab", "split", "seize", "rip", "bite", "hit" } do
			local base, feet, long = roblox.CFrame.Angles(0, math.rad(yaw), 0), {}, Spider.length(clip)
			for index, info in Spider.LIMBS do
				feet[index] = base * (info.rest + roblox.Vector3.new(0, 0.75, 0))
			end
			for step = 0, 6 do
				local pose = Spider.clip(clip, long * step / 6)
				pose.target = base * roblox.Vector3.new(1, 3, -9)
				local parts = Spider.solve(base, feet, pose, 0)
				Spider.flesh(parts, Bind)
				for _, names in pairs do
					local a, b = parts[names[1]].Rotation * Bind[names[1]].Rotation:Inverse(), parts[names[2]].Rotation * Bind[names[2]].Rotation:Inverse()
					local turn = a:Inverse() * b
					worst = math.max(worst, math.deg(math.acos(math.clamp((turn.XVector.X + turn.YVector.Y + turn.ZVector.Z - 1) / 2, -1, 1))))
				end
			end
		end
	end
	return worst
end
check("кожа паука не скручивается", twisted() < 75)

-- Harken: на любом ходу стоит на земле, не уходит под неё рукой, и поза не зависит от того, куда он повёрнут
local Harken, Gait = part("src/shared/Harken.luau"), part("src/client/Gait.luau")
local function strays()
	local worst, sunk, float = 0, 0, 0
	for _, pace in { 0, 0.5, 1 } do
		for step = 0, 15 do
			local angles = Gait.run(step / 16 * math.pi * 2, pace, 0)
			if pace == 0 then
				angles = Gait.idle(step)
			elseif step % 4 == 3 then -- удар о землю
				angles.Root, angles.Waist, angles.RightShoulder = { -20, 0, 0 }, { -54, 0, 0 }, { 88, 0, 4 }
			end
			local straight = Harken.solve(roblox.CFrame.new(), angles, { 0, 0, 0 }, step)
			local low = math.min(straight.ToeL.Y, straight.ToeR.Y)
			sunk, float = math.min(sunk, low, straight.Hand.Y), math.max(float, low)
			for _, yaw in { 90, 180, 270 } do
				local base = roblox.CFrame.new(5, 2, -7) * roblox.CFrame.Angles(0, math.rad(yaw), 0)
				for name, place in Harken.solve(base, angles, { 0, 0, 0 }, step) do
					local right = base * straight[name]
					local gap = (place.Position - right.Position).Magnitude + (place.XVector - right.XVector).Magnitude + (place.YVector - right.YVector).Magnitude
					worst = if gap == gap then math.max(worst, gap) else math.huge
				end
			end
		end
	end
	return worst, sunk, float
end
local worst, sunk, float = strays()
check(`Harken одинаков в любую сторону ({worst}) и стоит на земле ({sunk}, {float})`, worst < 0.01 and sunk > -0.1 and float < 0.2)

-- Дальняя атака Harken: тело не проваливается и под конец висит на иглых, а те пришли и воткнуты в землю
local Lance = part("src/shared/Lance.luau")
local frame = roblox.CFrame.new
local joints = { { "таз" }, { "грудь", "таз", frame(0, 0.2, 0), frame(0, -0.8, 0), "Waist" }, { "голова", "грудь", frame(0, 0.8, 0), frame(0, -0.6, 0), "Neck" },
	{ "бедро", "таз", frame(-0.5, -0.2, 0), frame(0, 0.42, 0), "LeftHip" }, { "голень", "бедро", frame(0, -0.4, 0), frame(0, 0.38, 0), "LeftKnee" } }
local deep, hung = 9, Lance.body(joints, 2.4, Lance.LONG)
for step = 0, 48 do
	for _, place in Lance.body(joints, 2.4, step / 10) do
		deep = math.min(deep, place.Y)
	end
end
local stuck = 0
for index in Lance.SPEARS do
	local tip, top = Lance.spear(index, Lance.LONG).Y, Lance.spear(index, 0).Y
	stuck += if tip < -1 and tip > -9 and top > 50 then 1 else 0
end
check(`иглы Harken: тело не под землёй ({deep}), висит ({hung["таз"].Y}), воткнуто {stuck}`, deep > 0.3 and hung["таз"].Y > 1.9 and hung["голень"].Y > 1.5 and stuck == #Lance.SPEARS)
-- Длинная рука дотягивается ладонью до добычи
local Gaits = Gait.idle(0)
Gaits.Root, Gaits.Waist, Gaits.Reach = { -20, 0, 0 }, { -54, 0, 0 }, { 1, 3, -20, 1 }
local miss = (Harken.palm(Harken.solve(frame(), Gaits, { 0, 0, 0 }, 0)) - roblox.Vector3.new(1, 3, -20)).Magnitude
check(`рука Harken достаёт до добычи ({miss})`, miss < 0.2)

print(`Пройдено: {passed}, ошибок: {failed}`)
require("@lune/process").exit(if failed > 0 then 1 else 0)
