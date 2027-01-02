-- Проверка Мглеца без игры: настоящий код сервера (live/mglets, live/valley) и устройства (src/client/Mglets) работает на заглушках движка
-- со своим временем, пять минут проходят секунд за двадцать. Игроки ходят, бегают, прячутся в доме и гибнут.
--   lune run tests/mglets.luau <минут> <зерно>
-- Переменные: SCENE и DEATH - играть одну сцену и расправу; CLIENT=1 - считать и то, что на экране; CHAOS=1 - игроки выходят, карту меняют;
-- DUMP=файл - позы для картинок (assets/mglets/run.py, POSES); WORLD=файл - дом для картинок (tests/house.py)
local fs, luau, roblox, process = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/process")
local V, CF = roblox.Vector3, roblox.CFrame
local MIN, SEED, SCENE, DEATH, CHAOS = tonumber(process.args[1]) or 10, tonumber(process.args[2]) or 1, process.env.SCENE, process.env.DEATH, process.env.CHAOS
SCENE, DEATH, CHAOS = SCENE ~= "" and SCENE or nil, DEATH ~= "" and DEATH or nil, CHAOS ~= "" and CHAOS or nil
math.randomseed(SEED)
local now = 1000
local queue = {}
local function wake(thread, at, ...) table.insert(queue, { thread = thread, at = at, args = table.pack(...) }) end
local problems = {}
local function resume(thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then table.insert(problems, debug.traceback(thread, tostring(err))) end
end
local task = {
	spawn = function(f, ...) local t = if type(f) == "thread" then f else coroutine.create(f) resume(t, ...) return t end,
	delay = function(n, f, ...) local t = coroutine.create(f) wake(t, now + math.max(n or 0, 1 / 60), ...) return t end,
	wait = function(n) local from = now wake(coroutine.running(), now + math.max(n or 0, 1 / 60)) coroutine.yield() return now - from end,
	cancel = function(t) for i = #queue, 1, -1 do if queue[i].thread == t then table.remove(queue, i) end end end,
}
task.defer = function(f, ...) return task.delay(0, f, ...) end
local function signal()
	local list = {}
	return { Connect = function(_, f) local l = { f = f } table.insert(list, l) return { Disconnect = function() local i = table.find(list, l) if i then table.remove(list, i) end end } end, Fire = function(_, ...) for _, l in table.clone(list) do task.spawn(l.f, ...) end end }
end
local isInst = setmetatable({}, { __mode = "k" })
local BASE = { Part = "BasePart", MeshPart = "BasePart", Model = "PVInstance" }
local boxes = {}
local function new(class)
	local props, attrs, kids, signals, changed = { ClassName = class, Name = class, CanCollide = true, CanQuery = true, CFrame = CF.new() }, {}, {}, {}, {}
	if class == "Humanoid" then props.Health, props.MaxHealth = 100, 100 end
	if class == "Part" then props.Size, props.AssemblyLinearVelocity = V.new(4, 1, 2), V.zero end
	if class == "ScreenGui" then props.AbsoluteSize = roblox.Vector2.new(834, 411) end
	if class == "Sound" then props.IsLoaded, props.TimePosition = true, 0 end
	local self = {}
	isInst[self] = true
	local function detach() if props.Parent then props.Parent:__drop(self) end props.Parent = nil end
	local M = {
		SetAttribute = function(_, n, v) local old = attrs[n] attrs[n] = v if old ~= v and changed[n] then changed[n]:Fire() end end,
		GetAttribute = function(_, n) return attrs[n] end,
		GetAttributeChangedSignal = function(_, n) changed[n] = changed[n] or signal() return changed[n] end,
		GetPropertyChangedSignal = function(_, n) return signal() end,
		GetChildren = function() return table.clone(kids) end,
		GetDescendants = function() local o = {} local function walk(k) for _, c in k do table.insert(o, c) walk(c:GetChildren()) end end walk(kids) return o end,
		FindFirstChild = function(_, n) for _, c in kids do if c.Name == n then return c end end return nil end,
		FindFirstChildOfClass = function(_, n) for _, c in kids do if c.ClassName == n then return c end end return nil end,
		FindFirstChildWhichIsA = function(_, n) for _, c in kids do if c:IsA(n) then return c end end return nil end,
		IsA = function(_, n) return class == n or BASE[class] == n or n == "Instance" end,
		IsDescendantOf = function(_, o) if not rawget(o, "x") and getmetatable(o).ws then o = getmetatable(o).ws end local p = props.Parent while p do if p == o then return true end p = p.Parent end return false end,
		Destroy = function() for _, c in table.clone(kids) do c:Destroy() end detach() props.dead = true end,
		ClearAllChildren = function() for _, c in table.clone(kids) do c:Destroy() end end,
		Clone = function() local c = new(class) for k, v in props do if k ~= "Parent" then c[k] = v end end for k, v in attrs do c:SetAttribute(k, v) end return c end,
		PivotTo = function(_, at) local r = self:FindFirstChild("HumanoidRootPart") if r then r.CFrame = at end end,
		UnequipTools = function() end, Play = function() end, ScaleTo = function() end, Emit = function() end, Stop = function() end,
		WaitForChild = function(_, n) return self:FindFirstChild(n) end,
		__drop = function(_, c) local i = table.find(kids, c) if i then table.remove(kids, i) end end,
		__take = function(_, c) table.insert(kids, c) end,
	}
	setmetatable(self, {
		__index = function(_, k)
			if M[k] then return M[k] end
			if k == "Position" then return props.CFrame.Position end
			if k == "Triggered" or k == "CharacterAdded" or k == "Died" then signals[k] = signals[k] or signal() return signals[k] end
			if props[k] ~= nil then return props[k] end
			for _, c in kids do if c.Name == k then return c end end
			return nil
		end,
		__newindex = function(_, k, v)
			if k == "Parent" then if props.dead and v then error(`The Parent property of {props.Name} is locked`, 2) end detach() props.Parent = v if v then v:__take(self) end
			elseif k == "Position" and typeof(v) == "Vector3" then props.CFrame = CF.new(v) * props.CFrame.Rotation
			else
				if k == "CFrame" and typeof(v) == "CFrame" and (v.X ~= v.X or v.Y ~= v.Y) then error("место не число", 2) end
				props[k] = v
			end
		end,
		__tostring = function() return props.Name end,
	})
	return self
end
local Random = { new = function(seed)
	local r = seed or math.random(1, 2 ^ 30)
	local function nx() r = (r * 1103515245 + 12345) % 2147483648 return r / 2147483648 end
	nx() nx()
	return { NextNumber = function(_, a, b) local v = nx() return if a then a + (b - a) * v else v end, NextInteger = function(_, a, b) return a + math.floor(nx() * (b - a + 1)) end }
end }
local function look(from, to, up)
	local back = (from - to).Unit
	local right = (up or V.yAxis):Cross(back)
	right = if right.Magnitude < 1e-4 then V.xAxis else right.Unit
	local top = back:Cross(right)
	return CF.new(from.X, from.Y, from.Z, right.X, top.X, back.X, right.Y, top.Y, back.Y, right.Z, top.Z, back.Z)
end
local CFrame = setmetatable({ lookAt = look, lookAlong = function(from, way, up) return look(from, from + way, up) end }, { __index = CF })
local workspace = new("Workspace")
workspace.Terrain = new("Terrain")
workspace.GetServerTimeNow = nil
local Land
local rays = 0
local function ray(from, way)
	rays += 1
	local best, normal, item = nil, V.yAxis, workspace.Terrain
	if way.X == 0 and way.Z == 0 and way.Y < 0 then
		local h = Land.height(from.X, from.Z)
		if from.Y >= h and from.Y + way.Y <= h then best = (from.Y - h) / -way.Y end
	else
		local n = math.max(2, math.ceil(way.Magnitude / 5))
		for i = 0, n do local p = from + way * (i / n) if p.Y < Land.height(p.X, p.Z) then if i > 0 then best = i / n end break end end
	end
	local home = workspace.__home
	if home then
		local t = math.clamp((home - from):Dot(way) / way:Dot(way), 0, 1)
		if (from + way * t - home).Magnitude < 34 then
			for _, b in boxes do
				if b.Parent and b.CanCollide and b.CanQuery ~= false and b.ClassName == "Part" then
					local cf, s = b.CFrame, b.Size / 2
					local o, d = cf:PointToObjectSpace(from), cf:VectorToObjectSpace(way)
					local lo, hi, ax = 0, 1, nil
					for _, a in { "X", "Y", "Z" } do
						if math.abs(d[a]) < 1e-9 then if math.abs(o[a]) > s[a] then lo = 2 end
						else local t1, t2 = (-s[a] - o[a]) / d[a], (s[a] - o[a]) / d[a] if t1 > t2 then t1, t2 = t2, t1 end if t1 > lo then lo, ax = t1, a end hi = math.min(hi, t2) end
					end
					if lo <= hi and ax and (not best or lo < best) then best, item = lo, b normal = V.yAxis end
				end
			end
		end
	end
	return if best then { Position = from + way * best, Normal = normal, Instance = item, Distance = way.Magnitude * best } else nil
end
local players = new("Players")
local list = {}
local real = { Pathfinding = { CreatePath = function() return { ComputeAsync = function(p, a, b) p.Status = if math.random() < 0.6 then roblox.Enum.PathStatus.Success else roblox.Enum.PathStatus.NoPath p.w = { { Position = a }, { Position = (a + b) / 2 }, { Position = b } } end, GetWaypoints = function(p) return p.w end } end } }
local ws = setmetatable({}, { ws = workspace, __index = function(_, k)
	if k == "Raycast" then return function(_, a, w) return ray(a, w) end elseif k == "GetServerTimeNow" then return function() return now end end
	return workspace[k] end, __newindex = function(_, k, v) workspace[k] = v end, __eq = function() return true end })
for _, name in { "SetAttribute", "GetAttribute", "GetAttributeChangedSignal", "GetChildren", "FindFirstChild", "__drop", "__take" } do end
isInst[ws] = true
local storage = new("ReplicatedStorage")
local modules = {}
local env
local services = {
	Players = { GetPlayers = function() return table.clone(list) end }, ReplicatedStorage = { WaitForChild = function(_, n) return n end }, PathfindingService = real.Pathfinding, Debris = { AddItem = function(_, i, t) task.delay(t or 10, function() if i.Parent then i:Destroy() end end) end },
	RunService = { Heartbeat = { Wait = function() return task.wait() end } }, Lighting = new("Lighting"),
	InsertService = { LoadAsset = function() local m = new("Model") local p = new("MeshPart") p.Parent = m return m end },
	TweenService = { Create = function() return { Play = function() end } end },
}
local shared = {}
env = {
	Vector3 = V, CFrame = CFrame, Vector2 = roblox.Vector2, Color3 = roblox.Color3, Enum = roblox.Enum, Random = Random, task = task, shared = shared, workspace = ws,
	Instance = { new = function(c) local i = new(c) if c == "Part" then table.insert(boxes, i) end return i end }, RaycastParams = { new = function() return {} end },
	game = { GetService = function(_, n) return services[n] or error("нет службы " .. n) end }, require = function(n) return modules[n] end,
	typeof = function(v) return if isInst[v] then "table" else typeof(v) end, os = { clock = function() return now end, time = function() return now end },
	warn = function(...) local o = {} for _, v in { ... } do table.insert(o, tostring(v)) end table.insert(problems, table.concat(o, " ")) end,
}
local code = {}
for _, path in { "src/shared/Land.luau", "src/shared/Mglets.luau", "live/valley.luau", "live/mglets.luau", "src/client/Mglets.client.luau" } do code[path] = luau.compile((fs.readFile(path):gsub("grid%[Vector3.new%(x, 0, z%)%]", "grid[x .. ' ' .. z]"):gsub("rig.parts, rig.base = parts, base", "%0 shared.Rig = rig"):gsub("local key = Vector3.new%((.-), 0, (.-)%)\n", "local key = (%1) .. ' ' .. (%2)\n")), { debugLevel = 2 }) end
local function load(path, ...) return luau.load(code[path], { debugName = path:match("[^/]+$"), environment = env })(...) end
workspace:SetAttribute("Map", "valley")
modules.Land = load("src/shared/Land.luau")
Land = modules.Land
Land.refresh()
modules.Mglets = load("src/shared/Mglets.luau")
local api = { connect = function(s, f) return s:Connect(f) end, onStop = function() end, spawn = function(f) task.spawn(f) end, add = function(i, p) i.Parent = p return i end, eachPlayer = function(f) for _, p in list do f(p) end end }
local stats = { kills = 0, wake = 0 }
shared.Gore = { splash = function(at) assert(at and at.X == at.X) stats.splash = (stats.splash or 0) + 1 end, shake = function() end, wound = function(h) h.Health = 0 end }
shared.MonsterFx = { bleed = function() end }
shared.SlamFx = function() end
-- Игроки: бродят, бегут, стоят, прячутся в доме; смотрят куда попало
local function person(name)
	local p = new("Player")
	p.Name = name
	local way, look_, mode, till = V.xAxis, V.zAxis, "walk", 0
	local function spawnNow()
		if p.Character then p.Character:Destroy() end
		local c = new("Model") c.Name = name
		local r, h, head = new("Part"), new("Humanoid"), new("Part")
		r.Name, head.Name = "HumanoidRootPart", "Head"
		r.Parent, h.Parent, head.Parent = c, c, c
		local a, d = math.random() * 6.28, 60 + math.random() * 70
		local x, z = 84 + math.cos(a) * d, -62 + math.sin(a) * d
		r.CFrame = CF.new(x, Land.height(x, z) + 3, z)
		c.Parent = workspace
		p.Character = c
	end
	spawnNow()
	table.insert(list, p)
	task.spawn(function()
		while true do
			local dt = task.wait(1 / 30)
			local c = p.Character
			local r, h = c:FindFirstChild("HumanoidRootPart"), c:FindFirstChildOfClass("Humanoid")
			if not r or not c.Parent then task.wait(3) spawnNow() elseif h.Health <= 0 then
				stats.kills += 1
				stats["смерть " .. tostring(workspace:GetAttribute("MgletsDeath"))] = (stats["смерть " .. tostring(workspace:GetAttribute("MgletsDeath"))] or 0) + 1
				task.wait(5)
				spawnNow()
			elseif not r.Anchored then
				if now > till then
					mode = ({ "walk", "walk", "run", "still", "house" })[math.random(5)]
					till = now + (if mode == "house" then 60 + math.random() * 50 else 4 + math.random() * 20)
					local a = math.random() * 6.28
					way = V.new(math.cos(a), 0, math.sin(a))
				end
				if math.random() < 0.03 then local a = math.random() * 6.28 look_ = V.new(math.cos(a), -0.1, math.sin(a)).Unit end
				local m = workspace:FindFirstChild("Mglets")
				if m and math.random() < 0.01 then look_ = (m.Root.Position - r.Position).Unit end
				p:SetAttribute("Gaze", look_)
				local speed = if mode == "walk" then 12 elseif mode == "run" then 16 else 0
				local at = r.Position + way * speed * dt
				if mode == "house" and shared.Homes then
					local home = shared.Homes[1].at
					at = (home * CF.new(math.sin(now * 0.4) * 9, 0, math.cos(now * 0.3) * 6)).Position
					at = V.new(at.X, home.Position.Y - shared.Homes[1].size.Y / 2 + 3, at.Z)
				else
					at = V.new(math.clamp(at.X, -700, 700), 0, math.clamp(at.Z, -700, 700))
					at = V.new(at.X, Land.height(at.X, at.Z) + 3, at.Z)
				end
				r.AssemblyLinearVelocity = way * speed
				r.CFrame = CF.new(at)
			end
		end
	end)
end
person("Один") person("Два")
workspace:SetAttribute("ValleyReady", 1)
task.spawn(function() load("live/valley.luau", api) end)
task.spawn(function() shared.MgletsScene, shared.MgletsDeath = SCENE, DEATH load("live/mglets.luau", api) end)
local plans, last, began, tally, order = {}, nil, now, {}, {}
local longest, jumps, lastAt, worst = {}, 0, nil, 0
local planAt = now
local steps = 0
local lastHop, seen = nil, 0
local low, high = math.huge, -math.huge
task.spawn(function()
	while true do
		task.wait()
		local h = shared.Homes and shared.Homes[1]
		if h and not workspace.__home then workspace.__home = h.at.Position end
		local m = workspace:FindFirstChild("Mglets")
		if m then
			local at, hop = m.Root.Position, m:GetAttribute("Hop")
			if lastAt and hop == lastHop then local v = (at - lastAt).Magnitude * 60 if v > 400 and steps < 8 then steps += 1 print("рывок", workspace:GetAttribute("MgletsPlan"), m:GetAttribute("Act"), m:GetAttribute("Clip"), lastAt, at, "земля", math.round(Land.height(at.X, at.Z))) end if v > worst then worst = v stats.worst = `{math.round(v)} ({workspace:GetAttribute("MgletsPlan")}, {m:GetAttribute("Act")}, {m:GetAttribute("Clip")})` end end
			if lastAt and hop ~= lastHop then for _, p in list do local r = p.Character:FindFirstChild("HumanoidRootPart") if r and (r.Position - at).Magnitude < 14 then seen += 1 end end end
			lastAt, lastHop = at, hop
			if not m:GetAttribute("Cling") then local gap = at.Y - 3 - Land.height(at.X, at.Z) low, high = math.min(low, gap), math.max(high, gap) end
		end
		local plan = workspace:GetAttribute("MgletsLast")
		local cur = workspace:GetAttribute("MgletsPlan")
		if cur ~= last then
			if last then longest[last] = math.max(longest[last] or 0, now - planAt) end
			planAt, last = now, cur
			if plan then tally[plan] = (tally[plan] or 0) + 1 workspace:SetAttribute("MgletsLast", nil) end
		end
	end
end)
local frames = {}
if process.env.CLIENT then -- устройство первого игрока: те же кадры, что в игре
	local S2 = process.env.DUMP
	local hooks, steps2 = {}, {}
	local cam = new("Camera")
	cam.FieldOfView, cam.ViewportSize = 70, roblox.Vector2.new(834, 411)
	workspace.CurrentCamera = cam
	services.RunService.PreSimulation = { Connect = function(_, f) table.insert(hooks, f) end }
	services.RunService.BindToRenderStep = function(_, _, _, f) table.insert(steps2, f) end
	local me = list[1]
	local g = new("PlayerGui") g.Name = "PlayerGui" g.Parent = me
	services.Players.LocalPlayer = me
	local gait = {}
	modules.Gait = gait
	env.script = { Parent = { WaitForChild = function(_, n) return n end } }
	env.UDim2, env.UDim, env.NumberSequence, env.NumberSequenceKeypoint = roblox.UDim2, roblox.UDim, roblox.NumberSequence, roblox.NumberSequenceKeypoint
	env.TweenInfo = { new = function(...) return { ... } end }
	code.c = code["src/client/Mglets.client.luau"]
	task.spawn(load, "src/client/Mglets.client.luau")
	local seenKey, stay, lastKey, drop, lastDeadCam = {}, 0, nil, nil, nil
	local maxSlide, flips, lastCam = 0, 0, nil
	task.spawn(function()
		while true do
			local d = task.wait()
			local c = me.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if r then
				c.Head.CFrame = r.CFrame * CF.new(0, 1.5, 0)
				cam.CFrame = look(r.Position + V.new(0, 1.5, 0), r.Position + V.new(0, 1.5, 0) + (me:GetAttribute("Gaze") or V.zAxis))
			end
			for _, f in hooks do local co = coroutine.create(f) resume(co, d) end
			for _, f in steps2 do local co = coroutine.create(f) resume(co, d) end
			local rig = shared.Rig
			local m = workspace:FindFirstChild("Mglets")
			if rig and m and rig.parts then
				local base, size = rig.base, modules.Mglets.SIZE
				for name, at in rig.parts do
					if at.X ~= at.X or at.Y ~= at.Y then table.insert(problems, "кость не число " .. name) break end
				end
				local own = rig.prey == c
				local key = if rig.scene then rig.scene .. (if own then "+" else "") .. "_" .. math.floor((rig.seconds or 0) / (if rig.scene == "carry" then 1.5 else 0.3)) else m:GetAttribute("Act")
				stay = if key == lastKey then stay + d else 0
				lastKey = key
				if (rig.scene or stay > 0.9 or m:GetAttribute("Act") == "leap" and stay > 0.25) and not seenKey[key] and r then
					seenKey[key] = true
					local pose = {}
					for name, at in rig.parts do
						local rel = base:ToObjectSpace(at)
						pose[name] = { (CF.new(rel.Position / size) * rel.Rotation):GetComponents() }
					end
					local a, b = base:PointToObjectSpace(cam.CFrame.Position) / size, base:PointToObjectSpace(cam.CFrame.Position + cam.CFrame.LookVector * 3) / size
					pose._cam = { a.X, a.Y, a.Z, b.X, b.Y, b.Z, cam.FieldOfView }
					frames[key] = pose
				end
			end
		end
	end)
	shared.Gait, shared.Steps = gait, steps2
end
if CHAOS then
	task.spawn(function()
		while true do -- всё, что может оборваться посреди сцены: вышел игрок, сменилась карта, исчез персонаж
			task.wait(5 + math.random() * 40)
			local what = math.random(6)
			if what == 1 then
				workspace:SetAttribute("MgletsOn", 0) task.wait(math.random() * 4) workspace:SetAttribute("MgletsOn", 1)
			elseif what == 2 then
				local p = list[1] if p then table.remove(list, 1) local c = p.Character c:Destroy() task.wait(6) table.insert(list, p) end
			elseif what == 3 then
				workspace:SetAttribute("Map", "forest") Land.refresh() task.wait(3) workspace:SetAttribute("Map", "valley") Land.refresh()
			elseif what == 4 then
				list[#list]:SetAttribute("GodOn", true) task.wait(10) list[#list]:SetAttribute("GodOn", nil)
			elseif what == 6 then -- тело убрали «Очисткой» или F3X: должен появиться заново и отпустить добычу
				local body = workspace:FindFirstChild("Mglets")
				if body then
					body:Destroy() local since = now
					while now - since < 45 and not workspace:FindFirstChild("Mglets") do task.wait(0.5) end -- не сразу: сначала кончится его пауза
					if (workspace:GetAttribute("MgletsOn") or 0) > 0 and not workspace:FindFirstChild("Mglets") then table.insert(problems, "Мглец не вернулся после того, как его тело убрали") end
				end
			else
				local r = list[1].Character:FindFirstChild("HumanoidRootPart") if r and not r.Anchored then r.CFrame = CF.new(300, Land.height(300, 300) + 3, 300) end
			end
		end
	end)
end
local finish = now + MIN * 60
local clockReal = os.clock()
while now < finish do
	local best, index = math.huge, nil
	for i, q in queue do if q.at < best then best, index = q.at, i end end
	if not index then print("всё остановилось") break end
	local q = table.remove(queue, index)
	now = math.max(now, q.at)
	resume(q.thread, table.unpack(q.args, 1, q.args.n))
	if os.clock() - clockReal > 50 then print("не успел: прошло минут", math.floor((now - 1000) / 6) / 10) break end
end
print("карта",Land.valley(),workspace:GetAttribute("ValleyReady"),workspace:GetAttribute("MgletsOn"),#queue,now)
print(`{MIN} мин, лучей {rays}, дверь выбита: {shared.Homes and shared.Homes[1].door.broken}`)
for k, v in stats do print("  ", k, v) end
print("  от земли", math.round(low * 10) / 10, math.round(high * 10) / 10, "появлений вплотную", seen)
local names = {} for k, v in tally do table.insert(names, `{k} ×{v}`) end table.sort(names) print(table.concat(names, "; "))
local l = {} for k, v in longest do table.insert(l, `{k} {math.round(v)}с`) end print("дольше всего:", table.concat(l, ", "))
local uniq = {} for _, p in problems do uniq[p] = (uniq[p] or 0) + 1 end
for p, n in uniq do print(`ПРОБЛЕМА ×{n}:`, p) end

if process.env.CLIENT then
	print("показания:", shared.Gait.mglets) print("страх:", shared.Gait.fear)
	local k = {} for n in frames do table.insert(k, n) end table.sort(k) print("позы:", table.concat(k, " "))
	if process.env.DUMP then fs.writeFile(process.env.DUMP, require("@lune/serde").encode("json", frames)) end
end

if process.env.WORLD then
	local h = shared.Homes[1]
	h.print(h.windows[1]) h.print(h.windows[2]) h.print(h.windows[3], true) h.door.hit(1) h.door.hit(1) -- следы, чтобы их было видно на снимке
	local out = { parts = {}, ground = {}, trees = {} }
	for _, b in boxes do
		local p, inside = b.Parent, false
		while p do if p.Name == "Valley" then inside = true end p = p.Parent end
		if inside and (b.Transparency or 0) < 0.95 then
			local c = b.Color
			table.insert(out.parts, { n = b.Name, s = { b.Size.X, b.Size.Y, b.Size.Z }, c = { b.CFrame:GetComponents() }, k = { c.R, c.G, c.B }, m = tostring(b.Material):match("[^.]+$"), t = b.Transparency or 0, round = b.Shape ~= nil })
		end
	end
	for x = -40, 200, 3 do for z = -180, 60, 3 do table.insert(out.ground, { x, Land.height(x, z) + 2, z }) end end
	for _, t in Land.trees() do if (t.at - V.new(84, t.at.Y, -62)).Magnitude < 130 then table.insert(out.trees, { t.at.X, t.at.Y + 2, t.at.Z, t.wide }) end end
	fs.writeFile(process.env.WORLD, require("@lune/serde").encode("json", out))
	print("мир", #out.parts, #out.trees)
end
if #problems > 0 then process.exit(1) end
