-- Кнопки владельца «Очистка» и «Перезапуск» (вид в menu.luau). Обе просят второе нажатие.
-- Очистка: останавливает скрипты сборника, убирает мишени, его постройки, брошенные предметы и остатки эффектов.
-- Карта, игроки и собранное через F3X остаются: для них есть свои кнопки сброса.
-- Перезапуск: все уходят на закрытый сервер, публичные за это время закрываются, потом все возвращаются на новый.
local api = ...
local MessagingService, Players, TeleportService = game:GetService("MessagingService"), game:GetService("Players"), game:GetService("TeleportService")
local TOPIC, PAUSE = "KulibyakaRestart", 25
local private = game.PrivateServerId ~= ""
local born = os.time() - math.floor(workspace.DistributedGameTime)

local function label(name, text)
	workspace:SetAttribute(name, text)
end
local function flash(name, text)
	label(name, text)
	task.delay(4, function()
		if workspace:GetAttribute(name) == text then
			label(name, nil)
		end
	end)
end

-- Очистка
local MAP = { Baseplate = true, SpawnLocation = true, Terrain = true, Camera = true, CaveDecor = true, CaveInterior = true, CaveGate = true, Bedrock = true, Campfire = true, HighMist = true, FogShell = true, Barriers = true }
local function built(item) -- закреплённые детали без имён скриптов: постройки F3X
	if item:IsA("BasePart") then
		return item.Anchored
	end
	if not (item:IsA("Model") or item:IsA("Folder")) or item.Name:match("^HubModel%d+$") or item:FindFirstChildWhichIsA("Humanoid", true) then
		return false
	end
	local parts = 0
	for _, part in item:GetDescendants() do
		if part:IsA("BasePart") then
			if not part.Anchored then
				return false
			end
			parts += 1
		end
	end
	return parts > 0
end
local function clean()
	local count = 0
	if shared.Hub then
		for player in table.clone(shared.Hub.runs) do
			shared.Hub.halt(player)
			count += 1
		end
	end
	if workspace:GetAttribute("TargetsOn") then
		workspace:SetAttribute("CleanAt", os.clock()) -- targets.luau убирает мишени сам
		count += 1
	end
	task.wait(0.2)
	local barriers = workspace:FindFirstChild("Barriers")
	if barriers then -- сама папка нужна barrier.luau
		count += #barriers:GetChildren()
		barriers:ClearAllChildren()
	end
	local keep = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			keep[player.Character] = true
		end
	end
	for _, item in workspace:GetChildren() do
		if not MAP[item.Name] and not keep[item] and not Players:FindFirstChild(item.Name) and not built(item) and not item:GetAttribute("Keep") then
			pcall(item.Destroy, item)
			count += 1
		end
	end
	return count
end

-- Перезапуск
local function send(players, data, reserve)
	if #players == 0 then
		return true
	end
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = reserve
	options:SetTeleportData(data)
	for attempt = 1, 4 do
		local here = {}
		for _, player in players do
			if player.Parent then
				table.insert(here, player)
			end
		end
		if #here == 0 or pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, here, options) then
			return true
		end
		task.wait(attempt * 2)
	end
	return false
end
local function curtain(player) -- чтобы было понятно, почему всё пропало
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "RestartScreen", true, false, 200
	local text = Instance.new("TextLabel")
	text.Size, text.BackgroundColor3, text.BackgroundTransparency = UDim2.fromScale(1, 1), Color3.fromHex("#4A4D54"), 0.15
	text.Font, text.TextSize, text.TextColor3 = Enum.Font.GothamBold, 20, Color3.fromHex("#F0F1F4")
	text.Text = "Сервер перезапускается…\nЭто займёт около минуты, выходить не нужно"
	text.Parent = gui
	api.add(gui, player:WaitForChild("PlayerGui"))
end
local leaving = nil -- время перезапуска, пока этот сервер пустеет
local function leave(at)
	if private or leaving or at <= born then
		return
	end
	leaving = at
	label("ServerRestart", "Перезапускаю…")
	for _, player in Players:GetPlayers() do
		task.spawn(curtain, player)
	end
	local ok = send(Players:GetPlayers(), { restart = at, tries = 1 }, true)
	task.wait(if ok then 40 else 0)
	-- Если кто-то остался, переход не удался
	leaving = nil
	flash("ServerRestart", "Не получилось")
	for _, player in Players:GetPlayers() do
		local gui = player:FindFirstChildOfClass("PlayerGui")
		local screen = gui and gui:FindFirstChild("RestartScreen")
		if screen then
			screen:Destroy()
		end
	end
end
local opened = os.clock()
api.eachPlayer(function(player)
	local data = player:GetJoinData().TeleportData
	local at = type(data) == "table" and tonumber(data.restart)
	local tries = type(data) == "table" and tonumber(data.tries) or 0
	if private and at then -- закрытый сервер: ждём, пока публичные закроются, и возвращаемся
		curtain(player)
		task.wait(math.max(PAUSE - (os.clock() - opened), 3))
		if not workspace:GetAttribute("RestartBack") then
			workspace:SetAttribute("RestartBack", true)
			send(Players:GetPlayers(), { restart = at, tries = tries }, false) -- все вместе, на один сервер
			task.wait(15)
			workspace:SetAttribute("RestartBack", nil)
		else
			task.wait(20)
		end
		if player.Parent then
			send({ player }, { restart = at, tries = tries }, false)
		end
	elseif leaving then -- зашёл на сервер, который как раз закрывается
		send({ player }, { restart = leaving, tries = 1 }, true)
	elseif not private and at and born < at and tries < 3 then -- вернуло на старый сервер: ещё раз
		curtain(player)
		task.wait(3)
		send({ player }, { restart = at, tries = tries + 1 }, true)
	end
end)
api.spawn(function()
	for attempt = 1, 5 do
		local ok, link = pcall(MessagingService.SubscribeAsync, MessagingService, TOPIC, function(message)
			leave(tonumber(message.Data) or 0)
		end)
		if ok then
			api.onStop(function()
				link:Disconnect()
			end)
			return
		end
		task.wait(attempt * 5)
	end
end)

-- Другая карта (maps.luau): выбор уже записан, новый сервер построит её
api.connect(workspace:GetAttributeChangedSignal("RestartAsk"), function()
	if workspace:GetAttribute("RestartAsk") then
		workspace:SetAttribute("RestartAsk", nil)
		local at = os.time()
		pcall(MessagingService.PublishAsync, MessagingService, TOPIC, tostring(at))
		leave(at)
	end
end)

local sure, busy = {}, false
local ACTIONS = {
	ServerClean = function()
		label("ServerClean", "Убираю…")
		flash("ServerClean", if clean() > 0 then "Чисто" else "Уже чисто")
	end,
	ServerRestart = function()
		local at = os.time()
		pcall(MessagingService.PublishAsync, MessagingService, TOPIC, tostring(at)) -- остальные серверы
		leave(at)
	end,
}
api.onInput(function(player, kind, value)
	local act = ACTIONS[value]
	if player.UserId ~= game.CreatorId or kind ~= "button" or not act or busy then
		return
	end
	if os.clock() - (sure[value] or -10) > 4 then
		sure[value] = os.clock()
		flash(value, "Точно?")
		return
	elseif os.clock() - sure[value] < 0.3 then
		return
	end
	sure[value], busy = nil, true
	local ok, problem = pcall(act)
	busy = false
	if not ok then
		warn("[Живое] restart:", problem)
		flash(value, "Не получилось")
	end
end)
api.onStop(function()
	label("ServerClean", nil)
	label("ServerRestart", nil)
end)
return "Кнопки очистки и перезапуска готовы"
