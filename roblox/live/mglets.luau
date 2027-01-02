-- Ум Мглеца, монстра «Мглистого лога». Он не бежит напролом, а выбирает план: красться за стволами, засада на дереве, бросок со спины,
-- осада дома, отход и заход с другой стороны. Какой план удаётся, тот выбирает чаще. Деревья сервер знает из Land.trees.
-- Тело едет без физики: сервер двигает корень, а src/client/Mglets сглаживает и шевелит кости по атрибутам Act, Aim, Cling.
-- Режим (live/valley.luau) включает его атрибутом workspace.MgletsOn: 0 спит, 1 ночь, 2 Мгла. shared.Homes - дома { at, size, windows, doors }.
local api = ...
local Players, ReplicatedStorage, Pathfinding = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("PathfindingService")
local Land, Mglets = require(ReplicatedStorage:WaitForChild("Land")), require(ReplicatedStorage:WaitForChild("Mglets"))
local SKINS = { Skin = 126450750977205, Bones = 102120095616002 }
local FLAT, STAND = Vector3.new(1, 0, 1), Mglets.STAND
local WALK, SNEAK, RUN, CLIMB = 11, 8, 31, 17
local PERCH = { 24, 36 } -- на какой высоте сидит на стволе
local random = Random.new()

local trees, grid, SIDE = {}, {}, 64
local function near(at, wide) -- деревья вокруг места
	local found = {}
	for x = (at.X - wide) // SIDE, (at.X + wide) // SIDE do
		for z = (at.Z - wide) // SIDE, (at.Z + wide) // SIDE do
			for _, tree in grid[Vector3.new(x, 0, z)] or {} do
				if ((tree.at - at) * FLAT).Magnitude < wide then
					table.insert(found, tree)
				end
			end
		end
	end
	return found
end
local solid = RaycastParams.new()
solid.FilterType, solid.IgnoreWater, solid.RespectCanCollide = Enum.RaycastFilterType.Exclude, true, true
local function floor(x, z, from) -- пол под местом: земля или настил
	local hit = workspace:Raycast(Vector3.new(x, from + 7, z), Vector3.new(0, -40, 0), solid)
	return if hit then hit.Position.Y else Land.height(x, z)
end
-- Видно ли одно место из другого: мешают земля, стены и стволы
local function open(a, b)
	local way = b - a
	if way.Magnitude < 0.1 then
		return true
	elseif workspace:Raycast(a, way, solid) then
		return false
	end
	local flat = way * FLAT
	local long = flat.Magnitude
	for _, tree in near((a + b) / 2, long / 2 + 4) do
		local part = if long > 1 then (tree.at - a):Dot(flat) / (long * long) else 0
		if part > 0.04 and part < 0.96 and ((a + way * part - tree.at) * FLAT).Magnitude < tree.wide then
			return false
		end
	end
	return true
end

local me -- { model, root, at, face, state, ... }
local skills = { creep = 1, tree = 1.2, back = 1, siege = 1 } -- насколько удаётся план
local function act(name)
	if me.model:GetAttribute("Act") ~= name then
		me.model:SetAttribute("Act", name)
	end
end
local function voice(kind) -- звук играет устройство: call, hiss, growl, scream, creak, strike, tear, pain
	me.voices = (me.voices or 0) + 1
	me.model:SetAttribute("Voice", `{kind} {me.voices}`)
end
local function clip(name) -- сцена по кадрам (Mglets.clip): устройства считают её от времени начала
	me.model:SetAttribute("Clip", if name then `{name} {workspace:GetServerTimeNow()}` else nil)
end
local function grasp(tree) -- за какой ствол держится
	me.model:SetAttribute("Trunk", if tree then Vector3.new(tree.at.X, tree.wide * 0.8, tree.at.Z) else nil)
end
local function place(frame)
	me.at = frame.Position
	me.root.CFrame = frame * CFrame.new(0, STAND, 0)
end
local function stand(at, way) -- на земле, лицом по way; по склону не наклоняется, ноги достанут сами
	way *= FLAT
	me.face = if way.Magnitude > 0.05 then (me.face or way.Unit):Lerp(way.Unit, 0.28) else me.face or -Vector3.zAxis
	me.face = if me.face.Magnitude > 0.05 then me.face.Unit else way.Unit
	place(CFrame.lookAlong(Vector3.new(at.X, floor(at.X, at.Z, at.Y), at.Z), me.face))
end
local function folk() -- за кем охотится: игроки, а при проверках из чата ещё и куклы (shared.MgletsBait)
	local list = Players:GetPlayers()
	for _, item in shared.MgletsBait or {} do
		table.insert(list, item)
	end
	return list
end
local function body(player)
	local character = player.Character
	local root, humanoid = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 and not player:GetAttribute("IsMonster") and not player:GetAttribute("GodOn") and root:IsDescendantOf(workspace) then
		return root, humanoid
	end
	return nil
end
local function looks(root, at) -- смотрит ли игрок в сторону места: -1 спиной .. 1 прямо
	local way = (at - root.Position) * FLAT
	return if way.Magnitude > 0.1 then way.Unit:Dot((root.CFrame.LookVector * FLAT).Unit) else 1
end
local function lamp(player) -- горит ли фонарь в руках
	local tool = player.Character and player.Character:FindFirstChild("Фонарик")
	local lens = tool and tool:FindFirstChild("Lens")
	local light = lens and lens:FindFirstChildWhichIsA("Light")
	return light ~= nil and light.Enabled
end
local function home(at) -- в каком доме это место
	for _, item in shared.Homes or {} do
		local spot = item.at:PointToObjectSpace(at)
		if math.abs(spot.X) < item.size.X / 2 and math.abs(spot.Z) < item.size.Z / 2 and math.abs(spot.Y) < item.size.Y / 2 + 2 then
			return item
		end
	end
	return nil
end
-- Кого замечает: свет фонаря виден издалека, бег слышно, присевшего в зарослях - почти вплотную
local function notice()
	local best, most = nil, 0
	local angry = workspace:GetAttribute("MgletsOn") == 2
	for _, player in folk() do
		local root, humanoid = body(player)
		if root then
			local far = (root.Position - me.at).Magnitude
			local speed = (root.AssemblyLinearVelocity * FLAT).Magnitude
			local hear = if speed > 18 then 130 elseif speed > 6 then 60 else 16
			local see = (if lamp(player) then 210 else 95) * (if Land.forest(root.Position.X, root.Position.Z) > 0.6 then 0.7 else 1)
			if speed < 9 and humanoid.HipHeight < 1.2 then
				see *= 0.5
			end
			local range = math.max(hear, if open(me.at + Vector3.new(0, 9, 0), root.Position + Vector3.new(0, 1, 0)) then see else 0) * (if angry then 1.5 else 1)
			if far < range then
				local alone = 200
				for _, other in folk() do
					local friend = other ~= player and body(other)
					alone = if friend then math.min(alone, (friend.Position - root.Position).Magnitude) else alone
				end
				local score = (1 - far / range) + alone / 200 * 0.7 + (1 - humanoid.Health / humanoid.MaxHealth) * 0.5 + (if me.prey == player then 0.4 else 0)
				if score > most then
					best, most = player, score
				end
			end
		end
	end
	return best
end

-- Движение к цели по земле. Стены обходит по пути движка, каждый вызов - один шаг
local function move(goal, speed, delta)
	local way = (goal - me.at) * FLAT
	if way.Magnitude < 1.5 then
		return true
	end
	local ahead = workspace:Raycast(me.at + Vector3.new(0, 4, 0), way.Unit * math.min(way.Magnitude, 16), solid)
	local step = goal
	if ahead and ahead.Instance ~= workspace.Terrain then
		if not me.path or os.clock() - me.pathAt > 1.5 then
			me.pathAt = os.clock()
			local path = Pathfinding:CreatePath({ AgentRadius = 4, AgentHeight = 10, AgentCanJump = true })
			local ok = pcall(path.ComputeAsync, path, me.at + Vector3.yAxis, goal)
			me.path, me.point = if ok and path.Status == Enum.PathStatus.Success then path:GetWaypoints() else {}, 2
		end
	end
	if me.path then
		local point = me.path[me.point]
		if point and ((point.Position - me.at) * FLAT).Magnitude < 3 then
			me.point += 1
			point = me.path[me.point]
		end
		if point then
			step = point.Position
		elseif os.clock() - me.pathAt > 1.5 then
			me.path = nil
		end
	end
	way = (step - me.at) * FLAT
	if way.Magnitude > 0.1 then
		-- Стволы огибает
		local turn = way.Unit
		for _, tree in near(me.at + turn * 5, 7) do
			local off = (me.at - tree.at) * FLAT
			if off.Magnitude > 0.1 and off.Magnitude < 7 and -off.Unit:Dot(turn) > 0.3 and (goal - tree.at).Magnitude > 5 then
				turn = (turn + off.Unit * (7 - off.Magnitude) / 7 + off.Unit:Cross(Vector3.yAxis) * 0.4).Unit
			end
		end
		stand(me.at + turn * math.min(speed * delta, way.Magnitude), turn)
	end
	return false
end
local function frames(seconds, each) -- плавное движение: each(доля); прерывается, если монстра убрали
	local mine, began = me, os.clock()
	while me == mine and mine.root.Parent do
		local part = math.min((os.clock() - began) / seconds, 1)
		each(part)
		if part >= 1 then
			return true
		end
		task.wait()
	end
	return false
end
-- Место на стволе: брюхом к коре, головой вверх (или вниз, когда высматривает добычу)
local function bark(tree, high, side, down)
	local out = side.Unit
	local at = tree.at + Vector3.new(0, high, 0) + out * tree.wide * 0.8
	return CFrame.fromMatrix(at, (if down then -Vector3.yAxis else Vector3.yAxis):Cross(out), out)
end
local function climb(tree, side)
	local foot = tree.at + side.Unit * (tree.wide + 4)
	local from = me.root.CFrame * CFrame.new(0, -STAND, 0)
	local low, high = bark(tree, 5, side), random:NextNumber(PERCH[1], PERCH[2])
	act("climb")
	grasp(tree)
	me.model:SetAttribute("Cling", true)
	if not frames(0.45, function(part)
		place(from:Lerp(low, part))
	end) then
		return
	end
	frames((high - 5) / CLIMB, function(part)
		place(bark(tree, 5 + (high - 5) * part, side))
	end)
	me.tree, me.side, me.high, me.foot = tree, side, high, foot
	act("perch")
end
-- Прыжок дугой из одного места в другое
local function leap(goal, height, seconds, name)
	local from = me.root.CFrame * CFrame.new(0, -STAND, 0)
	act(name or "leap")
	return frames(seconds, function(part)
		place(from:Lerp(goal, part) + Vector3.new(0, height * 4 * part * (1 - part), 0))
	end)
end
local function hop(tree) -- с дерева на дерево
	local side = (me.tree.at - tree.at) * FLAT
	local high = random:NextNumber(PERCH[1], PERCH[2])
	local far = side.Magnitude
	me.model:SetAttribute("Cling", false)
	if leap(bark(tree, high, side), 5 + far * 0.1, 0.35 + far / 75) then
		grasp(tree)
		me.model:SetAttribute("Cling", true)
		me.tree, me.side, me.high = tree, side, high
		voice("creak")
		act("perch")
	end
end
local function down() -- слезть без шума
	if not me.tree then
		return
	end
	local tree, side, high = me.tree, me.side, me.high
	act("climb")
	frames((high - 4) / CLIMB / 1.4, function(part)
		place(bark(tree, high - (high - 4) * part, side, true))
	end)
	me.tree = nil
	me.model:SetAttribute("Cling", false)
	local at = tree.at + side.Unit * (tree.wide + 5)
	leap(CFrame.lookAlong(Vector3.new(at.X, floor(at.X, at.Z, at.Y), at.Z), side.Unit), 1, 0.35)
	me.face = side.Unit
end

-- КРОВЬ И РАСПРАВА. Удар лапой рвёт и отбрасывает; добитого, раненого или просто попавшегося Мглец хватает: прижимает к земле и грызёт,
-- утаскивает в темноту или затаскивает на дерево. Кровь - общая с «Пауком» (shared.Gore)
local function splash(at, count, far, way)
	if shared.Gore then
		task.spawn(pcall, shared.Gore.splash, at, count, far, way)
	end
end
local function bleed(part, count)
	if shared.MonsterFx and shared.MonsterFx.bleed then
		task.spawn(pcall, shared.MonsterFx.bleed, part, count)
	end
end
local function jolt(character, power)
	if shared.Gore then
		task.spawn(pcall, shared.Gore.shake, character, power)
	end
end
local function slash(player, amount, push)
	local root, humanoid = body(player)
	if not root or player.Character:FindFirstChildOfClass("ForceField") then
		return false
	end
	voice("strike")
	local way = (root.Position - me.at) * FLAT
	way = if way.Magnitude > 0.1 then way.Unit else me.face
	splash(root.Position, 12, 18, way * 0.9)
	bleed(root, 30)
	jolt(player.Character, 2.5)
	humanoid:TakeDamage(amount * (if workspace:GetAttribute("MgletsOn") == 2 then 1.3 else 1))
	root.AssemblyLinearVelocity = way * push + Vector3.new(0, push * 0.5, 0)
	return true
end
local held -- { character, root, humanoid }
local function release(at, push) -- отпустить: тело падает туда, где было в сцене
	local prey = held
	held = nil
	if me then
		me.model.Prey.Value = nil
		clip(nil)
	end
	if prey and prey.root.Parent then
		if at then
			prey.root.CFrame = at
		end
		prey.root.Anchored = false
		prey.humanoid.PlatformStand = false
		if push then
			prey.root.AssemblyLinearVelocity = push
		end
	end
	return prey
end
local function kill(at, push)
	local prey = release(at, push)
	if prey and prey.root.Parent then
		local spot = prey.root.Position
		voice("tear")
		jolt(prey.character, 4)
		if shared.Gore then
			pcall(shared.Gore.wound, prey.humanoid, prey.character, 1e5)
		end
		prey.humanoid.Health = 0
		splash(spot, 26, 26)
		bleed(prey.root, 60)
	end
end
local function wait_(seconds) -- ждать посреди сцены; ложь - сцена сорвалась
	local mine, till = me, os.clock() + seconds
	while os.clock() < till do
		task.wait()
		if me ~= mine or not me then
			return false
		end
	end
	return held ~= nil and held.root.Parent ~= nil and held.humanoid.Health > 0
end
local function seize(player)
	local root, humanoid = body(player)
	if not root or player.Character:FindFirstChildOfClass("ForceField") then
		return false
	end
	humanoid:UnequipTools()
	humanoid.PlatformStand, root.Anchored = true, true
	held = { character = player.Character, root = root, humanoid = humanoid }
	me.model.Prey.Value = player.Character
	voice("scream")
	return true
end
local function mouth() -- где сейчас пасть (на сервере костей нет, поэтому примерно)
	return me.root.CFrame * CFrame.new(0, 5.2, -7.6)
end
local DEATHS = {}
function DEATHS.maul(player) -- прижал к земле и грызёт
	clip("maul")
	act("stand")
	local began = os.clock()
	local spot = (me.root.CFrame * CFrame.new(0, -STAND, 0) * CFrame.new(Mglets.LIE)).Position
	local high = floor(spot.X, spot.Z, me.at.Y) - me.at.Y
	local lying = Mglets.lying(me.root.CFrame * CFrame.new(0, -STAND, 0), high)
	held.root.CFrame = lying
	for index, at in Mglets.BITES do
		if not wait_(at - (os.clock() - began)) then
			release(lying)
			return
		elseif index == #Mglets.BITES then
			kill(lying)
			clip(nil)
			me.model:SetAttribute("Clip", `maul {workspace:GetServerTimeNow() - at}`) -- доигрывает: поднимает морду и ревёт
			task.wait(0.8)
			if me then
				voice("call")
				task.wait(Mglets.FEED - at - 0.8)
			end
		else
			voice(if index == 1 then "strike" else "tear")
			splash(lying.Position + lying.UpVector * 1.2, 9, 15)
			bleed(held.root, 34)
			jolt(held.character, 3)
			held.humanoid.Health -= math.min(held.humanoid.MaxHealth * 0.12, held.humanoid.Health - 1) -- добивает последний укус
		end
	end
	if me then
		clip(nil)
	end
end
local function rend() -- мотает в пасти и отшвыривает
	clip("shake")
	local began = os.clock()
	for _, at in Mglets.SHAKES do
		if not wait_(at - (os.clock() - began)) then
			release(mouth())
			return
		end
		voice("strike")
		splash(mouth().Position, 8, 20)
		bleed(held.root, 30)
		jolt(held.character, 3)
	end
	local side = me.root.CFrame.RightVector * (if random:NextNumber() < 0.5 then -1 else 1)
	kill(mouth(), side * 55 + Vector3.new(0, 22, 0))
end
function DEATHS.drag(player) -- уносит в темноту от остальных, за ним тянется кровь
	clip("carry")
	act("run")
	local away = Vector3.zero
	for _, other in folk() do
		local friend = other ~= player and body(other)
		if friend then
			local way = (me.at - friend.Position) * FLAT
			away += way.Unit / math.max(way.Magnitude, 5)
		end
	end
	away = if away.Magnitude > 1e-3 then away.Unit else CFrame.Angles(0, random:NextNumber(-1, 1), 0) * -me.face
	local began, dripped, moan = os.clock(), 0, 1.4
	me.path = nil
	while os.clock() - began < 3.6 do
		move(me.at + away * 40, RUN * 0.75, task.wait())
		if not me then
			release()
			return
		elseif not held or not held.root.Parent or held.humanoid.Health <= 0 then
			break
		elseif os.clock() - began > dripped then
			dripped += 0.3
			splash(mouth().Position, 2, 9)
		end
		if os.clock() - began > moan then
			moan = math.huge
			voice("growl")
		end
	end
	if held then
		act("stand")
		rend()
	end
end
function DEATHS.snatch(player, tree) -- тащит на дерево: сверху капает, потом падает тело
	clip("carry")
	local side = (me.at - tree.at) * FLAT
	side = if side.Magnitude > 1 then side else -me.face
	local goal, began = tree.at + side.Unit * (tree.wide + 4), os.clock()
	act("run")
	while me and held and os.clock() - began < 3 and not move(goal, RUN * 0.9, task.wait()) do
	end
	if me and held then
		climb(tree, side)
	end
	if me and held then
		splash(mouth().Position, 6, 45)
		if wait_(0.7) then
			rend()
		end
	end
	if held then
		release(me and mouth())
	end
	if me then
		act("perch")
		task.wait(1.6)
	end
	if me then
		voice("call")
		down()
	end
end
-- Удар по дотянувшейся добыче: лапой или сразу расправа. Возвращает, попал ли
local function attack(player, amount, push, chance)
	local root, humanoid = body(player)
	if not root then
		return false
	end
	local angry = workspace:GetAttribute("MgletsOn") == 2
	local final = humanoid.Health <= amount * (if angry then 1.3 else 1) or random:NextNumber() < chance + (if angry then 0.2 else 0)
	if not final then
		clip(if (me.root.CFrame:PointToObjectSpace(root.Position)).X < 0 then "swipeL" else "swipeR")
		task.wait(Mglets.SWIPE)
		local hit = me and root.Parent and ((root.Position - me.at) * FLAT).Magnitude < 14 and math.abs(root.Position.Y - me.at.Y) < 10 and slash(player, amount, push)
		task.wait(0.42)
		if me then
			clip(nil)
		end
		return hit and true or false
	end
	if ((root.Position - me.at) * FLAT).Magnitude > 15 or not seize(player) then
		return false
	end
	local tree, close = nil, 42
	for _, item in near(me.at, close) do
		local gap = ((item.at - me.at) * FLAT).Magnitude
		if gap < close and gap > 5 then
			tree, close = item, gap
		end
	end
	local pick = shared.MgletsDeath or if home(me.at) then "maul" else ({ "maul", "drag", if tree then "snatch" else "drag" })[random:NextInteger(1, 3)]
	workspace:SetAttribute("MgletsDeath", pick)
	local ok, problem = pcall(DEATHS[pick], player, tree)
	if held then
		release(me and mouth())
	end
	if me then
		clip(nil)
	end
	if not ok then
		error(problem, 0)
	end
	return true
end
local function learn(plan, good)
	skills[plan] = math.clamp(skills[plan] * (if good then 1.35 else 0.75), 0.35, 3)
	workspace:SetAttribute("MgletsMind", `{plan} {if good then "удался" else "сорвался"}; крадётся {math.round(skills.creep * 100) / 100}, дерево {math.round(skills.tree * 100) / 100}, спина {math.round(skills.back * 100) / 100}, осада {math.round(skills.siege * 100) / 100}`)
end
local function flee(from, seconds) -- уйти из виду и вернуться с другой стороны
	me.plan, me.fleeing, me.scared = "away", os.clock() + seconds, from
	me.path = nil
end
local function finish(plan, hit)
	learn(plan, hit)
	local root = me.prey and body(me.prey)
	flee(if root then root.Position else me.at, if hit then random:NextNumber(5, 9) else random:NextNumber(7, 12))
end

local PLANS = {}
-- Красться: от ствола к стволу, только когда добыча смотрит в сторону; под взглядом стоит за деревом и выглядывает
function PLANS.creep(root, delta)
	local far = ((root.Position - me.at) * FLAT).Magnitude
	local seen = looks(root, me.at) > 0.45 and open(root.Position + Vector3.new(0, 1.5, 0), me.at + Vector3.new(0, 7, 0))
	if far < 30 and not seen then
		me.plan, me.since = "back", os.clock()
		return
	end
	if not me.cover or os.clock() > me.hold and not seen then -- следующий ствол: ближе к добыче, но сам за ним не виден
		local best, least = nil, math.huge
		for _, tree in near(me.at, 75) do
			local gap, hop_ = ((tree.at - root.Position) * FLAT).Magnitude, ((tree.at - me.at) * FLAT).Magnitude
			if gap > 20 and gap < far - 4 and tree ~= me.cover then
				local score = gap * 0.8 + hop_ * 0.6 + random:NextNumber(0, 14) + math.max(looks(root, tree.at), 0) * 25
				if score < least then
					best, least = tree, score
				end
			end
		end
		me.cover, me.hold = best, os.clock() + random:NextNumber(3, 6)
		if not best then -- дальше открытое место: обходит его по опушке, пока не окажется за спиной
			if not seen and far < 100 and looks(root, me.at) < 0 then
				me.plan, me.since = "back", os.clock()
				return
			end
			for _, tree in near(root.Position, 130) do
				local score = looks(root, tree.at) * 60 + ((tree.at - me.at) * FLAT).Magnitude * 0.5 + ((tree.at - root.Position) * FLAT).Magnitude * 0.4
				if score < least and ((tree.at - root.Position) * FLAT).Magnitude > 20 then
					best, least = tree, score
				end
			end
			me.cover = best
			if not best then
				me.plan, me.since = "back", os.clock()
				return
			elseif os.clock() - me.since > 50 then -- не подобраться: попробует иначе
				finish("creep", false)
				return
			end
		end
	end
	local behind = (me.cover.at - root.Position) * FLAT
	local spot = me.cover.at + behind.Unit * (me.cover.wide + 4)
	if ((spot - me.at) * FLAT).Magnitude > 2.5 then
		act("sneak")
		move(spot, if seen then RUN * 0.8 else SNEAK * 1.6, delta) -- заметили на открытом месте - мигом за ствол
	else
		stand(me.at, root.Position - me.at)
		grasp(me.cover) -- рука на стволе, из-за которого выглядывает
		act(if seen then "still" else "peek")
	end
end
-- Засада: забраться на дерево впереди на пути добычи, перепрыгивать за ней и упасть сверху
function PLANS.tree(root)
	local way = root.AssemblyLinearVelocity * FLAT
	local ahead = root.Position + (if way.Magnitude > 4 then way.Unit * 42 else -(root.CFrame.LookVector * FLAT).Unit * 12)
	if not me.tree then
		local best, least = nil, math.huge
		for _, tree in near(me.at, 60) do
			local score = ((tree.at - me.at) * FLAT).Magnitude + ((tree.at - ahead) * FLAT).Magnitude * 0.8
			if score < least and ((tree.at - root.Position) * FLAT).Magnitude > 22 then
				best, least = tree, score
			end
		end
		if not best then
			me.plan = "creep"
			return
		end
		local side = (best.at - root.Position) * FLAT
		me.climbing = best
		local goal = best.at + side.Unit * (best.wide + 3)
		act("run")
		local began = os.clock()
		while me and me.plan == "tree" and os.clock() - began < 7 and not move(goal, RUN * 0.75, task.wait()) do
		end
		if me and me.plan == "tree" then
			climb(best, side)
			me.hold = os.clock() + random:NextNumber(1, 2)
		end
		return
	end
	local gap = (root.Position - me.tree.at) * FLAT
	local drop = me.at.Y - root.Position.Y
	if gap.Magnitude < 25 and drop > 6 and home(root.Position) == nil and (looks(root, me.at) < 0.75 or gap.Magnitude < 15) then
		voice("hiss")
		act("crouch")
		task.wait(0.35)
		if not me or not root.Parent then
			return
		end
		local at = root.Position + root.AssemblyLinearVelocity * FLAT * 0.45
		local goal = Vector3.new(at.X, floor(at.X, at.Z, root.Position.Y), at.Z)
		me.tree = nil
		me.model:SetAttribute("Cling", false)
		leap(CFrame.lookAlong(goal, ((goal - me.at) * FLAT).Unit), 3, 0.55, "drop")
		me.face = me.root.CFrame.LookVector * FLAT
		if shared.SlamFx then
			task.spawn(pcall, shared.SlamFx, goal, 0.5)
		end
		act("stand")
		local hit = ((root.Position - me.at) * FLAT).Magnitude < 10 and math.abs(root.Position.Y - me.at.Y) < 9 and attack(me.prey, 55, 45, 0.55) -- упал сверху: чаще сразу хватает
		if me then
			finish("tree", hit)
		end
	elseif os.clock() > me.hold then
		me.hold = os.clock() + random:NextNumber(0.9, 2)
		local best, least = nil, ((me.tree.at - ahead) * FLAT).Magnitude - 8
		for _, tree in near(me.tree.at, 62) do
			local score = ((tree.at - ahead) * FLAT).Magnitude
			if tree ~= me.tree and score < least then
				best, least = tree, score
			end
		end
		if best then
			hop(best)
		elseif gap.Magnitude > 110 or os.clock() - me.since > (if gap.Magnitude > 45 then 14 else 40) then -- добыча ушла или стоит: искать другой подход
			down()
			learn("tree", false)
			me.plan, me.since = "creep", os.clock()
		end
	end
end
-- Со спины: быстрый тихий подход; если обернулись издали - отскок в тень, а не погоня
function PLANS.back(root, delta)
	local way = (root.Position - me.at) * FLAT
	local seen = looks(root, me.at) > 0.5
	if seen and way.Magnitude > 34 and os.clock() - me.since > 0.8 then
		voice("hiss")
		learn("back", false)
		me.plan, me.cover, me.since = "creep", nil, os.clock()
		return
	elseif home(root.Position) then
		me.plan, me.since, me.window = "siege", os.clock(), nil
		return
	elseif os.clock() - me.since > 14 then
		finish("back", false)
		return
	end
	act("run")
	move(root.Position + root.AssemblyLinearVelocity * FLAT * 0.25, if workspace:GetAttribute("MgletsOn") == 2 then RUN * 1.15 else RUN, delta)
	if ((root.Position - me.at) * FLAT).Magnitude < 9 and math.abs(root.Position.Y - me.at.Y) < 9 then
		act("stand")
		local hit = attack(me.prey, 45, 55, 0.25)
		if me then
			finish("back", hit)
		end
	end
end
-- Осада: обойти окна, заглянуть в каждое, потом ждать сбоку от двери и напасть на выходе (или войти, если дверь открыта)
function PLANS.siege(root, delta)
	local house = home(root.Position)
	if not house then
		me.plan, me.since = if ((root.Position - me.at) * FLAT).Magnitude < 34 then "back" else "creep", os.clock()
		me.window = nil
		return
	end
	me.visited = me.visited or {}
	if not me.window then
		local best, least = nil, math.huge
		for _, window in house.windows do
			local score = ((window.Position - me.at) * FLAT).Magnitude + (me.visited[window] or 0) * 60
			if score < least then
				best, least = window, score
			end
		end
		me.window, me.hold = best, nil
		if not best or (me.visited[best] or 0) >= 1 and os.clock() - me.since > 22 then
			me.window = nil
			local door = house.doors[1]
			local spot = (door * CFrame.new(7, 0, -6)).Position
			act("sneak")
			if move(spot, SNEAK * 1.5, delta) then
				stand(me.at, door.Position - me.at)
				act("still")
				if os.clock() - me.since > 45 then
					voice("call")
					if open(door.Position + door.LookVector * 3, root.Position) then
						me.plan, me.since = "back", os.clock()
						act("run")
						while me and os.clock() - me.since < 5 and ((root.Position - me.at) * FLAT).Magnitude > 9 and home(root.Position) do
							move(root.Position, RUN, task.wait())
						end
						if me and ((root.Position - me.at) * FLAT).Magnitude < 11 then
							act("stand")
							local hit = attack(me.prey, 40, 40, 0.35)
							if me then
								finish("siege", hit)
							end
						end
					else
						finish("siege", false)
					end
				end
			end
			return
		end
	end
	local spot = (me.window * CFrame.new(0, 0, -6)).Position -- снаружи, LookVector окна смотрит на улицу
	if not me.hold then
		act("sneak")
		if move(spot, SNEAK * 1.5, delta) then
			me.hold = os.clock() + random:NextNumber(3.5, 7)
			me.visited[me.window] = (me.visited[me.window] or 0) + 1
			if random:NextNumber() < 0.5 then
				voice("creak")
			end
		end
	else
		stand(me.at, me.window.Position - me.at)
		act("window")
		if os.clock() > me.hold then
			me.window, me.hold = nil, nil
		end
	end
end
function PLANS.away(root, delta)
	if os.clock() > me.fleeing then
		me.plan, me.prey, me.cover = nil, nil, nil
		return
	end
	local way = (me.at - me.scared) * FLAT
	local out = if way.Magnitude > 1 then way.Unit else me.face
	local swing = CFrame.Angles(0, math.rad(50) * (me.swing or 1), 0) * out -- уходит дугой: вернётся сбоку
	act("run")
	local goal = me.at + swing * 30
	local edge = Land.VALLEY - 260
	move(Vector3.new(math.clamp(goal.X, -edge, edge), 0, math.clamp(goal.Z, -edge, edge)), RUN, delta)
end
local function decide(root) -- какой план лучше здесь и сейчас
	if home(root.Position) then
		return "siege"
	end
	local many = #near(root.Position, 60)
	local behind = looks(root, me.at) < 0
	local far = (root.Position - me.at).Magnitude
	local score = {
		tree = skills.tree * math.min(many / 5, 1.4) * (if (root.AssemblyLinearVelocity * FLAT).Magnitude > 4 then 1.2 else 0.8),
		creep = skills.creep * (if many >= 3 then 1 else 0.3) * (if far > 50 then 1.2 else 0.8),
		back = skills.back * (if behind and far < 60 then 1.3 else 0.3) * (if many < 3 then 2 else 1),
	}
	local best, most = "back", 0
	for name, value in score do
		value *= random:NextNumber(0.7, 1.3)
		if value > most then
			best, most = name, value
		end
	end
	return best
end
-- Яркий свет в морду: фонарь прямо на него несколько секунд или горящий фальшфейер рядом
local function dazzled(delta)
	for _, flare in game:GetService("CollectionService"):GetTagged("Flare") do
		if flare:IsDescendantOf(workspace) and (flare.Position - me.at).Magnitude < 42 then
			return flare.Position
		end
	end
	for _, player in folk() do
		local root = body(player)
		if root and lamp(player) and (root.Position - me.at).Magnitude < 38 and looks(root, me.at) > 0.93 and open(root.Position, me.at + Vector3.new(0, 7, 0)) then
			me.glare = (me.glare or 0) + delta
			if me.glare > 2.6 then
				me.glare = 0
				return root.Position
			end
			return nil
		end
	end
	me.glare = math.max((me.glare or 0) - delta * 0.5, 0)
	return nil
end
local function roam(delta)
	if not me.goal or move(me.goal, WALK, delta) or os.clock() > me.roamed then
		local people = {}
		for _, player in folk() do
			local root = body(player)
			if root then
				table.insert(people, root.Position)
			end
		end
		-- Обходит места режима, а иногда идёт примерно туда, где люди
		local spot
		if #people > 0 and random:NextNumber() < 0.55 then
			spot = people[random:NextInteger(1, #people)] + Vector3.new(random:NextNumber(-130, 130), 0, random:NextNumber(-130, 130))
		else
			local list = {}
			for _, item in Land.PLACES do
				table.insert(list, item)
			end
			local item = list[random:NextInteger(1, #list)]
			local turn = random:NextNumber(0, 2 * math.pi)
			spot = Vector3.new(item[1] + math.cos(turn) * (item[3] + 25), 0, item[2] + math.sin(turn) * (item[3] + 25))
		end
		me.goal, me.roamed = spot, os.clock() + 45
		if random:NextNumber() < 0.35 then
			voice("call")
		end
	end
	act("walk")
end

-- Тело
local meshes = {}
local function dress(at)
	local model = Instance.new("Model")
	model.Name = "Mglets"
	local root = Instance.new("Part")
	root.Name, root.Size, root.Transparency = "Root", Vector3.new(4, 4, 8), 1
	root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch = true, false, false, false
	root.Parent = model
	model.PrimaryPart = root
	for title, mesh in meshes do
		local skin = mesh:Clone()
		local seat = CFrame.new(0, -STAND, 0) * Mglets.skin(skin)
		skin.Anchored, skin.CFrame = false, root.CFrame * seat
		local weld = Instance.new("Weld")
		weld.Name, weld.Part0, weld.Part1, weld.C0, weld.Parent = "Fit", root, skin, seat, skin
		skin.Parent = model
	end
	local prey = Instance.new("ObjectValue")
	prey.Name, prey.Parent = "Prey", model
	model:SetAttribute("Act", "walk")
	model:SetAttribute("Cling", false)
	me = { model = model, root = root, at = at, face = -Vector3.zAxis, since = os.clock(), swing = 1 }
	stand(at, Vector3.zAxis)
	solid.FilterDescendantsInstances = { model }
	model.Parent = workspace
end
local function remove()
	if held then
		release()
	end
	if me then
		me.model:Destroy()
		me = nil
	end
	workspace:SetAttribute("MgletsPlan", nil)
end
api.onStop(remove)
api.connect(workspace:GetAttributeChangedSignal("MgletsNoise"), function() -- запущенный маяк слышно далеко
	local at = workspace:GetAttribute("MgletsNoise")
	if me and not me.prey and at then
		me.goal, me.roamed = at, os.clock() + 50
	end
end)
local function think(delta)
	local people = { me.model }
	for _, item in workspace:GetChildren() do
		if item:IsA("Model") and item:FindFirstChildOfClass("Humanoid") then
			table.insert(people, item)
		end
	end
	solid.FilterDescendantsInstances = people
	local scared = dazzled(delta)
	if scared and me.plan ~= "away" then
		voice("pain")
		act("rear")
		task.wait(0.8)
		if not me then
			return
		end
		down()
		if me then
			learn(if skills[me.plan] then me.plan else "creep", false)
			me.swing = -me.swing
			flee(scared, random:NextNumber(9, 14))
		end
		return
	end
	if me.plan ~= "away" and os.clock() > (me.sense or 0) then
		me.sense = os.clock() + 0.4
		local prey = notice()
		if prey then
			me.prey, me.lost = prey, os.clock()
		elseif me.prey and os.clock() - me.lost > 12 then -- след потерян: идёт туда, где видел
			down()
			me.goal, me.roamed = me.last, os.clock() + 30
			me.prey, me.plan, me.cover = nil, nil, nil
		end
	end
	local root = me.prey and body(me.prey)
	if me.plan == "away" then
		PLANS.away(root, delta)
	elseif root then
		me.last = root.Position
		if not me.plan then
			me.plan, me.since, me.cover, me.window, me.visited, me.hold = decide(root), os.clock(), nil, nil, nil, 0
			if me.plan == "siege" then
				me.hold = nil
			end
		end
		PLANS[me.plan](root, delta)
	else
		if me.tree then
			down()
		end
		if me then
			me.prey, me.plan = nil, nil
			roam(delta)
		end
	end
	if me then
		local target = me.prey and body(me.prey)
		me.model:SetAttribute("Aim", if target then target.Position else nil)
		workspace:SetAttribute("MgletsPlan", `{me.plan or "бродит"} {me.model:GetAttribute("Act")}{if me.tree then " на дереве" else ""}`)
	end
end
api.spawn(function()
	for title, id in SKINS do
		local raw = game:GetService("InsertService"):LoadAsset(id)
		local mesh = raw:FindFirstChildWhichIsA("MeshPart", true)
		local whole = Instance.new("Model")
		mesh.Parent = whole
		whole:ScaleTo(Mglets.SIZE)
		mesh.Name, mesh.CanCollide, mesh.CanQuery, mesh.CanTouch, mesh.Massless = title, false, false, false, true
		local _, _, count = Mglets.skin(mesh)
		mesh:SetAttribute("Bones", count)
		mesh.Parent = nil
		meshes[title] = mesh
		raw:Destroy()
	end
	while true do
		local delta = task.wait()
		local on = (workspace:GetAttribute("MgletsOn") or 0) > 0 and Land.valley()
		if on and not me then
			if #trees == 0 then
				trees = Land.trees()
				for _, tree in trees do
					local key = Vector3.new(tree.at.X // SIDE, 0, tree.at.Z // SIDE)
					grid[key] = grid[key] or {}
					table.insert(grid[key], tree)
				end
			end
			local spot = workspace:GetAttribute("MgletsAt") or Vector3.new(-330, 0, -210)
			dress(Vector3.new(spot.X, Land.height(spot.X, spot.Z) + 2, spot.Z))
		elseif not on and me then
			remove()
		elseif me then
			local ok, problem = pcall(think, delta)
			if not ok then
				warn("[Мглец]", problem)
				task.wait(0.5)
				if me then
					me.plan, me.tree = nil, nil
				end
			end
		end
	end
end)
return "Мглец готов"
