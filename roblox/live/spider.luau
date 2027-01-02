-- Монстр «Паук» для backrooms: пока скелет из палок по видео владельца. Превращает monster.luau (вид "spider"); ход по земле,
-- стенам и потолку и палки двигает src/client/Spider, позы в src/shared/Spider. Здесь тело, кнопки, урон, захват и когда какое движение.
local api = ...
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Spider = require(ReplicatedStorage:WaitForChild("Spider", 10))
local WALK, RUN = 14, 36
local DAMAGE = { attack = 45, stab = 60, bite = 35, eat = 40, throw = 25 }
local SLOW = { attack = 3, alert = 2, light = 5, hit = 4, stab = 6, grab = 8, bite = 8, eat = 5, throw = 6 } -- скорость, пока идёт движение

-- Шип - настоящий конус, разрезанный вдоль на три цельные доли. Долю вырезаем из бруска: лишнее снимают повёрнутые кубы.
-- shard: { деталь, место относительно оси конуса }
local shard
do
	local long, wide = Spider.PRONG, Spider.CONE
	local brick = Instance.new("Part")
	brick.Size, brick.CFrame = Vector3.new(wide * 2, Spider.PRONG, wide * 2), CFrame.new(0, long / 2, 0)
	local cuts = {}
	local function cut(normal, point) -- убрать всё, что снаружи плоскости
		local cube = Instance.new("Part")
		cube.Size, cube.CFrame = Vector3.one * 12, CFrame.lookAlong(point + normal * 6, normal)
		table.insert(cuts, cube)
	end
	local slope = math.atan2(wide * math.cos(math.rad(12)), long)
	for index = -2, 2 do -- бок: пять граней по 24 градуса
		local angle = math.rad(index * 24)
		cut(Vector3.new(math.cos(angle) * math.cos(slope), math.sin(slope), math.sin(angle) * math.cos(slope)), Vector3.new(0, long, 0))
	end
	for side = -1, 1, 2 do -- разрезы до оси
		local angle = math.rad(side * 150)
		cut(Vector3.new(math.cos(angle), 0, math.sin(angle)), Vector3.zero)
	end
	local ok, piece = pcall(function()
		return game:GetService("GeometryService"):SubtractAsync(brick, cuts, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise, SplitApart = false })[1]
	end)
	if ok then
		piece.UsePartColor = true
		shard = { piece, piece.CFrame }
	else
		warn("Шип не вырезался: " .. tostring(piece))
	end
end

local now -- { player, character, model, extras, gui, running, till, clip, hurt, lit, health, held }
local function fx()
	return shared.MonsterFx
end
local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function humanoidOf(session)
	return session.character:FindFirstChildOfClass("Humanoid")
end
local function pace(session)
	local motor = session.extras[2]
	motor:SetAttribute("Speed", if os.clock() < session.till then SLOW[session.clip] elseif session.running then RUN else WALK)
end
local function play(session, clip)
	session.clip, session.till = clip, os.clock() + Spider.length(clip) * 0.92
	session.model:SetAttribute("Clip", clip)
	session.model:SetAttribute("Began", workspace:GetServerTimeNow())
	pace(session)
	task.delay(Spider.length(clip) * 0.92 + 0.05, function()
		if now == session then
			pace(session)
		end
	end)
end
-- Отпустить схваченного; push - скорость броска
local function release(session, push)
	local held = session.held
	if not held then
		return
	end
	session.held = nil
	held.grip:Destroy()
	for part in held.light do
		part.Massless = false
	end
	if session.gui.Parent then
		session.gui.SpiderGrab.Text = "ХВАТ"
	end
	local root, humanoid = held.root, held.humanoid
	if not root.Parent or not humanoid.Parent then
		return
	end
	local owner = Players:GetPlayerFromCharacter(held.model)
	root:SetNetworkOwner(nil) -- пока летит, движение считает сервер
	local _, yaw = root.CFrame:ToOrientation()
	root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = push or Vector3.zero, Vector3.zero
	task.delay(if push then 1.1 else 0.15, function()
		if humanoid.Parent and root.Parent then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			if owner and owner.Parent then
				root:SetNetworkOwner(owner)
			else
				root:SetNetworkOwnershipAuto()
			end
		end
	end)
end
local function finish()
	local session = now
	now = nil
	if not session then
		return
	end
	release(session)
	for _, item in session.extras do
		if typeof(item) == "RBXScriptConnection" then
			item:Disconnect()
		else
			item:Destroy()
		end
	end
	session.model:Destroy()
	session.gui:Destroy()
	local humanoid = humanoidOf(session)
	local root = session.character:FindFirstChild("HumanoidRootPart")
	if root then -- мог висеть вниз головой
		local _, yaw = root.CFrame:ToOrientation()
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	if humanoid then
		humanoid.CameraOffset = Vector3.zero
		if humanoid.Health > 0 then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end
end
local function panel(player)
	local gui = make("ScreenGui", nil, { Name = "SpiderPanel", ResetOnSpawn = false })
	for _, info in { { "SpiderStrike", "УДАР", 110, 36, 76 }, { "SpiderStab", "ШИП", 194, 36, 66 }, { "SpiderGrab", "ХВАТ", 268, 36, 66 }, { "SpiderBite", "УКУС", 110, 120, 66 }, { "SpiderRun", "БЕГ", 184, 110, 58 }, { "SpiderAlert", "КРИК", 250, 110, 58 } } do
		local button = make("TextButton", gui, {
			Name = info[1], Text = info[2], Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromHex("#F0F1F4"),
			BackgroundColor3 = Color3.fromHex("#6B6E75"), BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -info[3], 1, -info[4]), Size = UDim2.fromOffset(info[5], info[5]),
		})
		button:SetAttribute("Live", true)
		make("UICorner", button, { CornerRadius = UDim.new(1, 0) })
		make("UIStroke", button, { Color = Color3.fromHex("#C9CBD1"), Transparency = 0.5, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	end
	return api.add(gui, player:WaitForChild("PlayerGui"))
end
local start
function start(player)
	finish()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Spider"
	model:SetAttribute("MonsterPart", true) -- monster.luau уберёт вместе с превращением
	humanoid.PlatformStand = true
	local joint = make("Attachment", root, { Name = "SpiderJoint" })
	local runner = make("LinearVelocity", root, { Name = "SpiderRunner", Attachment0 = joint, MaxForce = math.huge, VectorVelocity = Vector3.zero, RelativeTo = Enum.ActuatorRelativeTo.World })
	local turn = make("AlignOrientation", root, { Name = "SpiderTurn", Attachment0 = joint, Mode = Enum.OrientationAlignmentMode.OneAttachment, MaxTorque = math.huge, Responsiveness = 60, CFrame = root.CFrame.Rotation })
	local base = CFrame.new(0, -Spider.STAND, 0)
	local feet = {}
	for index, info in Spider.LIMBS do
		feet[index] = base * (info.rest + Vector3.new(0, if index > 4 then 0 else Spider.ANKLE, 0))
	end
	local places = Spider.solve(base, feet, Spider.clip("idle", 0), 0)
	for _, stick in Spider.STICKS do
		local cone = shard and stick[1]:sub(1, 5) == "Prong"
		local at = places[stick[1]] * (if cone then shard[2] else CFrame.identity)
		local part = if cone then shard[1]:Clone() else Instance.new("Part")
		if not cone then
			part.Size, part.Shape = stick[2], if stick[4] then Enum.PartType.Ball else Enum.PartType.Block
		end
		for name, value in {
			Name = stick[1], Color = stick[3], Material = Enum.Material.SmoothPlastic, CanCollide = false, CanTouch = false, CanQuery = false, Anchored = false,
			Massless = true, CFrame = root.CFrame * at, CastShadow = stick[2].Y > 1,
		} do
			part[name] = value
		end
		part:SetAttribute("Offset", if cone then shard[2] else nil)
		make("Motor6D", part, { Name = "Hold", Part0 = root, Part1 = part, C0 = at })
		part.Parent = model
	end
	model.Parent = character
	make("ObjectValue", model, { Name = "Prey" }) -- к кому тянется шип
	-- Невидимый шар вокруг тела: в него попадают мечи и пистолеты
	local hull = make("Part", nil, { Name = "SpiderHull", Shape = Enum.PartType.Ball, Size = Vector3.one * 5.6, Transparency = 1, Massless = true, CanCollide = false, CFrame = root.CFrame * CFrame.new(0, 4, 0) })
	hull:SetAttribute("MonsterPart", true)
	make("Weld", hull, { Part0 = root, Part1 = hull, C0 = CFrame.new(0, 4, 0) })
	hull.CollisionGroup, hull.Parent = root.CollisionGroup, character
	humanoid.CameraOffset = Vector3.new(0, 5, 0)
	now = { player = player, character = character, model = model, extras = { hull, runner, turn, joint }, gui = panel(player), running = false, till = 0, clip = "alert", hurt = 0, lit = 0, health = humanoid.Health }
	local session = now
	play(session, "alert")
	-- Ранили: поджал ноги
	table.insert(session.extras, humanoid.HealthChanged:Connect(function(health)
		local lost = session.health - health
		session.health = health
		if lost > 2 and health > 0 and os.clock() - session.hurt > 2.5 and os.clock() > session.till and not session.held then
			session.hurt = os.clock()
			fx().sound(root, fx().growl(), 1.2)
			play(session, "hit")
		end
	end))
	task.spawn(function()
		local params = RaycastParams.new()
		while now == session and model:IsDescendantOf(workspace) do
			task.wait(0.25)
			if session.held and (session.held.humanoid.Health <= 0 or not session.held.root.Parent) then
				release(session)
			end
			-- Светят фонарём в глаза: закрывается
			for _, other in Players:GetPlayers() do
				local body = other ~= player and other.Character
				local tool, head = body and body:FindFirstChild("Фонарик"), body and body:FindFirstChild("HumanoidRootPart")
				local lens = tool and tool:FindFirstChild("Lens")
				local light = lens and lens:FindFirstChildOfClass("PointLight")
				if light and light.Enabled and light.Brightness > 0.05 and head and os.clock() - session.lit > 6 and os.clock() > session.till then
					local eye = root.CFrame * Vector3.new(0, 4.4, -1)
					local way = eye - head.Position
					params.FilterDescendantsInstances = { body, character }
					if way.Magnitude < 45 and way.Magnitude > 1 and ((way * Vector3.new(1, 0, 1)).Unit):Dot(head.CFrame.LookVector) > 0.9 and root.CFrame.LookVector:Dot(way) < 0
						and not session.held and not workspace:Raycast(head.Position, way, params) then
						session.lit = os.clock()
						fx().sound(root, fx().growl(), 0.8)
						play(session, "light")
					end
				end
			end
		end
		if now == session then
			finish()
			task.wait(1.5) -- превратили ещё раз поверх: тело убрано, а вид прежний
			if not now and player.Character == character and character.Parent and humanoid.Health > 0 and player:GetAttribute("MonsterKind") == "spider" then
				start(player)
			end
		end
	end)
end

-- Кого можно ударить
local function soul(session, model)
	local humanoid, body = model:FindFirstChildOfClass("Humanoid"), model:FindFirstChild("HumanoidRootPart")
	if model ~= session.character and humanoid and body and humanoid.Health > 0 and body.AssemblyRootPart == body and not model:FindFirstChildOfClass("ForceField") and not model:GetAttribute("Pinned") then
		return humanoid, body
	end
	return nil
end
-- Ближайший, до кого достаёт верхняя рука: перед пауком, а с потолка и стены - и над спиной, то есть внизу на полу
local function prey(session, root)
	local shoulder = root.CFrame * (Spider.SHOULDER + Vector3.new(0, Spider.BODY - Spider.STAND, 0))
	local best, near = nil, Spider.REACH + 2.5
	local params = RaycastParams.new()
	for _, model in workspace:GetChildren() do
		if model:IsA("Model") then
			local _, body = soul(session, model)
			local way = body and body.Position - shoulder
			if body and way.Magnitude < near and root.CFrame:PointToObjectSpace(body.Position).Z < 7 then
				params.FilterDescendantsInstances, params.RespectCanCollide = { session.character, model }, true
				if not workspace:Raycast(shoulder, way, params) then
					best, near = body, way.Magnitude
				end
			end
		end
	end
	return best, near
end
local function begin(session, clip, volume)
	local root = session.character:FindFirstChild("HumanoidRootPart")
	if root then
		play(session, clip)
		fx().sound(root, fx().growl(), volume)
	end
	return root
end
local function reached(session, clip, root) -- дождаться мига удара
	task.wait(Spider.HIT[clip])
	return now == session and session.clip == clip and root.Parent ~= nil
end
local function shake(model, amount)
	local victim = Players:GetPlayerFromCharacter(model)
	if victim then
		api.camera(victim, { Shake = amount })
	end
end
-- Удар по всем в коробке перед пауком: at и size - в осях паука
local function sweep(session, root, clip, at, size, force)
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = { session.character }
	local look, seen = root.CFrame.LookVector, {}
	for _, part in workspace:GetPartBoundsInBox(root.CFrame * CFrame.new(at), size, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and not seen[model] then
			seen[model] = true
			if shared.Barriers and model.Parent and model.Parent.Name == "Barriers" then
				shared.Barriers.smash(model, look, 150)
				continue
			end
			local humanoid, body = soul(session, model)
			if humanoid then
				fx().bleed(body, 30)
				fx().knock(model, humanoid, body, look, DAMAGE[clip], force)
				shake(model, 2)
			end
		end
	end
end
-- УДАР: заносит обе руки и обрушивает вперёд
local function strike(session)
	local root = begin(session, "attack", 1.3)
	if root and reached(session, "attack", root) then
		if root.CFrame.UpVector.Y > 0.7 then
			fx().dust(root)
		end
		fx().sound(root, "rbxassetid://365001429", 1.2)
		api.camera(session.player, { Shake = 1 })
		sweep(session, root, "attack", Vector3.new(0, 1, -9), Vector3.new(9, 9, 14), 60)
	end
end
-- ШИП: три части сомкнуты, рука пронзает ближайшего
local function stab(session)
	local root = session.character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local goal = prey(session, root)
	session.model.Prey.Value = goal
	begin(session, "stab", 1)
	if goal and reached(session, "stab", root) and goal.Parent then
		local humanoid, body = soul(session, goal.Parent)
		if humanoid and (body.Position - root.Position).Magnitude < Spider.REACH + 9 then
			fx().bleed(body, 70)
			fx().sound(body, fx().splat(), 2)
			humanoid:TakeDamage(DAMAGE.stab)
			shake(goal.Parent, 2)
			api.camera(session.player, { Shake = 0.8 })
		end
	end
end
-- ХВАТ: щипцы раскрываются и смыкаются на ближайшем
local function seize(session)
	local root = session.character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local goal = prey(session, root)
	session.model.Prey.Value = goal
	begin(session, "grab", 1)
	if not goal or not reached(session, "grab", root) or not goal.Parent then
		return
	end
	local model = goal.Parent
	local humanoid, body = soul(session, model)
	if not humanoid or (body.Position - root.Position).Magnitude > Spider.REACH + 9 then
		return
	end
	local light = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and not part.Massless then
			part.Massless, light[part] = true, true
		end
	end
	humanoid.Sit, humanoid.PlatformStand = false, true
	root.RootPriority = 100
	-- Место добычи каждый кадр ставит src/client/Spider, у сервера - среднее
	local grip = make("Motor6D", nil, { Name = "SpiderGrip", Part0 = root, Part1 = body, C0 = root.CFrame:ToObjectSpace(body.CFrame) })
	grip.Parent = root
	if not root.Anchored then
		root:SetNetworkOwner(session.player)
	end
	session.held = { model = model, root = body, humanoid = humanoid, grip = grip, light = light }
	session.gui.SpiderGrab.Text = "БРОСИТЬ"
	fx().sound(body, fx().splat(), 1)
	shake(model, 1.5)
	task.delay(0.5, function()
		if grip.Parent then
			grip.C0 = CFrame.new(0, 7.4, -6.9) * CFrame.Angles(0, math.pi, 0)
		end
	end)
end
local function hurl(session)
	local root, held = begin(session, "throw", 1.2), session.held
	if root and reached(session, "throw", root) and session.held == held then
		local humanoid, body = held.humanoid, held.root
		local look = root.CFrame.LookVector
		release(session, look * 95 + Vector3.new(0, 28, 0))
		fx().sound(body, "rbxassetid://365001429", 1)
		humanoid:TakeDamage(DAMAGE.throw)
		shake(held.model, 2)
	end
end
-- УКУС: бросок пастью вперёд, а схваченного подносит к челюстям и кусает дважды
local function bite(session)
	local held = session.held
	if not held then
		local root = begin(session, "bite", 1)
		if root and reached(session, "bite", root) then
			fx().sound(root, fx().splat(), 1)
			sweep(session, root, "bite", Vector3.new(0, 1, -6.5), Vector3.new(7, 8, 8), 45)
		end
		return
	end
	local root = begin(session, "eat", 1)
	if not root or not reached(session, "eat", root) then
		return
	end
	for index = 1, 2 do
		if session.held ~= held or now ~= session or held.humanoid.Health <= 0 then
			return
		end
		fx().bleed(held.root, 50)
		fx().sound(held.root, fx().splat(), 1.8)
		held.humanoid:TakeDamage(DAMAGE.eat / 2)
		shake(held.model, 2)
		task.wait(0.26)
	end
end
api.onInput(function(player, kind, value)
	local session = now
	if kind ~= "button" or not session or session.player ~= player then
		return
	elseif value == "SpiderRun" then
		session.running = not session.running
		session.gui.SpiderRun.Text = if session.running then "ШАГ" else "БЕГ"
		pace(session)
	elseif os.clock() < session.till then
		return
	elseif value == "SpiderStrike" and not session.held then
		strike(session)
	elseif value == "SpiderStab" and not session.held then
		stab(session)
	elseif value == "SpiderGrab" then
		if session.held then
			hurl(session)
		else
			seize(session)
		end
	elseif value == "SpiderBite" then
		bite(session)
	elseif value == "SpiderAlert" then
		local root = session.character:FindFirstChild("HumanoidRootPart")
		play(session, "alert")
		if root then
			fx().sound(root, fx().roar(), 1.6)
		end
		api.camera(player, { Shake = 0.8 })
	end
end)

api.eachPlayer(function(player)
	local function check()
		if player:GetAttribute("MonsterKind") == "spider" then
			if not now or now.character ~= player.Character then
				start(player)
			end
		elseif now and now.player == player then
			finish()
		end
	end
	api.connect(player:GetAttributeChangedSignal("MonsterKind"), check)
	check()
end)
api.connect(Players.PlayerRemoving, function(player)
	if now and now.player == player then
		finish()
	end
end)
api.onStop(finish)
return "Паук готов"
