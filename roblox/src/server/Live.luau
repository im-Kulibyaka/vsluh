-- Живые изменения: код пишется во время игры и сразу выполняется на работающих серверах.
-- У каждого изменения есть имя: повторная отправка заменяет его, stop отменяет,
-- а сохранённые (keep) изменения получают и новые серверы.
-- Отправить сюда что-либо может только владелец ключа Open Cloud и сам серверный код игры.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local InsertService = game:GetService("InsertService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local TOPIC = "ClaudeLive"

-- Невидимая связь с мостом на устройстве игрока (src/client).
local folder = Instance.new("Folder")
folder.Name = "Remotes"
local function remote(name: string): RemoteEvent
	local item = Instance.new("RemoteEvent")
	item.Name = name
	item.Parent = folder
	return item
end
local inputRemote = remote("Input")
local cameraRemote = remote("Camera")
local viewRemote = remote("View")
local reportRemote = remote("Report")
local hubRemote = remote("Hub") -- прицел и клавиши для live/hub.luau
hubRemote.OnServerEvent:Connect(function() end)
reportRemote.OnServerEvent:Connect(function() end) -- опоздавшие ответы не копятся в очереди
remote("Journal") -- ошибки с устройств, см. Journal.server
folder.Parent = ReplicatedStorage

local Live = {}

local serverName = if game.JobId ~= "" then game.JobId:sub(1, 8) else "studio"
local active: { [string]: { () -> () } } = {} -- имя изменения -> что сделать при отмене

local function store(): any
	return DataStoreService:GetDataStore("Live_v1")
end

-- DataStore не принимает оборванные символы UTF-8.
local function shorten(text: string): string
	text = text:sub(1, 3000)
	for _ = 1, 4 do
		if utf8.len(text) then
			return text
		end
		text = text:sub(1, -2)
	end
	return "(ответ не является текстом)"
end

local function reply(id: string, ok: boolean, text: string)
	local names = {}
	for _, player in Players:GetPlayers() do
		table.insert(names, player.Name)
	end
	local saved, err = pcall(function()
		store():UpdateAsync("result", function(old)
			local result = if type(old) == "table" and old.id == id then old else { id = id, servers = {} }
			result.servers[serverName] = { ok = ok, text = shorten(text), players = names }
			return result
		end)
	end)
	if not saved then
		warn("[Живое] ответ не записан:", err)
	end
end

function Live.stop(name: string): boolean
	local cleanup = active[name]
	if not cleanup then
		return false
	end
	active[name] = nil
	for index = #cleanup, 1, -1 do
		local ok, err = pcall(cleanup[index])
		if not ok then
			warn(`[Живое] {name}: отмена:`, err)
		end
	end
	return true
end

-- Инструменты живого кода: local api = ...
-- Всё созданное через них исчезает при отмене изменения.
local function makeApi(name: string, cleanup: { () -> () }): any
	local api = { Name = name } :: any

	function api.onStop(callback: () -> ())
		if active[name] == cleanup then
			table.insert(cleanup, callback)
		else
			callback() -- изменение уже отменили
		end
	end
	function api.add(item: Instance, parent: Instance?): Instance
		if parent then
			item.Parent = parent
		end
		api.onStop(function()
			item:Destroy()
		end)
		return item
	end
	function api.connect(signal: any, callback: (...any) -> ())
		local connection = signal:Connect(callback)
		api.onStop(function()
			connection:Disconnect()
		end)
	end
	function api.spawn(callback: () -> ())
		local thread = task.spawn(callback)
		api.onStop(function()
			if coroutine.status(thread) ~= "dead" then
				task.cancel(thread)
			end
		end)
	end
	-- Игрок по началу имени или ника.
	function api.player(text: string): Player
		local query, found = text:lower(), {}
		for _, player in Players:GetPlayers() do
			if player.Name:lower() == query then
				return player
			end
			if player.Name:lower():sub(1, #query) == query or player.DisplayName:lower():sub(1, #query) == query then
				table.insert(found, player)
			end
		end
		if #found ~= 1 then
			error(if #found == 0 then `Игрок «{text}» не найден` else `«{text}» подходит нескольким игрокам`, 0)
		end
		return found[1]
	end
	-- Предмет из каталога по ID. Roblox отдаёт только созданные Roblox или владельцем игры.
	function api.gear(player: Player, id: number)
		local model = InsertService:LoadAsset(id)
		local found = false
		for _, item in model:GetDescendants() do
			if item:IsA("Tool") then
				found = true
				local starter = player:FindFirstChildOfClass("StarterGear")
				if starter then
					api.add(item:Clone(), starter) -- вернётся после возрождения
				end
				api.add(item:Clone(), player:FindFirstChildOfClass("Backpack"))
			end
		end
		model:Destroy()
		assert(found, "Это не предмет, который можно взять в руки")
	end
	-- Для всех, кто в игре, и для каждого, кто зайдёт позже.
	function api.eachPlayer(callback: (Player) -> ())
		api.connect(Players.PlayerAdded, callback)
		for _, player in Players:GetPlayers() do
			task.spawn(callback, player)
		end
	end
	-- Действия игрока: callback(player, kind, value, position)
	-- kind: "key" (value — имя клавиши), "tap" (клик или касание мира), "button" (value — имя кнопки)
	function api.onInput(callback: (Player, string, string, Vector3?) -> ())
		api.connect(inputRemote.OnServerEvent, function(player, kind, value, position)
			if type(kind) ~= "string" or type(value) ~= "string" or #value > 100 then
				return
			end
			if position ~= nil and (typeof(position) ~= "Vector3" or position ~= position) then
				return
			end
			callback(player, kind, value, position)
		end)
	end
	-- Камера игрока: { FieldOfView = 100 }, { MaxZoom = 10 }, { Shake = 2 }
	function api.camera(player: Player, settings: { [string]: any })
		cameraRemote:FireClient(player, settings)
	end
	-- Туман и свет для одного игрока: { FogEnd = 150, HideParticles = { "Mist" } }; {} возвращает общие.
	function api.view(player: Player, settings: { [string]: any })
		viewRemote:FireClient(player, settings)
	end
	-- Плавная поза поверх анимаций: api.pose(персонаж, { Waist = {-20, 0, 0} }, 0.4, "Sine"); nil убирает.
	-- С атрибутом персонажа BodyMotion = true всё тело двигает расчёт Gait, а поза заменяет названные суставы.
	function api.pose(character: Model, angles: { [string]: { number } }?, seconds: number?, style: string?)
		character:SetAttribute("Pose", if angles
			then HttpService:JSONEncode({ angles = angles, seconds = seconds or 0.3, style = style or "Sine", at = os.clock() })
			else nil)
	end
	-- Что видит игрок: экран, кнопки, туман, положение тела. Ждёт ответа до 5 секунд.
	function api.report(player: Player): string
		local answer: string? = nil
		local connection = reportRemote.OnServerEvent:Connect(function(from, text)
			if from == player and type(text) == "string" then
				answer = text:sub(1, 20000)
			end
		end)
		reportRemote:FireClient(player)
		local deadline = os.clock() + 5
		while not answer and os.clock() < deadline do
			task.wait(0.05)
		end
		connection:Disconnect()
		return answer or "игрок не ответил"
	end
	return api
end

function Live.run(name: string, code: string): (boolean, string)
	local chunk, problem = loadstring(code, name)
	if not chunk then
		-- Прошлая версия продолжает работать, если новая написана с ошибкой.
		return false, "Код не разобран: " .. tostring(problem)
	end
	Live.stop(name)
	local cleanup = {}
	active[name] = cleanup
	local ok, result = pcall(chunk :: any, makeApi(name, cleanup))
	if not ok then
		Live.stop(name) -- не оставляем половину изменения
		return false, tostring(result)
	end
	return true, if result == nil then "Выполнено" else tostring(result)
end

local function setKept(name: string, code: string?)
	store():UpdateAsync("kept", function(old)
		local kept = if type(old) == "table" then old else {}
		-- Отменённое, которое вшито в версию, помечаем пустым: иначе новый сервер взял бы его оттуда снова
		local pack = ServerStorage:FindFirstChild("LivePack")
		kept[name] = if code then { code = code, at = os.time() } elseif pack and pack:FindFirstChild(name) then { code = "", at = os.time() } else nil
		return kept
	end)
end

-- Живой код, вшитый в саму версию игры (roblox.py publish live/x.luau): приходит вместе с ней, поэтому одно без другого не бывает.
-- Если он новее сохранённого, сервер берёт его и сохраняет; более поздний keep снова главнее.
local function packed(kept: any): { string }
	local fresh = {}
	local pack = ServerStorage:FindFirstChild("LivePack")
	for _, item: any in if pack then pack:GetChildren() else {} do
		local at = item:GetAttribute("At") or 0
		if not kept[item.Name] or kept[item.Name].at < at then
			local code = ""
			for part = 1, #item:GetChildren() do
				code ..= item[`Part{part}`].Value
			end
			kept[item.Name] = { code = code, at = at }
			table.insert(fresh, item.Name)
		end
	end
	return fresh
end

local function runKept()
	-- Roblox иногда отвечает «слишком много запросов». Без повтора сервер остался бы пустым: ни карты, ни монстров.
	local ok, kept: any
	for attempt = 1, 30 do
		ok, kept = pcall(function()
			return store():GetAsync("kept")
		end)
		if ok then
			break
		end
		warn(`[Живое] сохранённое не прочитано, попытка {attempt}:`, kept)
		task.wait(math.min(attempt * 2, 10))
	end
	if not ok then
		return
	end
	kept = if type(kept) == "table" then kept else {}
	local fresh = packed(kept)
	local names = {}
	for name in kept do
		table.insert(names, name)
	end
	table.sort(names, function(a, b)
		return kept[a].at < kept[b].at
	end)
	for _, name in names do
		if not active[name] and kept[name].code ~= "" then
			local done, text = Live.run(name, kept[name].code)
			if not done then
				warn(`[Живое] сохранённое «{name}» не запустилось:`, text)
			end
		end
	end
	if #fresh > 0 then
		local saved, err = pcall(function()
			store():UpdateAsync("kept", function(old)
				local all = if type(old) == "table" then old else {}
				for _, name in fresh do
					if not all[name] or all[name].at < kept[name].at then
						all[name] = kept[name]
					end
				end
				return all
			end)
		end)
		if not saved then
			warn("[Живое] код из версии не сохранён:", err)
		end
	end
end

local function finish(id: string, name: string, code: string, keep: boolean)
	print("[Живое] изменение", name)
	local ok, text = Live.run(name, code)
	if ok and keep then
		local saved, err = pcall(setKept, name, code)
		text ..= if saved then " (сохранено)" else ` (НЕ сохранено: {err})`
	end
	reply(id, ok, text)
end

-- Сообщение ограничено 1 КБ, поэтому код приходит частями в любом порядке.
local pending: { [string]: { count: number, parts: { [number]: string } } } = {}

local function receive(data: any)
	if type(data) ~= "table" or type(data.id) ~= "string" then
		return
	end
	local id: string = data.id
	if data.list then
		local names = {}
		for name in active do
			table.insert(names, name)
		end
		table.sort(names)
		reply(id, true, if #names > 0 then "Изменения: " .. table.concat(names, ", ") else "Изменений нет")
	elseif type(data.stop) == "string" then
		local stopped = Live.stop(data.stop)
		local ok, err = pcall(setKept, data.stop, nil)
		if not ok then
			reply(id, false, `Остановлено, но осталось в сохранённых: {err}`)
		else
			reply(id, true, if stopped then "Отменено" else "Здесь не работало")
		end
	elseif type(data.code) == "string" and type(data.part) == "number" and type(data.total) == "number" and type(data.name) == "string" then
		local entry = pending[id]
		if not entry then
			entry = { count = 0, parts = {} }
			pending[id] = entry
			task.delay(120, function()
				pending[id] = nil
			end)
		end
		if entry.parts[data.part] then
			return -- повторная доставка
		end
		entry.parts[data.part] = data.code
		entry.count += 1
		if entry.count == data.total then
			finish(id, data.name, table.concat(entry.parts), data.keep == true)
		end
	end
end

function Live.start()
	-- Без слушателя Roblox копит события в очереди и ругается.
	inputRemote.OnServerEvent:Connect(function() end)
	task.spawn(function()
		for attempt = 1, 5 do
			local ok, err = pcall(function()
				MessagingService:SubscribeAsync(TOPIC, function(message)
					local decoded, data = pcall(function()
						return HttpService:JSONDecode(message.Data)
					end)
					if decoded then
						receive(data)
					end
				end)
			end)
			if ok then
				break
			end
			warn("[Живое] канал недоступен (в Studio это нормально):", err)
			task.wait(attempt * 10)
		end
	end)
	-- После подписки: изменение, пришедшее во время запуска, новее сохранённого.
	task.spawn(runKept)
end

return Live
