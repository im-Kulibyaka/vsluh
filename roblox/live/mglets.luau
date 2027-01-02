-- Ум Мглеца, монстра «Мглистого лога». Он не охотится по одному плану: каждый раз выбирается сцена, и две подряд не повторяются.
-- Чаще он только пугает: стоит на границе видимости, выглядывает из-за ствола или угла дома, проносится вдали, кричит, ходит по веткам над
-- головой, крадётся следом и рвёт обратно в лес, едва на него посмотрят. Чем дольше тихо, тем вероятнее нападение: из куста, с дерева, со
-- спины без звука, с криком напролом или через выбитую дверь. Схваченный погибает сразу - или его уносят далеко и бросают живым.
-- Переносится с места на место, только когда его никто не видит, поэтому там, где он выглядывал, остаётся одна темнота.
-- Тело едет без физики: сервер двигает корень, а src/client/Mglets шевелит кости по атрибутам Act, Aim, Cling, Trunk, Lean, Clip.
-- Режим (live/valley.luau) включает его атрибутом workspace.MgletsOn: 0 спит, 1 ночь, 2 Мгла. shared.Homes - дом { at, size, windows, doors, door }.
-- Для проверок из чата: shared.MgletsBait - кукла вместо игроков, shared.MgletsScene - какую сцену играть, shared.MgletsDeath - какую расправу.
local api = ...
local Players, ReplicatedStorage = game:GetService("Players"), game:GetService("ReplicatedStorage")
local Land, Mglets = require(ReplicatedStorage:WaitForChild("Land")), require(ReplicatedStorage:WaitForChild("Mglets"))
local SKINS = { Skin = 114166949632483, Bones = 113642108905832 }
local FLAT, STAND = Vector3.new(1, 0, 1), Mglets.STAND
local SNEAK, RUN, RUSH, CLIMB = 10, 42, 54, 30
local VIEW = 108 -- дальше чёрный туман: его не видно
local EYES = Vector3.new(0, 1.5, 0)
local PERCH = { 22, 34 } -- на какой высоте сидит на стволе
local STOP, GONE = "стоп", "добычи нет" -- чем обрывается сцена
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
	local hit = workspace:Raycast(Vector3.new(x, from + 3.4, z), Vector3.new(0, -40, 0), solid) -- выше колена не шагает: на стену не влезет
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

local me -- { model, root, at, face, tree, ... }
local function act(name)
	if me.model:GetAttribute("Act") ~= name then
		me.model:SetAttribute("Act", name)
	end
end
local function voice(kind) -- звук играет устройство (VOICES в src/client/Mglets)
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
local function folk() -- за кем охотится: игроки, а при проверках из чата только куклы (shared.MgletsBait)
	return shared.MgletsBait or Players:GetPlayers()
end
local function body(player)
	local character = player.Character
	local root, humanoid = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 and not player:GetAttribute("IsMonster") and not player:GetAttribute("GodOn") and not player.Character:FindFirstChildOfClass("ForceField") and root:IsDescendantOf(workspace) then
		return root, humanoid
	end
	return nil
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

-- Куда смотрит игрок: его устройство присылает направление камеры (src/client/Torch)
local function facing(player, root, at) -- косинус между взглядом и местом: 1 - прямо на него
	local way = at - root.Position - EYES
	local look = player:GetAttribute("Gaze") or root.CFrame.LookVector
	return if way.Magnitude > 0.1 then way.Unit:Dot(look) else 1
end
local function sees(player, root, at, wide) -- видит ли он того, кто стоит в этом месте
	local high = at + Vector3.new(0, 7, 0)
	return (high - root.Position).Magnitude < VIEW and facing(player, root, high) > (wide or 0.5) and open(root.Position + EYES, high)
end
local function watched(at, wide)
	for _, player in folk() do
		local root = body(player)
		if root and ((root.Position - at).Magnitude < 14 or sees(player, root, at, wide)) then
			return player, root
		end
	end
	return nil
end
local function nearest(at)
	local best, least = nil, math.huge
	for _, player in folk() do
		local root = body(player)
		local gap = if root then ((root.Position - at) * FLAT).Magnitude else math.huge
		if gap < least then
			best, least = root, gap
		end
	end
	return least, best
end

-- Время сцены: ждёт кадр или сколько сказано. Монстра убрали - сцена обрывается
local function refresh()
	local people = { me.model }
	for _, item in workspace:GetChildren() do
		if item:IsA("Model") and item:FindFirstChildOfClass("Humanoid") then
			table.insert(people, item)
		end
	end
	solid.FilterDescendantsInstances = people
	me.fresh = os.clock() + 0.5
end
local function beat(seconds)
	local mine, began = me, os.clock()
	task.wait(seconds)
	if not me or me ~= mine or not me.root.Parent then
		error(STOP, 0)
	elseif os.clock() > me.fresh then
		refresh()
	end
	return math.min(os.clock() - began, 0.1)
end
local function alive(player) -- добыча ещё здесь; иначе сцена кончается
	local root, humanoid = body(player)
	if not root then
		error(GONE, 0)
	end
	me.model:SetAttribute("Aim", root.Position)
	return root, humanoid
end
-- Дом обходит по углам: вернёт угол, через который ближе, или саму цель, если дом не на пути
local function detour(goal)
	for _, item in shared.Homes or {} do
		local x, z = item.size.X / 2, item.size.Z / 2
		local a, b = item.at:PointToObjectSpace(me.at), item.at:PointToObjectSpace(goal)
		a, b = Vector2.new(a.X, a.Z), Vector2.new(b.X, b.Z)
		local function blocked(from, to, pad) -- отрезок задевает стены
			local low, high = 0, 1
			for _, side in { { from.X, to.X - from.X, x + pad }, { from.Y, to.Y - from.Y, z + pad } } do
				if math.abs(side[2]) < 1e-3 then
					if math.abs(side[1]) > side[3] then
						return false
					end
				else
					local one, two = (-side[3] - side[1]) / side[2], (side[3] - side[1]) / side[2]
					low, high = math.max(low, math.min(one, two)), math.min(high, math.max(one, two))
				end
			end
			return low < high
		end
		if home(goal) ~= item and blocked(a, b, 2.4) then
			local corners, best, least = {}, nil, math.huge
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					table.insert(corners, Vector2.new(sx * (x + 5.4), sz * (z + 5.4)))
				end
			end
			for _, first in corners do
				if (first - a).Magnitude > 0.8 then
					local way = (first - a).Magnitude + (if blocked(a, first, 1.2) then 200 else 0)
					local rest = if blocked(first, b, 2.4) then math.huge else (b - first).Magnitude
					for _, second in corners do
						if second ~= first and not blocked(first, second, 2.4) then
							rest = math.min(rest, (second - first).Magnitude + (b - second).Magnitude + (if blocked(second, b, 2.4) then 60 else 0))
						end
					end
					if way + rest < least then
						best, least = first, way + rest
					end
				end
			end
			if best then
				return item.at * Vector3.new(best.X, 0, best.Y)
			end
		end
	end
	return goal
end
-- Движение к цели по земле: каждый вызов - один шаг. Дом обходит, стволы огибает
local function move(goal, speed, delta)
	if ((goal - me.at) * FLAT).Magnitude < 1.5 then
		return true
	end
	local way = (detour(goal) - me.at) * FLAT
	if way.Magnitude > 0.1 then
		local turn = way.Unit
		for _, tree in near(me.at + turn * 5, 7) do
			local off = (me.at - tree.at) * FLAT
			local wide = tree.wide + 4
			if off.Magnitude > 0.1 and off.Magnitude < wide and -off.Unit:Dot(turn) > 0.3 and ((goal - tree.at) * FLAT).Magnitude > wide then
				turn = (turn + off.Unit * (wide - off.Magnitude) / wide + off.Unit:Cross(Vector3.yAxis) * 0.5).Unit
			end
		end
		stand(me.at + turn * math.min(speed * delta, way.Magnitude), turn)
	end
	return false
end
local function glide(goal, speed, delta, face) -- напрямик, без обхода: в доме, по крыше, пятясь. face - куда смотрит
	local way = (goal - me.at) * FLAT
	if way.Magnitude < 0.6 then
		return true
	end
	stand(me.at + way.Unit * math.min(speed * delta, way.Magnitude), face or way)
	return false
end
local function go(goal, speed, name, limit, each) -- идёт, пока не дойдёт; each может остановить раньше
	local began = os.clock()
	act(name)
	while os.clock() - began < (limit or 8) do
		if move(goal, speed, beat()) then
			return true
		elseif each and each() then
			return false
		end
	end
	return false
end
local function frames(seconds, each) -- плавное движение: each(доля)
	local began = os.clock()
	while true do
		local part = math.min((os.clock() - began) / seconds, 1)
		each(part)
		if part >= 1 then
			return
		end
		beat()
	end
end
-- Место на стволе: брюхом к коре, головой вверх (или вниз, когда высматривает добычу)
local function bark(tree, high, side, down)
	local out = side.Unit
	local at = tree.at + Vector3.new(0, high, 0) + out * tree.wide * 0.8
	return CFrame.fromMatrix(at, (if down then -Vector3.yAxis else Vector3.yAxis):Cross(out), out)
end
local function cling(tree, high, side) -- сразу на стволе
	grasp(tree)
	me.model:SetAttribute("Cling", true)
	me.tree, me.side, me.high = tree, side, high
	place(bark(tree, high, side))
	act("perch")
end
local function climb(tree, side)
	local from = me.root.CFrame * CFrame.new(0, -STAND, 0)
	local low, high = bark(tree, 5, side), random:NextNumber(PERCH[1], PERCH[2])
	act("climb")
	grasp(tree)
	me.model:SetAttribute("Cling", true)
	frames(0.35, function(part)
		place(from:Lerp(low, part))
	end)
	frames((high - 5) / CLIMB, function(part)
		place(bark(tree, 5 + (high - 5) * part, side))
	end)
	cling(tree, high, side)
end
-- Прыжок дугой из одного места в другое
local function leap(goal, height, seconds, name)
	local from = me.root.CFrame * CFrame.new(0, -STAND, 0)
	act(name or "leap")
	frames(seconds, function(part)
		place(from:Lerp(goal, part) + Vector3.new(0, height * 4 * part * (1 - part), 0))
	end)
end
local function hop(tree) -- с дерева на дерево
	local side = (me.tree.at - tree.at) * FLAT
	local high, far = random:NextNumber(PERCH[1], PERCH[2]), side.Magnitude
	me.model:SetAttribute("Cling", false)
	leap(bark(tree, high, side), 5 + far * 0.1, 0.3 + far / 85)
	cling(tree, high, side)
	voice("creak")
end
local function off() -- больше не на дереве
	if me.tree then
		me.tree = nil
		me.model:SetAttribute("Cling", false)
	end
end
local function jump(goal, height, seconds, name) -- прыжок к месту на земле
	goal = Vector3.new(goal.X, floor(goal.X, goal.Z, goal.Y), goal.Z)
	local way = (goal - me.at) * FLAT
	way = if way.Magnitude > 0.5 then way.Unit else me.face
	off()
	leap(CFrame.lookAlong(goal, way), height, seconds, name)
	me.face = way
end
local function down() -- слезть без шума
	if not me.tree then
		return
	end
	local tree, side, high = me.tree, me.side, me.high
	act("climb")
	frames((high - 4) / CLIMB, function(part)
		place(bark(tree, high - (high - 4) * part, side, true))
	end)
	jump(tree.at + side.Unit * (tree.wide + 5), 1, 0.3)
end

-- Появиться и исчезнуть. Место меняется мгновенно, но только если его не видят ни здесь, ни там
local function appear(at, face)
	if watched(at, 0.42) or watched(me.at, 0.42) then
		return false
	end
	off()
	grasp(nil)
	me.face = if face then (face * FLAT).Unit else me.face
	stand(at, me.face)
	me.hop = (me.hop or 0) + 1 -- устройство не тянет тело через весь лес, а ставит заново
	me.model:SetAttribute("Hop", me.hop)
	return true
end
local function bolt(limit) -- рвёт в темноту от тех, кто рядом, пока не скроется
	local _, root = nearest(me.at)
	local way = if root then (me.at - root.Position) * FLAT else me.face
	way = CFrame.Angles(0, random:NextNumber(-0.7, 0.7), 0) * (if way.Magnitude > 1 then way.Unit else me.face)
	off()
	local edge, began = Land.VALLEY - 250, os.clock()
	act("run")
	while os.clock() - began < (limit or 4) do
		local goal = me.at + way * 40
		move(Vector3.new(math.clamp(goal.X, -edge, edge), me.at.Y, math.clamp(goal.Z, -edge, edge)), RUSH, beat())
		if os.clock() - began > 0.5 and not watched(me.at, 0.35) then
			break
		end
	end
end
local function around(root, turn, far) -- место на земле: turn градусов от взгляда игрока, far шагов от него
	local look = root.CFrame.LookVector * FLAT
	look = if look.Magnitude > 0.05 then look.Unit else Vector3.zAxis
	local at = root.Position + CFrame.Angles(0, math.rad(turn), 0) * look * far
	local edge = Land.VALLEY - 240
	local x, z = math.clamp(at.X, -edge, edge), math.clamp(at.Z, -edge, edge)
	return Vector3.new(x, Land.height(x, z) + 2, z)
end
local function firm(at) -- не в воде и не внутри дома
	return Land.height(at.X, at.Z) > Land.WATER + 1 and not home(at + Vector3.new(0, 3, 0))
end
local function hide() -- уйти с глаз совсем: далеко от всех
	local began = os.clock()
	while watched(me.at, 0.42) do
		bolt(3)
		if os.clock() - began > 9 then
			return
		end
	end
	act("still")
	for _ = 1, 20 do
		local _, root = nearest(me.at)
		local at = if root then around(root, random:NextNumber(0, 360), random:NextNumber(150, 210)) else me.at
		if firm(at) and nearest(at) > 125 and appear(at) then
			return
		end
	end
end
-- Дерево вокруг игрока: на расстоянии from..to, лучшее по score (nil - не годится)
local function pick(root, from, to, score)
	local best, most = nil, -math.huge
	for _, tree in near(root.Position, to) do
		local gap = ((tree.at - root.Position) * FLAT).Magnitude
		local value = gap > from and firm(tree.at) and score(tree, gap)
		if value and value + random:NextNumber(0, 0.7) > most then
			best, most = tree, value + random:NextNumber(0, 0.7)
		end
	end
	return best
end
local function behind(tree, root, extra) -- место за стволом, если смотреть от игрока
	local out = ((tree.at - root.Position) * FLAT).Unit
	return tree.at + out * (tree.wide + (extra or 3.4)), out
end

-- КРОВЬ И РАСПРАВА. Кого достал, тот погиб: поднимает к лицу и раскрывается, прижимает к земле и грызёт, утаскивает в темноту
-- или на дерево. Иногда уносит далеко от остальных и бросает живым. Кровь - общая с «Пауком» (shared.Gore)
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
local held -- { character, root, humanoid }
local function release(at, push) -- отпустить: тело падает туда, где было в сцене
	local prey = held
	held = nil
	if me and me.model.Parent then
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
local function until_(began, at) -- ждать посреди расправы до её секунды at; ложь - добыча вырвалась
	repeat
		beat()
	until os.clock() - began >= at
	return held ~= nil and held.root.Parent ~= nil and held.humanoid.Health > 0
end
local function seize(player)
	local root, humanoid = body(player)
	if not root or ((root.Position - me.at) * FLAT).Magnitude > 16 then
		return false
	end
	off()
	stand(me.at, root.Position - me.at)
	me.face = ((root.Position - me.at) * FLAT).Magnitude > 0.5 and ((root.Position - me.at) * FLAT).Unit or me.face
	stand(me.at, me.face)
	humanoid:UnequipTools()
	humanoid.PlatformStand, root.Anchored = true, true
	held = { character = player.Character, root = root, humanoid = humanoid }
	me.model.Prey.Value = player.Character
	return true
end
local function mouth() -- где сейчас пасть (на сервере костей нет, поэтому примерно)
	return me.root.CFrame * CFrame.new(0, 5.2, -7.6)
end
local function under() -- земля под ним
	return me.root.CFrame * CFrame.new(0, -STAND, 0)
end
local DEATHS = {}
function DEATHS.face(_player) -- поднимает к самому лицу, разглядывает - и раскрывается
	local cue, began = Mglets.FACE, os.clock()
	clip("face")
	act("stand")
	local lifted = Mglets.lifted(under(), (Mglets.clip("face", cue.scream, 0) :: any).prey)
	held.root.CFrame = lifted
	if until_(began, cue.scream - 0.05) and held then
		voice("shriek")
		if until_(began, cue.bite) then
			voice("tear")
			splash(lifted.Position + Vector3.yAxis, 16, 22, me.face * 0.5)
			bleed(held.root, 60)
			held.humanoid.Health = math.min(held.humanoid.Health, 1)
			jolt(held.character, 3)
			if until_(began, cue.throw) then
				local side = me.root.CFrame.RightVector * (if random:NextNumber() < 0.5 then -1 else 1)
				kill(lifted, side * 34 + me.face * 12 + Vector3.new(0, 12, 0))
				clip(nil)
			end
		end
	end
end
function DEATHS.maul(_player) -- прижал к земле и грызёт
	clip("maul")
	act("stand")
	voice("scream")
	local began = os.clock()
	local spot = (under() * CFrame.new(Mglets.LIE)).Position
	local lying = Mglets.lying(under(), floor(spot.X, spot.Z, me.at.Y) - me.at.Y)
	held.root.CFrame = lying
	for index, at in Mglets.BITES do
		if not until_(began, at) then
			release(lying)
			return
		elseif index == #Mglets.BITES then
			kill(lying)
			me.model:SetAttribute("Clip", `maul {workspace:GetServerTimeNow() - at}`) -- доигрывает: поднимает морду и кричит
			beat(0.9)
			voice("call")
			beat(Mglets.FEED - at - 0.9)
		else
			voice(if index == 1 then "strike" else "tear")
			splash(lying.Position + lying.UpVector * 1.2, 9, 15)
			bleed(held.root, 34)
			jolt(held.character, 3)
			held.humanoid.Health = math.max(held.humanoid.Health - held.humanoid.MaxHealth * 0.4, 1) -- добивает последний укус
		end
	end
end
local function rend() -- мотает в пасти и отшвыривает
	clip("shake")
	local began = os.clock()
	for _, at in Mglets.SHAKES do
		if not until_(began, at) then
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
local function away(player) -- куда нести: подальше от остальных и от дома
	local way = me.face * 0.01
	for _, other in folk() do
		local friend = other ~= player and body(other)
		if friend then
			local gap = (me.at - friend.Position) * FLAT
			way += gap / math.max(gap.Magnitude, 1) ^ 2
		end
	end
	for _, item in shared.Homes or {} do
		local gap = (me.at - item.at.Position) * FLAT
		way += gap / math.max(gap.Magnitude, 1) ^ 2
	end
	return CFrame.Angles(0, random:NextNumber(-0.6, 0.6), 0) * way.Unit
end
local function haul(player, seconds, speed, drops) -- бежит с добычей в пасти
	clip("carry")
	act("run")
	local way, began, dripped = away(player), os.clock(), 0.2
	local edge = Land.VALLEY - 250
	while os.clock() - began < seconds and held and held.root.Parent and held.humanoid.Health > 0 do
		local goal = me.at + way * 40
		if math.abs(goal.X) > edge or math.abs(goal.Z) > edge then
			way = (-me.at * FLAT).Unit
		end
		move(goal, speed, beat())
		held.root.CFrame = mouth()
		if drops and os.clock() - began > dripped then
			dripped += 0.3
			splash(mouth().Position, 2, 9)
		end
	end
	return held ~= nil
end
function DEATHS.drag(player) -- уносит в темноту, за ним тянется кровь
	voice("scream")
	if haul(player, 3, RUN * 0.8, true) then
		act("stand")
		rend()
	end
end
function DEATHS.snatch(player, tree) -- тащит на дерево: сверху капает, потом падает тело
	if not tree then
		DEATHS.face(player)
		return
	end
	voice("scream")
	clip("carry")
	local side = (me.at - tree.at) * FLAT
	side = if side.Magnitude > 1 then side else -me.face
	go(tree.at + side.Unit * (tree.wide + 4), RUN, "run", 3)
	climb(tree, side)
	if held then
		splash(mouth().Position, 6, 45)
		beat(0.5)
		rend()
		act("perch")
		beat(1.4)
		voice("call")
	end
end
function DEATHS.abduct(player) -- уносит далеко от остальных и бросает живым. Одного, в темноте
	voice("growl")
	if haul(player, random:NextNumber(6.5, 9), RUN * 1.15, false) then
		clip(nil)
		act("stand")
		beat(0.25)
		local at = (me.root.CFrame * CFrame.new(0, 1.5, -7)).Position
		release(CFrame.new(at) * CFrame.Angles(0, random:NextNumber(0, 6), 0), me.face * 6)
		act("tall")
		local began = os.clock()
		while os.clock() - began < random:NextNumber(1.6, 2.6) do
			beat()
			stand(me.at, alive(player).Position - me.at)
		end
		voice("hiss")
		bolt(4)
	end
end
-- Дотянулся. Возвращает, схватил ли
local function strike(player, list)
	if not seize(player) then
		return false
	end
	local tree, close = nil, 42
	for _, item in near(me.at, close) do
		local gap = ((item.at - me.at) * FLAT).Magnitude
		if item.climb and gap < close and gap > 5 then
			tree, close = item, gap
		end
	end
	local choice = shared.MgletsDeath or list[random:NextInteger(1, #list)]
	workspace:SetAttribute("MgletsDeath", choice)
	local ok, problem = pcall(DEATHS[choice], player, tree)
	if held then
		release(if me then mouth() else nil)
	end
	if me then
		clip(nil)
	end
	if not ok then
		error(problem, 0)
	end
	me.fed = true
	return true
end
local OUT = { "face", "face", "face", "maul", "maul", "drag", "snatch", "abduct", "abduct" } -- под открытым небом
local IN = { "face", "face", "maul" } -- в доме
local function reach(root, far) -- достаёт ли
	return ((root.Position - me.at) * FLAT).Magnitude < (far or 8.5) and math.abs(root.Position.Y - me.at.Y) < 10
end

-- НАПАДЕНИЯ
local SCENES = {}
local memory = setmetatable({}, { __mode = "k" }) -- игрок -> { character, calm - с какого времени не трогали }
-- Напролом, с криком или молча. fake - в последний миг проносится мимо
local function charge(player, fake, silent)
	local root = alive(player)
	if not silent then
		act("tall")
		voice("scream")
		local began = os.clock()
		while os.clock() - began < random:NextNumber(0.5, 0.9) do
			beat()
			stand(me.at, alive(player).Position - me.at)
		end
	end
	local began = os.clock()
	act("run")
	while os.clock() - began < 8 do
		local delta = beat()
		root = alive(player)
		if home(root.Position) then
			break -- успел в дом
		elseif fake and reach(root, 19) then
			local way = (root.Position - me.at) * FLAT
			local side = way.Unit:Cross(Vector3.yAxis) * (if random:NextNumber() < 0.5 then -7 else 7)
			voice("hiss")
			go(root.Position + side + way.Unit * 30, RUSH * 1.1, "run", 1.4)
			bolt(3)
			return false
		elseif reach(root) then
			act("stand")
			return strike(player, OUT)
		end
		move(root.Position + root.AssemblyLinearVelocity * FLAT * 0.2, RUSH, delta)
	end
	bolt(4)
	return false
end
function SCENES.charge(player)
	local root = alive(player)
	local at = around(root, random:NextNumber(-75, 75), random:NextNumber(70, 95))
	if not firm(at) or not appear(at, root.Position - at) then
		at = around(root, random:NextNumber(110, 250), random:NextNumber(55, 90))
		if not firm(at) or not appear(at, root.Position - at) then
			return false
		end
	end
	charge(player, random:NextNumber() < 0.35)
	return true
end
-- Крадётся следом. Посмотрели - замирает и рвёт обратно в лес, но не всегда
local function stalk(player, bold)
	local root = alive(player)
	local at
	for _ = 1, 8 do
		at = around(root, random:NextNumber(125, 235), random:NextNumber(38, 62))
		if firm(at) and appear(at, root.Position - at) then
			break
		end
		at = nil
		beat()
	end
	if not at then
		return false
	end
	local began, nerve = os.clock(), random:NextNumber()
	local stop = if bold then 0 else random:NextNumber(11, 22) -- не нападает: подойдёт так близко и уйдёт
	act("sneak")
	while os.clock() - began < 34 do
		local delta = beat()
		root = alive(player)
		if home(root.Position) then
			return true
		elseif sees(player, root, me.at, 0.62) then
			act("still")
			local till = os.clock() + random:NextNumber(0.25, 1.3)
			while os.clock() < till do
				beat()
				root = alive(player)
				stand(me.at, root.Position - me.at)
			end
			if bold and nerve < 0.3 then
				charge(player, false, nerve < 0.12)
			else
				if random:NextNumber() < 0.5 then
					voice("hiss")
				end
				bolt(4)
			end
			return true
		elseif bold and reach(root) then
			act("stand")
			return strike(player, OUT)
		elseif not bold and reach(root, stop) then
			if random:NextNumber() < 0.5 then
				voice("breath")
			end
			beat(random:NextNumber(0.4, 1.2))
			if not watched(me.at, 0.42) then -- обернётся - а там никого
				hide()
			else
				bolt(4)
			end
			return true
		end
		local pace = (root.AssemblyLinearVelocity * FLAT).Magnitude
		move(root.Position, math.min(SNEAK + pace * 0.95, 30), delta)
	end
	hide()
	return true
end
function SCENES.stalk(player)
	return stalk(player, true)
end
-- Засада в кусте на пути: лежит и ждёт. Рядом с ним не слышно ничего
function SCENES.bush(player)
	local root = alive(player)
	local way = root.AssemblyLinearVelocity * FLAT
	way = if way.Magnitude > 3 then way.Unit else (root.CFrame.LookVector * FLAT).Unit
	local best, most = nil, -math.huge
	for _, at in Land.bushes(root.Position, 60) do
		local gap = (at - root.Position) * FLAT
		if gap.Magnitude > 20 and firm(at) then
			local score = gap.Unit:Dot(way) * 1.4 - math.abs(gap.Magnitude - 32) / 30 + random:NextNumber(0, 0.5)
			if score > most and not watched(at, 0.5) then
				best, most = at, score
			end
		end
	end
	if not best or not appear(best + Vector3.new(0, 2, 0), root.Position - best) then
		return false
	end
	act("bush")
	local began, stared, loud = os.clock(), 0, random:NextNumber() < 0.55
	while os.clock() - began < 28 do
		local delta = beat()
		root = alive(player)
		local gap = ((root.Position - me.at) * FLAT).Magnitude
		stand(me.at, root.Position - me.at)
		stared += if gap < 34 and sees(player, root, me.at, 0.95) then delta else 0
		if gap < 15 and not home(root.Position) or stared > 2.6 and gap < 30 then
			if loud then
				voice("scream")
			else
				voice("rustle")
			end
			local goal = root.Position + root.AssemblyLinearVelocity * FLAT * 0.3
			local short = (goal - me.at) * FLAT
			jump(me.at + short.Unit * math.max(short.Magnitude - 5.5, 1), 2.5, 0.16 + short.Magnitude / 90)
			root = alive(player)
			if reach(root, 11) then
				act("stand")
				return strike(player, OUT)
			end
			charge(player, random:NextNumber() < 0.3, true)
			return true
		elseif gap > 85 then
			break
		end
	end
	hide()
	return true
end
-- Засада на дереве: ждёт над тропой добычи, перепрыгивает за ней и падает сверху
function SCENES.drop(player)
	local root = alive(player)
	local way = root.AssemblyLinearVelocity * FLAT
	local ahead = root.Position + (if way.Magnitude > 3 then way.Unit * 30 else Vector3.zero)
	local tree = pick(root, 16, 62, function(item, gap)
		return item.climb and 2 - ((item.at - ahead) * FLAT).Magnitude / 30 - (if watched(item.at, 0.5) then 1.2 else 0) or nil
	end)
	if not tree then
		return false
	end
	local side = (tree.at - root.Position) * FLAT
	if not appear(behind(tree, root, 4.5), -side) then
		return false
	end
	climb(tree, side)
	local began, cue = os.clock(), random:NextInteger(1, 3)
	local nextHop = os.clock() + random:NextNumber(1.5, 4)
	while os.clock() - began < 34 do
		beat()
		root = alive(player)
		local gap = ((root.Position - me.tree.at) * FLAT).Magnitude
		if home(root.Position) then
			break
		elseif gap < 19 then
			if cue == 1 then -- ветка хрустнула, но бежать уже поздно
				voice("creak")
				beat(random:NextNumber(0.3, 0.6))
			elseif cue == 2 then
				voice("scream")
				act("crouch")
				beat(0.18)
			end
			root = alive(player)
			local goal = root.Position + root.AssemblyLinearVelocity * FLAT * 0.4
			local short = (goal - me.at) * FLAT
			jump(me.at * FLAT + Vector3.new(0, root.Position.Y, 0) + (if short.Magnitude > 1 then short.Unit else me.face) * math.max(short.Magnitude - 5, 0.5), 2, 0.5, "drop")
			voice("thump")
			if shared.SlamFx then
				task.spawn(pcall, shared.SlamFx, me.at, 0.4)
			end
			act("stand")
			root = alive(player)
			if reach(root, 11.5) then
				return strike(player, OUT)
			end
			charge(player, random:NextNumber() < 0.3, true)
			return true
		elseif gap > 75 then
			break
		elseif os.clock() > nextHop then
			nextHop = os.clock() + random:NextNumber(1.6, 5)
			local best, least = nil, gap - 7
			for _, item in near(me.tree.at, 66) do
				local far = ((item.at - root.Position) * FLAT).Magnitude
				if item.climb and item ~= me.tree and far < least then
					best, least = item, far
				end
			end
			if best then
				hop(best)
			end
		end
	end
	if watched(me.at, 0.42) then
		down()
	end
	hide()
	return true
end

-- СТРАХ. Почти все эти сцены кончаются тем, что его уже нет
-- Стоит на задних лапах на границе видимости и смотрит
function SCENES.stare(player)
	local root = alive(player)
	local tree = pick(root, 50, 86, function(item, gap)
		local face = facing(player, root, item.at + Vector3.new(0, 7, 0))
		return if face > 0.3 then face + gap / 160 else nil
	end)
	if not tree then
		return false
	end
	local at, out = behind(tree, root)
	if not appear(at, root.Position - at) then
		return false
	end
	local step = at + out:Cross(Vector3.yAxis) * (if random:NextNumber() < 0.5 then -1 else 1) * (tree.wide + 3.5)
	act("tall")
	local began, noticed, patience, last = os.clock(), 0, random:NextNumber(0.9, 3.6), random:NextNumber(10, 20)
	local arrived = false
	while os.clock() - began < last do
		local delta = beat()
		root = alive(player)
		arrived = arrived or glide(step, 5, delta, root.Position - me.at)
		if arrived then
			stand(me.at, root.Position - me.at)
		end
		noticed += if sees(player, root, me.at, 0.88) then delta else 0
		if noticed > patience or reach(root, 40) then
			break
		end
	end
	local end_ = random:NextNumber()
	if noticed == 0 then
		if end_ < 0.3 then
			return stalk(player, true)
		end
	elseif end_ < 0.4 then -- пятится за ствол, не отводя глаз
		local back = os.clock()
		while os.clock() - back < 4 and not glide(at + out * 4, 6, beat(), alive(player).Position - me.at) do
		end
	elseif end_ < 0.72 then
		bolt(4)
	elseif end_ < 0.86 then
		return charge(player, true) or true
	else
		return charge(player, false) or true
	end
	hide()
	return true
end
-- Выглядывает из-за ствола или из-за угла дома. Заметили - прячется, и за стволом уже никого
function SCENES.corner(player)
	local root = alive(player)
	local at, post, lean
	local house = (shared.Homes or {})[1]
	if house and not home(root.Position) and ((house.at.Position - root.Position) * FLAT).Magnitude < 62 and random:NextNumber() < 0.6 then
		local best, least = nil, math.huge
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local x, z = house.size.X / 2, house.size.Z / 2
				local edge = house.at * Vector3.new(sx * (x + 0.5), -house.size.Y / 2, sz * (z + 0.5))
				for _, spot in { house.at * Vector3.new(sx * (x - 4), -house.size.Y / 2, sz * (z + 3.8)), house.at * Vector3.new(sx * (x + 3.8), -house.size.Y / 2, sz * (z - 4)) } do
					local gap = ((edge - root.Position) * FLAT).Magnitude
					if gap > 18 and gap < least and not open(root.Position + EYES, spot + Vector3.new(0, 6, 0)) then
						best, least, post = spot, gap, edge
					end
				end
			end
		end
		at = best
	end
	if not at then
		local tree = pick(root, 22, 44, function(item)
			local face = facing(player, root, item.at + Vector3.new(0, 7, 0))
			return if face > 0.1 and face < 0.9 then 1 - math.abs(face - 0.55) else nil
		end)
		if not tree then
			return false
		end
		at, post = behind(tree, root, 2.6), nil
		me.cover = tree
	end
	if not appear(at, root.Position - at) then
		return false
	end
	if post then
		me.model:SetAttribute("Trunk", Vector3.new(post.X, 0.6, post.Z))
		lean = if ((root.Position - at) * FLAT).Unit:Cross(Vector3.yAxis):Dot((post - at) * FLAT) > 0 then 1 else -1
	else
		grasp(me.cover)
		lean = if random:NextNumber() < 0.5 then -1 else 1
	end
	me.model:SetAttribute("Lean", lean)
	act("hide")
	beat(0.5)
	act("peek")
	local began, noticed, patience, last = os.clock(), 0, random:NextNumber(0.3, 1.1), random:NextNumber(7, 15)
	while os.clock() - began < last do
		local delta = beat()
		root = alive(player)
		stand(me.at, root.Position - me.at)
		local head = me.at + me.root.CFrame.RightVector * lean * 4
		noticed += if sees(player, root, head, 0.9) then delta else 0
		if noticed > patience or reach(root, 15) then
			break
		end
	end
	if reach(root, 15) and random:NextNumber() < 0.14 then
		return charge(player, false, true) or true
	end
	act("hide")
	beat(0.45)
	hide()
	return true
end
-- Проносится поперёк на границе видимости
function SCENES.streak(player)
	local root = alive(player)
	local side, far = if random:NextNumber() < 0.5 then -1 else 1, random:NextNumber(54, 82)
	local at = around(root, side * 72, far)
	if not firm(at) or not appear(at, root.CFrame.RightVector * side) then
		return false
	end
	local cry = random:NextNumber() < 0.3
	act("run")
	local began = os.clock()
	local middle, last = around(root, side * 18, far * 0.92), around(root, -side * 74, far)
	for _, goal in { middle, last } do
		go(goal, RUSH, "run", 3)
		if cry then
			voice("hiss")
			cry = false
		end
	end
	hide()
	return os.clock() - began > 0.5
end
function SCENES.shadow(player) -- подкрадывается, но не нападает
	return stalk(player, false)
end
-- Ходит по веткам над головой
function SCENES.branches(player)
	local root = alive(player)
	local tree = pick(root, 24, 56, function(item)
		return item.climb and (if watched(item.at, 0.5) then 0 else 1) or nil
	end)
	if not tree or not appear(behind(tree, root, 4.5), root.Position - tree.at) then
		return false
	end
	climb(tree, (tree.at - root.Position) * FLAT)
	voice("creak")
	for _ = 1, random:NextInteger(2, 4) do
		beat(random:NextNumber(1.2, 3.4))
		root = alive(player)
		local best, least = nil, math.huge
		for _, item in near(me.tree.at, 64) do
			local far = math.abs(((item.at - root.Position) * FLAT).Magnitude - 24)
			if item.climb and item ~= me.tree and far < least then
				best, least = item, far
			end
		end
		if not best then
			break
		end
		hop(best)
	end
	beat(random:NextNumber(0.5, 2))
	if watched(me.at, 0.42) then
		down()
	end
	hide()
	return true
end
function SCENES.howl() -- крик вдалеке
	hide()
	voice("call")
	beat(random:NextNumber(3, 6))
	return true
end

-- ДОМ. Обходит окна, стучит, скребёт, ходит по крыше; потом либо уходит, либо выбивает дверь
local function entry(player, house) -- внутрь
	local door, frame = house.door, house.doors[1]
	local front, inner = (frame * CFrame.new(0, 0, -6.6)).Position, (frame * CFrame.new(0, 0, 4)).Position
	go(front, SNEAK * 2, "sneak", 9)
	local began = os.clock()
	while os.clock() - began < 0.5 do
		beat()
		stand(me.at, frame.Position - me.at)
	end
	if door and not door.open and not door.broken then
		for index = 1, random:NextInteger(2, 5) do
			if door.open or door.broken then
				break
			end
			clip("ram")
			beat(Mglets.RAM)
			door.hit(0.6 + index * 0.25)
			beat(0.5)
			clip(nil)
			if random:NextNumber() < 0.4 then
				voice("growl")
			end
			beat(random:NextNumber(0.1, 1.5))
		end
		if home(alive(player).Position) ~= house then
			return
		end
		clip("ram")
		beat(Mglets.RAM)
		door.smash()
		voice("scream")
		beat(0.3)
		clip(nil)
	end
	act("crawl")
	began = os.clock()
	local doubt = random:NextNumber() < 0.2 -- постоит на пороге и уйдёт
	while not glide(if doubt then frame.Position else inner, if doubt then 5 else 17, beat()) and os.clock() - began < 3 do
	end
	if doubt then
		began = os.clock()
		while os.clock() - began < 3.2 do
			beat()
			stand(me.at, alive(player).Position - me.at)
		end
		began = os.clock()
		while not glide(front, 9, beat(), alive(player).Position - me.at) and os.clock() - began < 3 do
		end
		return
	end
	while os.clock() - began < 9 do
		local delta = beat()
		local root = alive(player)
		if home(root.Position) ~= house then -- выскочил
			go(front, RUN, "run", 1)
			charge(player, false, true)
			return
		elseif reach(root, 8) then
			act("stand")
			strike(player, IN)
			break
		end
		glide(root.Position, 24, delta)
	end
	act("crawl")
	began = os.clock()
	while not glide(front, 20, beat()) and os.clock() - began < 3 do
	end
end
function SCENES.siege(player)
	local house = home(alive(player).Position)
	if not house then
		return false
	end
	hide()
	local function still() -- добыча ещё в доме
		return home(alive(player).Position) == house
	end
	local low = -house.size.Y / 2
	local start = house.at * Vector3.new(random:NextNumber(-40, 40), low, if random:NextNumber() < 0.5 then -44 else 44)
	if not appear(start, house.at.Position - start) then
		return false
	end
	for _ = 1, random:NextInteger(2, 5) do
		if not still() then
			break
		end
		local luck = random:NextNumber()
		if luck < 0.42 then -- окно
			local window = house.windows[random:NextInteger(1, #house.windows)]
			if go((window * CFrame.new(0, 0, -5.6)).Position, SNEAK * 1.9, "sneak", 11) then
				act("window")
				local began, seen, last = os.clock(), 0, random:NextNumber(4, 10)
				if random:NextNumber() < 0.3 then
					voice("breath")
				end
				while os.clock() - began < last and seen < 1.1 do
					local delta = beat()
					local root = alive(player)
					stand(me.at, window.Position - me.at)
					seen += if facing(player, root, window.Position) > 0.9 then delta else 0
				end
				if house.print and random:NextNumber() < 0.6 then
					house.print(window) -- на стекле остаётся след
				end
				act("bush") -- мигом вниз, под подоконник
				beat(random:NextNumber(0.5, 1.6))
			end
		elseif luck < 0.6 and house.door and not house.door.broken and not house.door.open then -- стучит, как человек
			local frame = house.doors[1]
			if go((frame * CFrame.new(0, 0, -6.4)).Position, SNEAK * 1.5, "sneak", 11) then
				stand(me.at, frame.Position - me.at)
				beat(0.4)
				stand(me.at, frame.Position - me.at)
				clip("knock")
				voice("knock")
				beat(1.7)
				clip(nil)
				act("hide")
				beat(random:NextNumber(3, 7))
			end
		elseif luck < 0.76 then -- шаги по крыше
			hide()
			local half, sign = house.size.X * 0.36, if random:NextNumber() < 0.5 then -1 else 1
			local function ridge(part) -- по коньку: доски рваные, поэтому высота своя, а не под ногами
				return house.at * CFrame.new(half * sign * (part * 2 - 1), house.size.Y / 2 + 7.3, 0) * CFrame.Angles(0, -sign * math.pi / 2, 0)
			end
			if appear(ridge(0).Position, ridge(0).LookVector) then
				act("bush")
				place(ridge(0))
				voice("thump")
				local heard = 0
				frames(random:NextNumber(4, 7), function(part) -- с остановками, будто прислушивается
					local walked = math.clamp(part + math.sin(part * math.pi * 6) / (math.pi * 6), 0, 1)
					place(ridge(walked))
					if part * 5 > heard + 1 then
						heard += 1
						voice("thump")
					end
				end)
				me.face = ridge(1).LookVector
				local front = (house.doors[1] * CFrame.new(random:NextNumber(-9, 9), 0, -13)).Position
				jump(front, 2, 0.6)
				voice("thump")
			end
		elseif luck < 0.9 then -- скребёт стену
			local window = house.windows[random:NextInteger(1, #house.windows)]
			if go((window * CFrame.new(7, 0, -4.4)).Position, SNEAK * 1.9, "sneak", 11) then
				voice("scratch")
				local began = os.clock()
				local goal = (window * CFrame.new(-7, 0, -4.4)).Position
				while os.clock() - began < 3.5 and not glide(goal, 4, beat(), window.Position - me.at) do
				end
			end
		else -- тишина
			act("hide")
			beat(random:NextNumber(5, 10))
		end
	end
	-- Дом не спасает, но и не приговор: чем дольше игрока не трогали, тем вернее войдёт; в открытую дверь - охотнее
	local own = memory[player]
	local ripe = math.clamp((if own then os.clock() - own.calm else 60) / 100, 0.25, 1)
	if still() and random:NextNumber() < ripe * (if house.door and (house.door.open or house.door.broken) then 0.7 else 0.45) then
		entry(player, house)
	end
	hide()
	return true
end

-- РЕЖИССЁР. Помнит, сколько каждого не трогали, и не повторяется
local SCARES = { stare = 1.2, corner = 1.5, streak = 1, shadow = 1.3, branches = 0.9, howl = 0.5 }
local ATTACKS = { stalk = 1.3, bush = 1.1, drop = 1.3, charge = 0.9 }
local recent = {}
local quiet, grim = 0, false -- когда лес последний раз замолкал; после тишины нападёт наверняка
local called = os.clock() -- когда последний раз мог зайти в пустой дом
local function victim()
	local best, most = nil, 0
	for _, player in folk() do
		local root = body(player)
		if root then
			local own = memory[player]
			if not own or own.character ~= player.Character then -- появился заново
				own = { character = player.Character, calm = os.clock() }
				memory[player] = own
			end
			local alone = 200
			for _, other in folk() do
				local friend = other ~= player and body(other)
				alone = if friend then math.min(alone, (friend.Position - root.Position).Magnitude) else alone
			end
			local score = (0.5 + alone / 200 + math.min((os.clock() - own.calm) / 90, 1.5)) * random:NextNumber(0.6, 1.4)
			if score > most then
				best, most = player, score
			end
		end
	end
	return best
end
local function choose(list)
	local best, most = nil, 0
	for name, weight in list do
		local value = weight * random:NextNumber(0.3, 1) * (if recent[1] == name then 0.05 elseif recent[2] == name then 0.45 else 1)
		if value > most then
			best, most = name, value
		end
	end
	return best
end
local function live()
	local player = victim()
	if not player then -- никого: уходит подальше и ждёт
		workspace:SetAttribute("MgletsPlan", "ждёт")
		act("still")
		beat(1)
		return
	end
	local root = alive(player)
	if os.clock() - called > 240 then -- дом пуст и никто не увидит: он туда заходил
		local house, close = (shared.Homes or {})[1], false
		for _, other in folk() do
			local near = body(other)
			close = close or near and house and (near.Position - house.at.Position).Magnitude < 90
		end
		if house and house.visit and not close then
			called = os.clock() - random:NextNumber(0, 120)
			if random:NextNumber() < 0.6 then
				house.visit()
			end
		end
	end
	local own = memory[player]
	local calm = os.clock() - own.calm
	local bold = if workspace:GetAttribute("MgletsOn") == 2 then 1.6 else 1
	local name = shared.MgletsScene
	if name then
		-- проверка из чата
	elseif home(root.Position) then
		name = if random:NextNumber() < 0.75 * bold then "siege" else "howl"
	elseif grim or random:NextNumber() < math.clamp((calm - 20) / 120, 0, 0.7) * bold then
		name = choose(ATTACKS)
	else
		name = choose(SCARES)
	end
	workspace:SetAttribute("MgletsPlan", name)
	me.fed = false
	local ok, result = pcall(SCENES[name], player)
	if not ok and result == STOP then
		error(STOP, 0)
	elseif not ok and result ~= GONE then
		warn("[Мглец]", name, result)
	end
	if not me then
		error(STOP, 0)
	end
	clip(nil)
	me.model:SetAttribute("Lean", nil)
	workspace:SetAttribute("MgletsLast", `{name}: {if ok then (if me.fed then "схватил " .. tostring(workspace:GetAttribute("MgletsDeath")) elseif result then "прошла" else "негде") else result}`)
	if ok and not result then
		beat(0.2) -- негде сыграть: сразу другая
		return
	end
	grim = false
	table.insert(recent, 1, name)
	recent[4] = nil
	if me.fed then
		own.calm = os.clock() + 10 -- наелся: какое-то время только пугает
	end
	hide()
	workspace:SetAttribute("MgletsPlan", "нигде")
	-- Тишина между сценами бывает и мгновенной, и долгой
	local luck = random:NextNumber()
	if not me.fed and luck > 0.72 and os.clock() - quiet > 170 and not shared.MgletsScene then
		-- Лес замолкает весь: ни веток, ни ветра (на устройствах - Mglets.client). Чем это кончится, неизвестно
		quiet = os.clock()
		workspace:SetAttribute("MgletsHush", true)
		beat(random:NextNumber(13, 30))
		workspace:SetAttribute("MgletsHush", nil)
		grim = random:NextNumber() < 0.6
		beat(if grim then random:NextNumber(0, 3) else random:NextNumber(4, 16))
		return
	end
	beat(if shared.MgletsScene then 1 elseif me.fed then random:NextNumber(10, 24) elseif luck < 0.25 then random:NextNumber(0.5, 2) elseif luck < 0.8 then random:NextNumber(4, 13) / bold else random:NextNumber(14, 30) / bold)
end

-- Тело
local meshes = {}
local function dress(at)
	local model = Instance.new("Model")
	model.Name = "Mglets"
	model:SetAttribute("Keep", true) -- «Очистка» (restart.luau) его не трогает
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
	me = { model = model, root = root, at = at, face = -Vector3.zAxis, fresh = 0 }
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
	workspace:SetAttribute("MgletsHush", nil)
end
api.onStop(remove)
local function wanted()
	return (workspace:GetAttribute("MgletsOn") or 0) > 0 and Land.valley()
end
for _, name in { "MgletsOn", "Map" } do
	api.connect(workspace:GetAttributeChangedSignal(name), function()
		if me and not wanted() then
			remove()
		end
	end)
end
api.spawn(function()
	for title, id in SKINS do
		local raw
		for attempt = 1, 40 do -- без модели его не будет на этом сервере вовсе, поэтому просим, пока не дадут
			local ok, result = pcall(function()
				return game:GetService("InsertService"):LoadAsset(id)
			end)
			if ok then
				raw = result
				break
			elseif attempt % 5 == 1 then
				warn("[Мглец] модель не загрузилась:", result)
			end
			task.wait(math.min(attempt * 2, 15))
		end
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
		task.wait()
		if me and not me.model.Parent then
			remove() -- тело кто-то убрал (F3X, команда админа): появится заново
		end
		if not wanted() then
			task.wait(0.3)
		elseif not me then
			if #trees == 0 then
				trees = Land.trees()
				for _, tree in trees do
					local key = Vector3.new(tree.at.X // SIDE, 0, tree.at.Z // SIDE)
					grid[key] = grid[key] or {}
					table.insert(grid[key], tree)
				end
			end
			local spot = workspace:GetAttribute("MgletsAt") or Vector3.new(-190, 0, 150)
			dress(Vector3.new(spot.X, Land.height(spot.X, spot.Z) + 2, spot.Z))
		else
			local ok, problem = pcall(live)
			if not ok and problem ~= STOP and problem ~= GONE then
				warn("[Мглец]", problem)
			end
			if held then
				release()
			end
		end
	end
end)
return "Мглец готов"
