-- Сборник скриптов UTG Reborn, целиком на сервере: окно «Скрипты» в меню владельца, тело R6 при запуске, кнопки для телефона.
-- Исходники лежат в ServerStorage.Hub (src/hub, готовит tools/hub.py). Написаны они для Script Builder и ждут LocalPlayer, мышь
-- и клавиши, поэтому каждый работает в окружении, где всё это есть: мышь и клавиши присылает src/client/Hub.
-- Скриптам недоступны require, HTTP, телепорт, магазин и хранилища. Остановка убирает созданное и возвращает обычное тело.
local api = ...
local AssetService, HttpService = game:GetService("AssetService"), game:GetService("HttpService")
local InsertService, Lighting, Players = game:GetService("InsertService"), game:GetService("Lighting"), game:GetService("Players")
local RunService, ScriptContext, ServerStorage = game:GetService("RunService"), game:GetService("ScriptContext"), game:GetService("ServerStorage")
local TEXT, DARK, LIGHT = Color3.fromHex("#F0F1F4"), Color3.fromHex("#282A2F"), Color3.fromHex("#DEE0E5")
local R6, R15 = Enum.HumanoidRigType.R6, Enum.HumanoidRigType.R15
local folder = ServerStorage:FindFirstChild("Hub")
local remote = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):FindFirstChild("Hub")
if not folder or not remote then
	return "Сборник скриптов появится на новом сервере"
end
local ITEMS = table.clone(require(folder.index))
for _, item in { -- модели, которые оригинал вставляет по номеру
	{ 183, "Vehicles", "Excavator", 17181083619 }, { 234, "Building", "Classic House", 8959904556 }, { 235, "Building", "Small Cabin", 8881398029 },
	{ 236, "Building", "McDonald", 4572305378 }, { 237, "Building", "Guest 666 Statue", 2871693415 }, { 238, "Building", "Towers", 8120251846 },
	{ 239, "Building", "Empire State Building", 7563883680 }, { 240, "Building", "Statue Of Liberty", 604153844 },
} do
	table.insert(ITEMS, { id = item[1], tab = item[2], name = item[3], asset = item[4], keys = {} })
end
local BYID = {}
for _, item in ITEMS do
	BYID[item.id] = item
end
local TABS = { { "Morphs", "Морфы" }, { "Weapons", "Оружие" }, { "Vehicles", "Машины" }, { "Building", "Постройки" }, { "Tools", "Вещи" }, { "GUI", "Окна" }, { "Misc", "Разное" } }

-- Событие, которое замолкает вместе со скриптом
local function signal(run)
	local list, self = {}, {}
	function self.Connect(_, callback)
		local link = { Connected = true }
		function link.Disconnect()
			link.Connected = false
			local at = table.find(list, link)
			if at then
				table.remove(list, at)
			end
		end
		link.disconnect, link.callback = link.Disconnect, callback
		table.insert(list, link)
		return link
	end
	function self.Once(_, callback)
		local link
		link = self:Connect(function(...)
			link.Disconnect()
			callback(...)
		end)
		return link
	end
	function self.Wait()
		local thread = coroutine.running()
		self:Once(function(...)
			task.spawn(thread, ...)
		end)
		return coroutine.yield()
	end
	function self.fire(...)
		if run.alive then
			for _, link in table.clone(list) do
				if link.Connected then
					task.spawn(link.callback, ...)
				end
			end
		end
	end
	self.connect, self.wait, self.once, self.ConnectParallel = self.Connect, self.Wait, self.Once, self.Connect
	return self
end

-- Пустышка вместо запрещённого: любое обращение и вызов безвредны
local nothing = newproxy(true)
do
	local meta = getmetatable(nothing)
	meta.__index = function()
		return nothing
	end
	meta.__call = meta.__index
	meta.__newindex = function() end
	meta.__tostring = function()
		return ""
	end
	meta.__concat = function(a, b)
		return tostring(a) .. tostring(b)
	end
end

local function load(id) -- Roblox отдаёт только то, что есть у владельца игры или разрешено всем
	local ok, model = pcall(InsertService.LoadAsset, InsertService, id)
	if not ok then
		ok, model = pcall(function()
			return (AssetService :: any):LoadAssetAsync(id)
		end)
	end
	if not ok then
		return nil
	end
	for _, item in model:GetDescendants() do -- чужие скрипты из модели не запускаются, она нужна только как набор деталей
		if item:IsA("BaseScript") then
			item.Enabled = false
		end
	end
	return model
end

local ALLOWED = {
	Debris = true, TweenService = true, Chat = true, ContentProvider = true, Lighting = true, SoundService = true, Teams = true, PathfindingService = true,
	PhysicsService = true, ReplicatedStorage = true, CollectionService = true, TextService = true, Workspace = true, StarterPack = true, StarterPlayer = true,
}

local function environment(run)
	local player, real = run.player, getfenv()
	local function stall() -- поток остановленного скрипта засыпает навсегда
		if not run.alive then
			coroutine.yield()
		end
	end
	local function service(name)
		name = if type(name) == "string" then name:sub(1, 1):upper() .. name:sub(2) else ""
		if run.services[name] then
			return run.services[name]
		elseif ALLOWED[name] then
			return game:GetService(name :: any)
		end
		return nothing
	end
	local function member(object, extra) -- настоящая служба, у которой часть свойств своя
		return setmetatable({}, {
			__index = function(_, key)
				if extra[key] ~= nil then
					return extra[key]
				end
				local value = object[key]
				if typeof(value) == "RBXScriptSignal" then -- после остановки событие больше не слушается
					local function connect(_, callback)
						local link = value:Connect(callback)
						table.insert(run.links, link)
						return link
					end
					return { Connect = connect, connect = connect, Wait = function()
						return value:Wait()
					end, wait = function()
						return value:Wait()
					end }
				elseif type(value) == "function" then
					return function(_, ...)
						return value(object, ...)
					end
				end
				return value
			end,
			__newindex = function(_, key, value)
				pcall(function()
					object[key] = value
				end)
			end,
			__tostring = function()
				return object.Name
			end,
		})
	end
	local frame = { Heartbeat = signal(run), Stepped = signal(run), RenderStepped = signal(run) }
	run.frame = frame
	frame.PreRender, frame.PostSimulation, frame.PreSimulation = frame.RenderStepped, frame.Heartbeat, frame.Stepped
	local bound = {}
	function frame.BindToRenderStep(_, name, _, callback)
		bound[name] = frame.RenderStepped:Connect(callback)
	end
	function frame.UnbindFromRenderStep(_, name)
		if bound[name] then
			bound[name].Disconnect()
		end
	end
	function frame.IsClient()
		return true
	end
	function frame.IsServer()
		return false
	end
	function frame.IsStudio()
		return false
	end

	-- Мышь: прицел присылает телефон
	local mouse = { X = 400, Y = 200, ViewSizeX = 834, ViewSizeY = 411, TargetSurface = Enum.NormalId.Top, Hit = CFrame.new(), Origin = CFrame.new(), Icon = "" }
	for _, name in { "KeyDown", "KeyUp", "Button1Down", "Button1Up", "Button2Down", "Button2Up", "Move", "Idle", "WheelForward", "WheelBackward" } do
		mouse[name] = signal(run)
	end
	run.mouse = mouse
	local function loose(_, key) -- старые скрипты пишут mouse.hit, mouse.keyDown
		local name = if type(key) == "string" then key:sub(1, 1):upper() .. key:sub(2) else key
		return if name ~= key then mouse[name] else nil
	end
	setmetatable(mouse, { __index = loose })
	-- Камера: настоящий объект, который повторяет камеру телефона. Сложенное в неё клиенты могут не увидеть, поэтому переезжает в мир
	local camera = Instance.new("Camera")
	camera.Name, camera.Parent = "HubCamera", workspace
	run.camera = camera
	table.insert(run.made, camera)
	camera.ChildAdded:Connect(function(item)
		table.insert(run.made, item)
		task.defer(function()
			if item.Parent == camera then
				item.Parent = workspace
			end
		end)
	end)
	camera:GetPropertyChangedSignal("CameraSubject"):Connect(function()
		if run.alive and camera.CameraSubject then
			run.subject = true
			remote:FireClient(player, "subject", camera.CameraSubject)
		end
	end)
	local input = { TouchEnabled = false, KeyboardEnabled = true, MouseEnabled = true, GamepadEnabled = false, MouseBehavior = Enum.MouseBehavior.Default }
	run.input = setmetatable(input, {
		__index = function(_, key)
			local made = signal(run)
			input[key] = made
			return made
		end,
	})
	function input.GetMouseLocation()
		return Vector2.new(mouse.X, mouse.Y)
	end
	function input.GetMouseDelta()
		return Vector2.zero
	end
	function input.IsKeyDown(_, code)
		return run.held[code] == true
	end
	function input.IsMouseButtonPressed(_, kind)
		return kind == Enum.UserInputType.MouseButton1 and run.held.fire == true
	end
	function input.GetFocusedTextBox()
		return nil
	end
	local actions = {}
	function actions.BindAction(_, name, callback, _, ...)
		for _, code in { ... } do
			for kind, state in { InputBegan = Enum.UserInputState.Begin, InputEnded = Enum.UserInputState.End } do
				run.input[kind]:Connect(function(object)
					if object.KeyCode == code or object.UserInputType == code then
						callback(name, state, object)
					end
				end)
			end
		end
	end
	function actions.UnbindAction() end
	actions.BindActionAtPriority = function(_, name, callback, touch, _, ...)
		actions.BindAction(nil, name, callback, touch, ...)
	end

	local gui = player:FindFirstChildOfClass("PlayerGui")
	local function objects(_, id)
		id = tonumber(tostring(id):match("%d+"))
		local model = id and load(id)
		if not model then
			run.missing = id
			local empty = Instance.new("Folder")
			table.insert(run.made, empty)
			return { empty }
		end
		table.insert(run.made, model)
		table.move(model:GetDescendants(), 1, #model:GetDescendants(), #run.made + 1, run.made) -- скрипт растаскивает модель по миру
		return model:GetChildren()
	end
	run.services = {
		Players = member(Players, { LocalPlayer = player, localPlayer = player }), RunService = frame, UserInputService = run.input, ContextActionService = actions,
		CoreGui = gui, StarterGui = nothing,
		HttpService = { JSONEncode = function(_, value)
			return HttpService:JSONEncode(value)
		end, JSONDecode = function(_, value)
			return HttpService:JSONDecode(value)
		end, GenerateGUID = function()
			return HttpService:GenerateGUID(false)
		end },
		InsertService = { LoadAsset = function(_, id)
			return objects(nil, id)[1].Parent or Instance.new("Model")
		end },
	}
	run.services.Run = frame
	local function find(_, name)
		return service(name)
	end
	local root = {
		GetService = find, getService = find, service = find, FindService = find, FindFirstChild = find, findFirstChild = find, WaitForChild = find, GetObjects = objects,
		IsLoaded = function()
			return true
		end,
		HttpGet = function()
			return ""
		end,
		PlaceId = game.PlaceId, GameId = game.GameId, JobId = game.JobId, CreatorId = game.CreatorId, PlaceVersion = game.PlaceVersion, Name = "Game", ClassName = "DataModel",
		IsA = function()
			return false
		end,
	}
	root.HttpGetAsync = root.HttpGet
	local world = setmetatable({}, {
		__index = function(_, key)
			return if root[key] ~= nil then root[key] else service(key)
		end,
		__newindex = function() end,
	})

	local env: any = {}
	local function create(class, parent)
		local item = Instance.new(class)
		if class == "Explosion" then
			item.ExplosionType = Enum.ExplosionType.NoCraters -- холмы остаются целыми
		end
		if #run.made > 1500 then -- давно исчезнувшие эффекты не копятся в памяти
			local kept = {}
			for index, made in run.made do
				if index > 1300 or made.Parent then
					table.insert(kept, made)
				end
			end
			run.made = kept
		end
		table.insert(run.made, item)
		item:GetPropertyChangedSignal("Name"):Once(function()
			run.names[item.Name] = true
		end)
		if typeof(parent) == "Instance" then
			item.Parent = parent
		end
		return item
	end
	env.Instance = setmetatable({ new = create }, { __index = Instance })
	env.game, env.Game, env.workspace, env.Workspace = world, world, workspace, workspace
	env.script, env.owner, env.Owner = run.script, player, player
	env.HUB_MOUSE, env.HUB_CAMERA = mouse, camera
	env.HUB_TAKE = function(tool, event)
		return function(callback)
			if typeof(tool) == "Instance" and not tool:IsA("HopperBin") then -- HopperBin Roblox больше не выбирает: включаем сразу
				return (tool :: any)[event]:Connect(function()
					callback(mouse)
				end)
			end
			task.defer(callback, mouse)
			return { Disconnect = function() end, disconnect = function() end }
		end
	end
	env._G, env.shared = {}, {}
	env.require = function()
		return nothing
	end
	env.loadstring = function(code)
		local chunk, problem = loadstring(tostring(code), run.chunk)
		return if chunk then setfenv(chunk, env) else nil, problem
	end
	env.getfenv = function()
		return env
	end
	env.LoadLibrary = function()
		local function build(class)
			return function(data)
				local item = create(class)
				for key, value in data or {} do
					if type(key) == "number" then
						value.Parent = item
					elseif type(key) == "string" and key ~= "Parent" then
						pcall(function()
							item[key] = value
						end)
					end
				end
				item.Parent = data and data.Parent
				return item
			end
		end
		return { Create = build, CreateSignal = function()
			return signal(run)
		end }
	end
	env.wait = function(seconds)
		stall()
		local passed = task.wait(seconds)
		stall()
		return passed, os.clock()
	end
	env.task = setmetatable({ wait = env.wait }, { __index = task })
	local function spawnLater(callback)
		task.defer(function()
			stall()
			callback(0, os.clock())
		end)
	end
	env.spawn, env.Spawn = spawnLater, spawnLater
	env.delay = function(seconds, callback)
		task.delay(seconds, function()
			stall()
			callback(seconds, os.clock())
		end)
	end
	env.Delay, env.Wait = env.delay, env.wait
	env.HUB_CLICK = run.click -- нажатия кнопок HubScare от любого игрока
	env.HUB_KICK = function(target) -- Ban Hammer: сначала видно удар и надпись, потом игрок вылетает. Зайти снова можно
		if target and target ~= player then
			task.delay(1, function()
				target:Kick("!BAN!\nКод ошибки: 666")
			end)
		end
	end
	env.HUB_HIT = function(target) -- удар Xester в оригинале наносил отдельный серверный скрипт
		local humanoid = target and target.Character and target.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and target ~= player then
			humanoid:TakeDamage(10)
		end
	end
	env.delete = function(item)
		item:Destroy()
	end
	env.HUB_LIBRARY = function()
		env.FELOADLIBRARY = env.LoadLibrary()
	end
	env.isfile, env.isfolder = function() -- файлы программ-читов: музыка оттуда молчит
		return true
	end, function()
		return true
	end
	env.writefile, env.makefolder, env.delfile = function() end, function() end, function() end
	env.readfile, env.getcustomasset, env.getsynasset = function()
		return ""
	end, function()
		return ""
	end, function()
		return ""
	end
	env.print, env.warn = function() end, function() end
	for _, name in { "NLS", "NewLocalScript", "NS" } do -- вложенный скрипт идёт в том же окружении
		env[name] = function(code, parent)
			local chunk = loadstring(tostring(code), run.chunk)
			if chunk then
				task.spawn((setfenv :: any)(chunk, setmetatable({ script = create("Folder", parent) }, { __index = env }) :: any))
			end
		end
	end
	return setmetatable(env, { __index = function(_, key)
		return real[key]
	end })
end

-- Новое тело на месте прежнего. Здоровье полное: скрипты ломают и тело, и его свойства
local looks = {}
local function body(player, rig)
	local old = player.Character
	local root: any = old and (old:FindFirstChild("HumanoidRootPart") or old:FindFirstChild("Head"))
	local place = if root then root.CFrame else CFrame.new(0, 10, 0)
	looks[player] = looks[player] or Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
	local model = Players:CreateHumanoidModelFromDescriptionAsync(looks[player], rig)
	local humanoid = old and old:FindFirstChildOfClass("Humanoid")
	if humanoid then
		pcall(humanoid.UnequipTools, humanoid)
	end
	model.Name = player.Name
	local look = place.LookVector * Vector3.new(1, 0, 1)
	local goal = CFrame.lookAlong(place.Position + Vector3.yAxis, if look.Magnitude > 0.1 then look.Unit else -Vector3.zAxis)
	model:PivotTo(goal * model.HumanoidRootPart.CFrame:ToObjectSpace(model:GetPivot()))
	player:SetAttribute("StayPut", true)
	player.Character = model
	model.Parent = workspace
	if rig == R6 and not model:FindFirstChild("Health") then -- скрипты убирают его по имени
		local health = Instance.new("Folder")
		health.Name, health.Parent = "Health", model
		local steps = Instance.new("Sound") -- на сервере звука шагов нет, а скрипты меняют его мелодию
		steps.Name, steps.Parent = "Running", model.HumanoidRootPart
	end
	task.wait(0.3)
	player:SetAttribute("StayPut", nil)
	return model
end

local runs, busy, closed = {}, {}, false
local COMMON = { Part = true, Model = true, Folder = true, WedgePart = true, MeshPart = true, Wedge = true, TrussPart = true, CornerWedgePart = true, Baseplate = true, Sound = true }
local LIGHTS = { "Ambient", "OutdoorAmbient", "Brightness", "ClockTime", "ColorShift_Top", "ColorShift_Bottom", "FogColor", "FogStart", "FogEnd", "ExposureCompensation" }
local function snapshot()
	local saved = { workspace.Gravity }
	for _, name in LIGHTS do
		saved[name] = (Lighting :: any)[name]
	end
	return saved
end
local function halt(player, keep) -- keep: тело уже сменил кто-то другой
	local run = runs[player]
	if not run then
		return
	end
	runs[player], run.alive = nil, false
	for _, link in run.links do
		link:Disconnect()
	end
	for _, item in table.clone(run.made) do
		pcall(game.Destroy, item)
	end
	run.script:Destroy()
	for name, value in run.saved do
		if name == 1 then
			workspace.Gravity = value
		else
			(Lighting :: any)[name] = value
		end
	end
	player:SetAttribute("HubKeys", nil)
	player:SetAttribute("HubName", nil)
	if run.subject then
		remote:FireClient(player, "subject")
	end
	if not keep and player.Parent then
		body(player, R15)
	end
end
local function source(item)
	local parts = {}
	for index = 0, item.parts - 1 do
		parts[index + 1] = folder[`s{item.id}_{index}`].Value
	end
	return table.concat(parts)
end
local function start(player, item)
	if item.asset then
		local model = load(item.asset)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not model or not root then
			return `Нет доступа к модели {item.asset}`
		end
		for _, part in model:GetDescendants() do
			if part:IsA("LuaSourceContainer") and item.tab == "Building" then
				part:Destroy()
			elseif part:IsA("BasePart") and item.tab == "Building" then
				part.Anchored = true
			end
		end
		local old = workspace:FindFirstChild(`HubModel{item.id}`)
		if old then
			old:Destroy()
			model:Destroy()
			return `{item.name}: убрано`
		end
		model.Name = `HubModel{item.id}`
		local _, size = model:GetBoundingBox()
		local ahead = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		model.Parent = workspace
		local box = model:GetBoundingBox()
		local goal = root.Position + ahead.Unit * (math.max(size.X, size.Z) / 2 + 15) + Vector3.yAxis * (size.Y / 2 - 3)
		model:TranslateBy(goal - box.Position)
		api.onStop(function()
			model:Destroy()
		end)
		return `{item.name}: поставлено, ещё раз - убрать`
	end
	if player:GetAttribute("IsMonster") then
		return "Сначала выключи монстра"
	end
	for _, id in item.models or {} do
		local model = load(id)
		if not model then
			return `Нужна модель {id}`
		end
		model:Destroy()
	end
	halt(player, true)
	if player:GetAttribute("KnifeOn") then -- нож живёт в своём теле R6
		player:SetAttribute("KnifeOff", true)
		local limit = os.clock() + 5
		while player:GetAttribute("KnifeOff") and os.clock() < limit do
			task.wait(0.1)
		end
	end
	local character = body(player, R6)
	if closed then -- пока менялось тело, движок заменили новой версией
		return "Запусти ещё раз"
	end
	local run: any = { player = player, item = item, alive = true, made = {}, names = {}, links = {}, held = {}, errors = {}, saved = snapshot(), chunk = `=Hub{item.id}`, script = Instance.new("Script") }
	run.script.Name, run.script.Parent = "HubScript", character
	runs[player] = run
	local chunk, problem = loadstring(source(item), run.chunk)
	if not chunk then
		halt(player)
		return "Не запускается: " .. tostring(problem)
	end
	run.click, run.human = signal(run), character:FindFirstChildOfClass("Humanoid")
	setfenv(chunk, environment(run))
	table.insert(run.links, RunService.Heartbeat:Connect(function(step)
		run.frame.Heartbeat.fire(step)
		run.frame.RenderStepped.fire(step)
	end))
	table.insert(run.links, RunService.Stepped:Connect(function(...)
		run.frame.Stepped.fire(...)
	end))
	-- Копии (Clone) узнаём по имени, которое скрипт дал своей детали; постройки владельца с обычными именами не трогаем
	table.insert(run.links, workspace.ChildAdded:Connect(function(item)
		if run.names[item.Name] and not COMMON[item.Name] and not item:IsA("Camera") and not Players:GetPlayerFromCharacter(item) then
			table.insert(run.made, item)
		end
	end))
	table.insert(run.links, ScriptContext.Error:Connect(function(message, trace)
		if (message .. trace):find(`Hub{item.id}%f[%D]`) then
			run.errors[message] = (run.errors[message] or 0) + 1
		end
	end))
	player:SetAttribute("HubName", item.name)
	player:SetAttribute("HubKeys", HttpService:JSONEncode(item.keys))
	task.spawn(chunk)
	return `{item.name}: работает`
end
local function launch(player, id)
	if busy[player] or not BYID[id] then
		return "Подожди"
	end
	busy[player] = true
	local ok, text = pcall(start, player, BYID[id])
	busy[player] = nil
	return if ok then text else "Ошибка: " .. tostring(text)
end

-- Мышь и клавиши с телефона владельца
local CODES = { ["0"] = "LeftShift", ["2"] = "LeftControl", [" "] = "Space" }
local NUMBERS = { [0] = "Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine" }
local function codeOf(key)
	local name = if tonumber(key) then NUMBERS[tonumber(key) :: number] elseif key:match("^%a$") then key:upper() else CODES[key]
	local ok, code = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	return if ok then code else Enum.KeyCode.Unknown
end
local function finite(value, kind)
	return typeof(value) == kind and value == value
end
local function press(player, key, down)
	local run = runs[player]
	if not run then
		return
	end
	local state = if down then Enum.UserInputState.Begin else Enum.UserInputState.End
	local object
	if key == "fire" then
		run.held.fire = down
		run.mouse[if down then "Button1Down" else "Button1Up"].fire()
		object = { UserInputType = Enum.UserInputType.MouseButton1, KeyCode = Enum.KeyCode.Unknown }
	else
		local code = codeOf(key)
		run.held[code] = down
		run.mouse[if down then "KeyDown" else "KeyUp"].fire(key)
		object = { UserInputType = Enum.UserInputType.Keyboard, KeyCode = code }
	end
	object.UserInputState, object.Position = state, Vector3.new(run.mouse.X, run.mouse.Y, 0)
	run.input[if down then "InputBegan" else "InputEnded"].fire(object, false)
end
local function aim(player, origin, hit, target)
	local run = runs[player]
	if not run or not finite(origin, "Vector3") or not finite(hit, "Vector3") or (hit - origin).Magnitude < 0.1 then
		return
	end
	local facing = CFrame.lookAt(origin, hit)
	run.camera.CFrame, run.camera.Focus = facing, facing * CFrame.new(0, 0, -12)
	run.mouse.Hit, run.mouse.Origin, run.mouse.Target = facing.Rotation + hit, facing, if typeof(target) == "Instance" and target:IsA("BasePart") then target else nil
	run.mouse.UnitRay = Ray.new(origin, facing.LookVector)
	run.mouse.Move.fire()
end
api.connect(remote.OnServerEvent, function(player, kind, a, b, c)
	if player.UserId ~= game.CreatorId then
		return
	elseif kind == "aim" then
		aim(player, a, b, c)
	elseif (kind == "down" or kind == "up") and type(a) == "string" and #a <= 4 then
		press(player, a, kind == "down")
	end
end)

api.onInput(function(_, kind, value)
	if kind == "button" and value:match("^HubScare%d$") then
		for _, run in runs do
			run.click.fire(value)
		end
	end
end)

-- Окно «Скрипты»
local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function button(parent, name, properties)
	local item = make("TextButton", nil, { Name = name, Font = Enum.Font.GothamBold, TextColor3 = TEXT, TextSize = 11, BackgroundColor3 = DARK, BackgroundTransparency = 0.5 })
	for key, value in properties do
		item[key] = value
	end
	item:SetAttribute("Live", true)
	make("UICorner", item, { CornerRadius = UDim.new(0, 8) })
	item.Parent = parent
	return item
end
api.eachPlayer(function(player)
	if player.UserId ~= game.CreatorId then
		return
	end
	local gui = make("ScreenGui", nil, { Name = "HubPanel", ResetOnSpawn = false, DisplayOrder = 5 })
	local card = make("Frame", gui, {
		Name = "Card", Position = UDim2.fromOffset(292, 8), Size = UDim2.fromOffset(400, 288), BackgroundColor3 = Color3.fromHex("#5E6169"), BackgroundTransparency = 0.25, Active = true, Visible = false,
	})
	card:SetAttribute("Drag", "-")
	make("UICorner", card, { CornerRadius = UDim.new(0, 14) })
	make("UIStroke", card, { Color = Color3.fromHex("#D6D8DE"), Transparency = 0.65 })
	make("TextLabel", card, {
		Text = "Скрипты", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = TEXT, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(12, 4), Size = UDim2.fromOffset(70, 26),
	})
	local status = make("TextLabel", card, {
		Name = "Status", Text = "", Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = LIGHT, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(84, 4), Size = UDim2.new(1, -206, 0, 26),
	})
	button(card, "HubStop", { Text = "СТОП", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 4), Size = UDim2.fromOffset(68, 26) })
	button(card, "HubPanelClose", { Text = "×", TextSize = 18, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), Size = UDim2.fromOffset(30, 26) })
	local tabs = make("Frame", card, { Name = "Tabs", Position = UDim2.fromOffset(8, 34), Size = UDim2.new(1, -16, 0, 26), BackgroundTransparency = 1 })
	make("UIListLayout", tabs, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder })
	local list = make("ScrollingFrame", card, {
		Name = "List", Position = UDim2.fromOffset(8, 66), Size = UDim2.new(1, -16, 1, -74), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
	})
	make("UIGridLayout", list, { CellSize = UDim2.new(0.3333, -6, 0, 32), CellPadding = UDim2.fromOffset(5, 5), SortOrder = Enum.SortOrder.LayoutOrder })
	local function light(item, on)
		item.BackgroundColor3, item.BackgroundTransparency, item.TextColor3 = if on then LIGHT else DARK, if on then 0.1 else 0.5, if on then DARK else TEXT
	end
	local current = "Morphs"
	local function fill()
		for _, item in list:GetChildren() do
			if item:IsA("TextButton") then
				item:Destroy()
			end
		end
		for order, item in ITEMS do
			if item.tab == current then
				light(button(list, `HubRun{item.id}`, { Text = item.name, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = order }), player:GetAttribute("HubName") == item.name)
			end
		end
		for _, item in tabs:GetChildren() do
			if item:IsA("TextButton") then
				light(item, item.Name == "HubTab" .. current)
			end
		end
	end
	for order, tab in TABS do
		button(tabs, "HubTab" .. tab[1], { Text = tab[2], TextSize = 10, LayoutOrder = order, Size = UDim2.new(1 / #TABS, -4, 1, 0) })
	end
	fill()
	local function show()
		card.Visible = player:GetAttribute("Panel") == "Hub" and player:GetAttribute("MenuOpen") == true
	end
	api.connect(player:GetAttributeChangedSignal("Panel"), show)
	api.connect(player:GetAttributeChangedSignal("MenuOpen"), show)
	api.connect(player:GetAttributeChangedSignal("HubName"), fill)
	api.connect(player:GetAttributeChangedSignal("IsMonster"), function()
		if player:GetAttribute("IsMonster") then
			halt(player, true)
		end
	end)
	api.connect(player:GetAttributeChangedSignal("KnifeOn"), function()
		if player:GetAttribute("KnifeOn") then
			halt(player, true)
		end
	end)
	api.connect(player.CharacterAdded, function() -- возрождение: скрипт закончился вместе с телом
		local run = runs[player]
		if run and not player:GetAttribute("StayPut") then
			if run.human and run.human.Health > 0 then -- тело подменил сам скрипт
				run.human = player.Character:FindFirstChildOfClass("Humanoid")
			else
				halt(player, true)
			end
		end
	end)
	api.onInput(function(from, kind, value)
		if from ~= player or kind ~= "button" then
			return
		elseif value == "HubToggle" or value == "HubPanelClose" then
			local open = value == "HubToggle" and player:GetAttribute("Panel") ~= "Hub"
			player:SetAttribute("Panel", if open then "Hub" else nil)
			if open then
				player:SetAttribute("PossessMenu", false)
			end
		elseif value == "HubStop" then
			if runs[player] and not busy[player] then
				halt(player)
				status.Text = "Остановлено"
			end
		elseif value:match("^HubTab%a+$") then
			current = value:sub(7)
			fill()
			list.CanvasPosition = Vector2.zero
		elseif value:match("^HubRun%d+$") then
			status.Text = "Запускаю…"
			status.Text = launch(player, tonumber(value:sub(7)))
		end
	end)
	show()
	api.add(gui, player:WaitForChild("PlayerGui"))
end)
api.connect(Players.PlayerRemoving, function(player)
	halt(player, true)
	looks[player], busy[player] = nil, nil
end)
api.onStop(function()
	closed = true
	for player in table.clone(runs) do
		halt(player)
	end
	shared.Hub = nil
end)
-- Для проверки с сервера
shared.Hub = { launch = launch, halt = halt, press = press, aim = aim, runs = runs, items = ITEMS, byid = BYID }
return `Скриптов в меню: {#ITEMS}`
