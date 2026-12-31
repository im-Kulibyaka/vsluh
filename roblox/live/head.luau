-- Монстр «Голова VR»: летающая голова с подвижной челюстью, рядом две тонкие иглы - руки. Превращает monster.luau (вид "head").
-- Голову, челюсть и иглы двигает устройство владельца (src/client/VrHead), оно же замечает уколы и присылает, куда вошла игла.
-- Здесь: детали, джойстики, урон. Атаки: 1 - игла (урон по месту, живой остаётся наколотым), 2 - укус (съедает наколотого),
-- 3 - дальняя: выбранного игрока сверху и сзади пробивает через голову большая игла и прижимает к земле.
local api = ...
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SIZE = 4.6 -- радиус головы
local HINGE = Vector3.new(0, -0.18, 0.3) -- ось челюсти, при радиусе 1
local UP, LOW = -0.08, -0.5 -- высота верхней и нижней губы спереди, при радиусе 1
local LENGTH = 26 -- длина иглы, как в src/client/VrHead
local DAMAGE = { head = 1000, body = 35, limb = 15 }
local FULL, HOLD, FAR = 3, 20, 150 -- жертв на одной игле, сколько секунд держит, дальше этого укол не засчитываем
local TEXT, GREY, LINE = Color3.fromHex("#F0F1F4"), Color3.fromHex("#6B6E75"), Color3.fromHex("#C9CBD1")
local now -- { player, character, model, needles = { R, L }, held = { [жертва] = данные } }

-- Голова: чёрный шар, разрезанный на верх и челюсть. Внутри красная пасть, зубья входят друг в друга зигзагом.
local BLACK, RED, WHITE = Color3.fromRGB(12, 12, 14), Color3.fromRGB(105, 12, 18), Color3.fromRGB(236, 233, 222)
local function lip(z, front) -- высота губы на глубине z
	return HINGE.Y + (front - HINGE.Y) * (HINGE.Z - z) / (HINGE.Z + 1)
end
local function solid(class, size, at, color)
	local part = Instance.new(class)
	part.Size, part.CFrame, part.Color, part.Material = size * SIZE, at.Rotation + at.Position * SIZE, color, Enum.Material.SmoothPlastic
	part.Anchored = true
	part.Parent = game:GetService("ServerStorage") -- слияние работает только с деталями, лежащими в игре
	return part
end
local function ball(radius, at, color)
	local part = solid("Part", Vector3.one * radius * 2, CFrame.new(at), color)
	part.Shape = Enum.PartType.Ball
	return part
end
local function below(front) -- всё, что ниже губы и впереди петли
	local along = CFrame.lookAlong(HINGE, Vector3.new(0, front - HINGE.Y, -1 - HINGE.Z).Unit)
	return solid("Part", Vector3.new(4, 3, 3), along * CFrame.new(0, -1.5, -1.5), RED)
end
local function done(result, ...)
	for _, part in { ... } do
		part:Destroy()
	end
	result.UsePartColor = false
	return result
end
local function teeth(count, low)
	local list, step, radius = {}, math.rad(15.5), 0.92
	for index = 1, count do
		local turn = (index - (count + 1) / 2) * step
		local out = Vector3.new(math.sin(turn), 0, -math.cos(turn))
		local z = out.Z * radius
		local from = if low then lip(z, LOW) - 0.04 else lip(z, UP) + 0.04
		local to = if low then lip(z, UP) - 0.02 else lip(z, LOW) + 0.02
		local wide, tall = 2 * radius * math.tan(step / 2), math.abs(to - from)
		local up = Vector3.new(0, if low then 1 else -1, 0)
		-- Зуб - два клина спина к спине; чуть утоплен, чтобы на краю шара не торчал
		local base = CFrame.fromMatrix(out * (radius - 0.02) + Vector3.new(0, from, 0), out, up)
		for side = 0, 1 do
			local half = solid("WedgePart", Vector3.new(0.085, tall, wide / 2), base * CFrame.Angles(0, math.pi * side, 0) * CFrame.new(0, tall / 2, -wide / 4), WHITE)
			table.insert(list, half)
		end
	end
	local first = table.remove(list, 1)
	local result = first:UnionAsync(list, Enum.CollisionFidelity.Box)
	first:Destroy()
	for _, part in list do
		part:Destroy()
	end
	return result
end
local parts = {}
do
	local whole, cut, hole = ball(1, Vector3.zero, BLACK), below(UP), ball(0.66, Vector3.new(0, -0.22, -0.28), RED)
	parts.Skull = done(whole:SubtractAsync({ cut, hole }, Enum.CollisionFidelity.Box), whole, cut, hole)
	whole, cut, hole = ball(1, Vector3.zero, BLACK), below(LOW), ball(0.62, Vector3.new(0, -0.22, -0.28), RED)
	local bowl = whole:IntersectAsync({ cut }, Enum.CollisionFidelity.Box)
	bowl.Parent = game:GetService("ServerStorage")
	parts.Jaw = done(bowl:SubtractAsync({ hole }, Enum.CollisionFidelity.Box), whole, cut, hole, bowl)
	for name, row in { Skull = teeth(9, false), Jaw = teeth(8, true) } do
		local part = parts[name]
		part:SetAttribute("At", part.CFrame) -- место в голове: его ставит src/client/VrHead
		row.Name, row.Anchored, row.Massless = "Teeth", false, true
		row.CanCollide, row.CanTouch, row.CanQuery = false, false, false
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = part, row, part.CFrame:ToObjectSpace(row.CFrame)
		weld.Parent = row
		row.Parent = part
		part.Parent = nil
	end
end
local spare = Instance.new("Folder") -- копии для скримеров (scare.luau)
spare.Name = "HeadParts"
for _, part in parts do
	part:Clone().Parent = spare
end
api.add(spare, game:GetService("ServerStorage"))
api.onStop(function()
	for _, part in parts do
		part:Destroy()
	end
end)

local remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
local old = remotes:FindFirstChild("VrHand")
if old then
	old:Destroy()
end
local remote = Instance.new("RemoteEvent")
remote.Name = "VrHand"
api.add(remote, remotes)

local function fx()
	return shared.MonsterFx
end
local function say(parent, id, volume)
	if fx() and parent and parent.Parent then
		fx().sound(parent, id, volume)
	end
end

local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function refresh()
	if now then
		now.gui.HeadDrop.Visible = next(now.held) ~= nil
		now.gui.HeadFinish.Visible = next(now.held) ~= nil
	end
end

-- Джойстики, ползунки рук, выпады и самонаводка (ведёт их src/client/VrHead) и кнопки атак
local function round(gui, name, text, position, size, textSize)
	local item = make("TextButton", nil, {
		Name = name, Text = text, Font = Enum.Font.GothamBold, TextSize = textSize, TextColor3 = TEXT, AutoButtonColor = false,
		BackgroundColor3 = GREY, BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(1, 1), Position = position, Size = UDim2.fromOffset(size, size),
	})
	item:SetAttribute("Live", true)
	make("UICorner", item, { CornerRadius = UDim.new(1, 0) })
	make("UIStroke", item, { Color = LINE, Transparency = 0.6, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	item.Parent = gui
	return item
end
local function panel(player)
	local gui = make("ScreenGui", nil, { Name = "HeadPanel", ResetOnSpawn = false })
	local function stick(name, text, x, size, y)
		local item = make("TextButton", nil, {
			Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = GREY, BackgroundTransparency = 0.7,
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(x.X, x.Y, 1, y or -22), Size = UDim2.fromOffset(size, size),
		})
		make("UICorner", item, { CornerRadius = UDim.new(1, 0) })
		make("UIStroke", item, { Color = LINE, Transparency = 0.6, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		local knob = make("Frame", item, {
			Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.38, 0.38),
			BackgroundColor3 = LINE, BackgroundTransparency = 0.45,
		})
		make("UICorner", knob, { CornerRadius = UDim.new(1, 0) })
		make("TextLabel", item, {
			Name = "Title", Text = text, Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = TEXT, BackgroundTransparency = 1, TextTransparency = 0.2,
			Position = UDim2.new(0, -10, 1, 4), Size = UDim2.new(1, 20, 0, 12),
		})
		item.Parent = gui
	end
	stick("StickFly", "ПОЛЁТ", Vector2.new(0, 76), 116)
	stick("StickL", "ЛЕВАЯ РУКА", Vector2.new(0, 202), 104)
	stick("StickR", "ПРАВАЯ РУКА", Vector2.new(1, -202), 104)
	stick("StickLook", "КАМЕРА", Vector2.new(1, -76), 116)
	-- Место и угол руки одним движением: взмах режет, короткое касание бьёт вперёд
	stick("StickSwingL", "УДАР ЛЕВОЙ", Vector2.new(0, 76), 96, -154)
	stick("StickSwingR", "УДАР ПРАВОЙ", Vector2.new(1, -76), 96, -154)
	stick("StickTurnL", "УГОЛ ЛЕВОЙ", Vector2.new(0, 202), 84, -146)
	stick("StickTurnR", "УГОЛ ПРАВОЙ", Vector2.new(1, -202), 84, -146)
	-- Ползунки: рука выдвигается туда, куда направлена игла
	for side, x in { L = Vector2.new(0, 280), R = Vector2.new(1, -280) } do
		local slide = make("TextButton", nil, {
			Name = "Slide" .. side, Text = "", AutoButtonColor = false, BackgroundColor3 = GREY, BackgroundTransparency = 0.7,
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(x.X, x.Y, 1, -22), Size = UDim2.fromOffset(34, 104),
		})
		make("UICorner", slide, { CornerRadius = UDim.new(0, 17) })
		make("UIStroke", slide, { Color = LINE, Transparency = 0.6, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		local knob = make("Frame", slide, {
			Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.85), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = LINE, BackgroundTransparency = 0.45,
		})
		make("UICorner", knob, { CornerRadius = UDim.new(1, 0) })
		make("TextLabel", slide, {
			Name = "Title", Text = "ДЛИНА", Font = Enum.Font.GothamBold, TextSize = 8, TextColor3 = TEXT, BackgroundTransparency = 1, TextTransparency = 0.2,
			Position = UDim2.new(0, -8, 1, 4), Size = UDim2.new(1, 16, 0, 12),
		})
		slide.Parent = gui
	end
	local speed = make("TextButton", nil, {
		Name = "SlideFly", Text = "", AutoButtonColor = false, BackgroundColor3 = GREY, BackgroundTransparency = 0.7,
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.fromOffset(180, 30),
	})
	make("UICorner", speed, { CornerRadius = UDim.new(0, 15) })
	make("UIStroke", speed, { Color = LINE, Transparency = 0.6, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local grip = make("Frame", speed, {
		Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.29, 0.5), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = LINE, BackgroundTransparency = 0.45,
	})
	make("UICorner", grip, { CornerRadius = UDim.new(1, 0) })
	make("TextLabel", speed, {
		Name = "Title", Text = "СКОРОСТЬ ПОЛЁТА", Font = Enum.Font.GothamBold, TextSize = 8, TextColor3 = TEXT, BackgroundTransparency = 1, TextTransparency = 0.2,
		Position = UDim2.new(0, 0, 1, 4), Size = UDim2.new(1, 0, 0, 12),
	})
	speed.Parent = gui
	-- Эти кнопки нажимает само устройство (src/client/VrHead), чтобы удар шёл без задержки
	round(gui, "StabL", "ВЫПАД", UDim2.new(0, 308, 1, -146), 56, 10):SetAttribute("Live", nil)
	round(gui, "StabR", "ВЫПАД", UDim2.new(1, -252, 1, -146), 56, 10):SetAttribute("Live", nil)
	round(gui, "HeadAim", "НАВОДКА\nВКЛ", UDim2.new(1, -256, 1, -292), 54, 8):SetAttribute("Live", nil)
	local again = round(gui, "HeadFinish", "ДОБИТЬ", UDim2.new(1, -136, 1, -292), 54, 9)
	again:SetAttribute("Live", nil)
	again.Visible = false
	round(gui, "HeadBite", "УКУС", UDim2.new(1, -16, 1, -292), 54, 11)
	round(gui, "HeadFar", "ДАЛЬНЯЯ", UDim2.new(1, -76, 1, -292), 54, 8)
	round(gui, "HeadDrop", "СБРОСИТЬ", UDim2.new(1, -196, 1, -292), 54, 8).Visible = false
	-- Список для дальней атаки
	local card = make("Frame", gui, {
		Name = "Targets", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -262, 0, 70), Size = UDim2.fromOffset(170, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromHex("#5E6169"), BackgroundTransparency = 0.45, Visible = false,
	})
	make("UIScale", card, { Scale = 0.78 })
	make("UICorner", card, { CornerRadius = UDim.new(0, 14) })
	local gap = UDim.new(0, 8)
	make("UIPadding", card, { PaddingLeft = gap, PaddingRight = gap, PaddingTop = gap, PaddingBottom = gap })
	make("UIListLayout", card, { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
	make("TextLabel", card, {
		Name = "Title", Text = "КОГО ПРОНЗИТЬ", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromHex("#D3D5DB"),
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 0,
	})
	local function veil() -- открыто меню: джойстики и кнопки головы убираем
		gui.Enabled = player:GetAttribute("MenuOpen") ~= true
	end
	veil()
	local link = player:GetAttributeChangedSignal("MenuOpen"):Connect(veil)
	gui.Destroying:Once(function()
		link:Disconnect()
	end)
	return api.add(gui, player:WaitForChild("PlayerGui"))
end
local function list(show)
	local card = now.gui.Targets
	for _, item in card:GetChildren() do
		if item:IsA("TextButton") then
			item:Destroy()
		end
	end
	card.Visible = show
	if not show then
		return
	end
	local function row(id, text, order)
		local item = make("TextButton", nil, {
			Name = `HeadPick_{id}`, Text = text, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = TEXT, TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = order, Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Color3.fromHex("#282A2F"), BackgroundTransparency = 0.5,
		})
		item:SetAttribute("Live", true)
		make("UICorner", item, { CornerRadius = UDim.new(0, 9) })
		item.Parent = card
	end
	for index, other in Players:GetPlayers() do
		if other ~= now.player then
			row(other.UserId, other.DisplayName, index)
		end
	end
	if workspace:FindFirstChild("Мишень") then
		row(0, "Мишень (проба)", 100)
	end
end

-- Снять жертву с иглы; push - с какой скоростью отлетает
local function drop(model, push)
	local held = now and now.held[model]
	if not held then
		return
	end
	now.held[model] = nil
	held.weld:Destroy()
	for part in held.light do
		part.Massless = false
	end
	for part in held.solid do
		part.CanCollide = true
	end
	local root, humanoid = held.root, held.humanoid
	if root:IsDescendantOf(workspace) and humanoid.Parent then
		local owner = Players:GetPlayerFromCharacter(model)
		if not root.Anchored then
			root:SetNetworkOwner(nil) -- пока летит, движение считает сервер
		end
		root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = push or Vector3.zero, Vector3.zero
		task.delay(if push then 1.1 else 0.15, function()
			if humanoid.Parent and root:IsDescendantOf(workspace) and humanoid.Health > 0 then
				humanoid.PlatformStand = false
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
				if not root.Anchored then
					if owner and owner.Parent then
						root:SetNetworkOwner(owner)
					else
						root:SetNetworkOwnershipAuto()
					end
				end
			end
		end)
	end
	refresh()
end
local function own(needle)
	if needle:IsDescendantOf(workspace) and now then
		needle:SetNetworkOwner(now.player)
	end
end
-- Наколоть: жертва держится за иглу там, куда та вошла. place - где тело относительно иглы (прислало устройство)
local function impale(needle, model, humanoid, root, place)
	local held = { needle = needle, root = root, humanoid = humanoid, light = {}, solid = {} }
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide then -- иначе наколотый расталкивал бы голову
			part.CanCollide = false
			held.solid[part] = true
		end
		if part:IsA("BasePart") and not part.Massless then
			part.Massless = true
			held.light[part] = true
		end
	end
	humanoid.Sit, humanoid.PlatformStand = false, true
	held.weld = Instance.new("Weld")
	held.weld.Name = "NeedleGrip"
	held.weld.Part0, held.weld.Part1, held.weld.C0 = needle, root, place
	held.weld.Parent = needle
	own(needle)
	now.held[model] = held
	refresh()
	local session, limit = now, os.clock() + HOLD
	task.spawn(function() -- погиб, вышел из игры или провисел слишком долго
		while now == session and now.held[model] == held do
			if humanoid.Health <= 0 or not root:IsDescendantOf(workspace) or os.clock() > limit and not session.biting then
				drop(model)
			end
			task.wait(0.1)
		end
	end)
end

local function zone(name)
	if name == "Head" then
		return "head"
	end
	return if name:find("Torso") or name == "HumanoidRootPart" then "body" else "limb"
end
-- Порез взмахом: ранит, но не накалывает
local CUT = { head = 45, body = 20, limb = 10 }
local function cut(side, model, name)
	local humanoid, root = model:FindFirstChildOfClass("Humanoid"), model:FindFirstChild("HumanoidRootPart")
	local part, mine = model:FindFirstChild(name), now.character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not mine or not part or not part:IsA("BasePart") or model == now.character then
		return
	end
	if model.Parent ~= workspace or model:FindFirstChildOfClass("ForceField") or model:GetAttribute("Pinned") or (root.Position - mine.Position).Magnitude > FAR then
		return
	end
	local where = zone(name)
	now.needles[side]:SetAttribute("Last", `cut {name}`)
	if fx() then
		fx().bleed(part, 35)
		say(part, fx().splat(), 1.6)
	end
	api.camera(now.player, { Shake = 0.6 })
	humanoid:TakeDamage(CUT[where])
end
-- Наколотого с размаху ударили о землю: гибель. at - место удара
local function smash(side, model, at)
	local held = now.held[model]
	if not held or held.needle ~= now.needles[side] or held.humanoid.Health <= 0 or now.biting or at ~= at or (at - held.root.Position).Magnitude > 45 then
		return
	end
	held.needle:SetAttribute("Last", "smash")
	local root, humanoid = held.root, held.humanoid
	drop(model)
	humanoid.BreakJointsOnDeath, humanoid.PlatformStand = false, true
	local _, turn = root.CFrame:ToOrientation()
	root.Anchored = true -- остаётся лежать на месте удара
	root.CFrame = CFrame.new(at + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, turn, 0) * CFrame.Angles(math.pi / 2, 0, 0)
	if fx() then
		fx().bleed(root, 150)
		say(root, fx().splat(), 2.5)
	end
	say(root, "rbxasset://sounds/impact_explosion_03.mp3", 1)
	api.camera(now.player, { Shake = 3 })
	humanoid.Health = 0
end
local function pierce(side, model, name, place)
	local needle = now.needles[side]
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root, part = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChild(name)
	local mine = now.character:FindFirstChild("HumanoidRootPart")
	if not needle or not humanoid or humanoid.Health <= 0 or not root or not part or not part:IsA("BasePart") or not mine or model == now.character then
		return
	end
	if model.Parent ~= workspace or model:FindFirstChildOfClass("ForceField") or (root.Position - mine.Position).Magnitude > FAR then
		return
	end
	local held = now.held[model]
	if model:GetAttribute("Pinned") or held and held.needle == needle or place ~= place or place.Position.Magnitude > LENGTH + 8 then
		return
	end
	local where = zone(name)
	needle:SetAttribute("Last", `{where} {name}`)
	if fx() then
		fx().bleed(part, if where == "limb" then 25 else 60)
		say(part, fx().splat(), 2)
		say(root, fx().growl(), 1.1)
	end
	if where == "head" then
		if fx() then
			fx().headBurst(model, part)
		end
		api.camera(now.player, { Shake = 2.5 })
		humanoid.Health = 0
		return
	end
	api.camera(now.player, { Shake = if where == "body" then 1.2 else 0.6 })
	humanoid:TakeDamage(DAMAGE[where])
	if humanoid.Health > 0 and not held then
		local count = 0
		for _, other in now.held do
			count += if other.needle == needle then 1 else 0
		end
		if count < FULL then
			impale(needle, model, humanoid, root, place)
		end
	end
end
api.connect(remote.OnServerEvent, function(player, kind, side, model, name, place)
	if not now or player ~= now.player or side ~= "R" and side ~= "L" then
		return
	end
	if kind == "swing" then
		say(now.needles[side], "rbxasset://sounds/swordslash.wav", 0.7)
	elseif kind == "hit" and typeof(model) == "Instance" and model:IsA("Model") and type(name) == "string" and typeof(place) == "CFrame" then
		pierce(side, model, name, place)
	elseif kind == "cut" and typeof(model) == "Instance" and model:IsA("Model") and type(name) == "string" then
		cut(side, model, name)
	elseif kind == "smash" and typeof(model) == "Instance" and typeof(name) == "Vector3" then
		smash(side, model, name)
	end
end)
local function dropAll(push)
	for model, held in table.clone(now.held) do
		drop(model, if push then held.needle.CFrame.UpVector * 90 + Vector3.new(0, 40, 0) else nil)
	end
end

-- Живой ли персонаж
local function alive(model)
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local root, head = model and model:FindFirstChild("HumanoidRootPart"), model and model:FindFirstChild("Head")
	if humanoid and humanoid.Health > 0 and root and head and model.Parent == workspace then
		return humanoid, root, head
	end
	return nil, nil, nil
end
local CRUNCH = "rbxassetid://9119229504"

-- Атака 2: игла подносит наколотого ко рту, челюсть открывается и смыкается. Движение считает устройство по атрибуту Bite.
local function bite()
	local session = now
	if session.biting then
		return
	end
	session.biting = true
	local victim, held = next(session.held)
	session.model:SetAttribute("Bite", HttpService:JSONEncode({ id = os.clock(), side = if victim then (if held.needle == session.needles.R then "R" else "L") else nil }))
	say(session.skull, fx() and fx().growl(), 1.8)
	task.wait(if victim then 0.95 else 0.42)
	if now ~= session then
		return
	end
	local mouth = session.skull.CFrame * session.skull:GetAttribute("At"):Inverse() * Vector3.new(0, -0.4 * SIZE, -1.1 * SIZE)
	say(session.jaw, CRUNCH, 2.5)
	api.camera(session.player, { Shake = 2 })
	if victim and alive(victim) and session.held[victim] == held then -- съеден
		if fx() then
			fx().bleed(session.jaw, 170)
			fx().bleed(session.skull, 60)
			say(session.jaw, fx().splat(), 2.5)
		end
		for _, item in victim:GetDescendants() do
			if item:IsA("BasePart") or item:IsA("Decal") then
				item.Transparency = 1
			end
		end
		held.humanoid.Health = 0
	elseif not victim then -- кусает того, кто прямо перед ртом
		for _, model in workspace:GetChildren() do
			local humanoid, root = alive(model)
			if humanoid and model ~= session.character and (root.Position - mouth).Magnitude < 7.5 and not model:FindFirstChildOfClass("ForceField") then
				humanoid:TakeDamage(50)
				if fx() then
					fx().bleed(root, 80)
				end
			end
		end
	end
	task.wait(0.6)
	session.biting = false
end

-- Атака 3: игла падает сверху и сзади, куда жертва не смотрит, входит в голову и прижимает её к земле
local function far(id)
	local session = now
	local target = Players:GetPlayerByUserId(id)
	local model = target and target.Character
	if id == 0 then
		local mine, best = session.skull.Position, math.huge
		for _, item in workspace:GetChildren() do
			local _, root = alive(item)
			if item.Name == "Мишень" and root and (root.Position - mine).Magnitude < best then
				model, best = item, (root.Position - mine).Magnitude
			end
		end
	end
	local humanoid, root, head = alive(model)
	if session.casting or not humanoid or model == session.character or session.held[model] or model:GetAttribute("Pinned") or model:FindFirstChildOfClass("ForceField") then
		return
	end
	session.casting = true
	task.delay(5, function()
		session.casting = false
	end)
	local long = 46
	local needle = make("Part", nil, {
		Name = "SkyNeedle", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Size = Vector3.new(0.5, long, 0.5),
		Color = Color3.fromRGB(96, 92, 98), Material = Enum.Material.Metal,
	})
	make("SpecialMesh", needle, { MeshType = Enum.MeshType.FileMesh, MeshId = "rbxassetid://1033714", Scale = Vector3.new(0.65, long / 0.75, 0.65) })
	-- остриё в точке tip, игла смотрит вдоль way
	local function point(tip, way)
		local right = way:Cross(Vector3.zAxis)
		right = if right.Magnitude > 0.05 then right.Unit else Vector3.xAxis
		return CFrame.fromMatrix(tip - way * long / 2, right, way)
	end
	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	flat = if flat.Magnitude > 0.1 then flat.Unit else -Vector3.zAxis
	local way = (flat * 0.3 - Vector3.yAxis).Unit -- летит вниз и вперёд, то есть приходит из-за спины
	needle.CFrame = point(head.Position - way * 130, way)
	api.add(needle, workspace)
	-- Падает за полсекунды и следит за головой, если жертва бежит
	local start = os.clock()
	while os.clock() - start < 0.5 and head:IsDescendantOf(workspace) do
		local share = (os.clock() - start) / 0.5
		needle.CFrame = point(head.Position - way * 130 * (1 - share * share), way)
		RunService.Heartbeat:Wait()
	end
	if not alive(model) then
		needle:Destroy()
		return
	end
	model:SetAttribute("Pinned", true)
	humanoid.BreakJointsOnDeath = false
	humanoid.PlatformStand, humanoid.AutoRotate = true, false
	root.Anchored = true
	say(head, fx() and fx().splat(), 2.5)
	if fx() then
		fx().bleed(head, 120)
	end
	-- Место на земле перед жертвой: туда ложится голова
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { model, needle }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(head.Position + flat * 2.5, Vector3.new(0, -60, 0), params)
	local floor = if hit then hit.Position else root.Position - Vector3.new(0, 3, 0)
	local up = if hit then hit.Normal else Vector3.yAxis
	local offset = root.CFrame:ToObjectSpace(head.CFrame)
	local ahead = (flat - up * flat:Dot(up)).Unit
	-- Лежит лицом вниз: верх тела (голова) смотрит вперёд, лицо - в землю
	local lying = CFrame.fromMatrix(Vector3.zero, ahead:Cross(up), ahead, up)
	local from, goal = root.CFrame, CFrame.new(floor + up * 0.75) * lying * CFrame.new(-offset.Position)
	if target then
		target:SetAttribute("PinnedAt", floor + up * 0.75) -- камера жертвы отъезжает: src/client/Pinned
	end
	start = os.clock()
	local finalWay = (ahead * 0.12 - up).Unit
	while os.clock() - start < 0.32 and root:IsDescendantOf(workspace) do
		local share = math.min((os.clock() - start) / 0.32, 1) ^ 2
		root.CFrame = from:Lerp(goal, share)
		local lean = way:Lerp(finalWay, share).Unit
		needle.CFrame = point((root.CFrame * offset).Position + lean * 2.5, lean)
		RunService.Heartbeat:Wait()
	end
	if root:IsDescendantOf(workspace) then
		root.CFrame = goal
	end
	needle.CFrame = point(floor - up * 1.8, finalWay)
	say(needle, "rbxassetid://365001429", 1.5)
	if fx() then
		fx().bleed(head, 90)
	end
	local pool = make("Part", workspace, {
		Name = "PinBlood", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Glass, Color = Color3.fromRGB(85, 4, 8), Anchored = true,
		CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = Vector3.new(0.12, 0.5, 0.5),
		CFrame = CFrame.lookAlong(floor + up * 0.05, up) * CFrame.Angles(0, math.pi / 2, 0),
	})
	TweenService:Create(pool, TweenInfo.new(2.5, Enum.EasingStyle.Quad), { Size = Vector3.new(0.12, 8, 8) }):Play()
	Debris:AddItem(pool, 12)
	if target then
		api.camera(target, { Shake = 3 })
	end
	task.wait(1.7)
	if humanoid.Parent then
		humanoid.Health = 0
	end
	task.wait(1.6)
	if needle.Parent then -- уходит обратно вверх
		TweenService:Create(needle, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = needle.CFrame - finalWay * 130 }):Play()
		Debris:AddItem(needle, 0.8)
	end
end
api.onInput(function(player, kind, value)
	if not now or player ~= now.player or kind ~= "button" then
		return
	end
	if value == "HeadDrop" and not now.biting then
		say(now.skull, fx() and fx().growl(), 1.4)
		dropAll(true)
	elseif value == "HeadBite" then
		bite()
	elseif value == "HeadFar" then
		list(not now.gui.Targets.Visible)
	else
		local id = tonumber(value:match("^HeadPick_(%d+)$"))
		if id then
			list(false)
			far(id)
		end
	end
end)

local function finish()
	if now then
		dropAll()
		for _, item in now.motors do
			item:Destroy()
		end
		now.gui:Destroy()
		now.model:Destroy()
		local humanoid = now.character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
		now = nil
	end
end
local function start(player)
	finish()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	-- Летает: гравитации нет, скорость задаёт устройство владельца
	humanoid.PlatformStand = true
	character:PivotTo(character:GetPivot() + Vector3.new(0, 7, 0))
	local grip = make("Attachment", root, { Name = "HeadFlyGrip" })
	local motors = {
		grip,
		make("LinearVelocity", root, { Name = "HeadFly", Attachment0 = grip, MaxForce = math.huge, VectorVelocity = Vector3.zero, RelativeTo = Enum.ActuatorRelativeTo.World }),
		make("AlignOrientation", root, { Name = "HeadLevel", Attachment0 = grip, Mode = Enum.OrientationAlignmentMode.OneAttachment, MaxTorque = math.huge, Responsiveness = 40, CFrame = CFrame.identity }),
	}
	local model = Instance.new("Model")
	model.Name = "VrHead"
	model:SetAttribute("Hinge", HINGE * SIZE)
	model:SetAttribute("Size", SIZE)
	model:SetAttribute("MonsterPart", true) -- monster.luau уберёт вместе с превращением
	local function piece(item, name, at)
		item.Name, item.CFrame, item.Anchored = name, at, false
		item.CanCollide, item.CanTouch, item.CanQuery, item.RootPriority = false, false, false, 127
		item.Parent = model
		return item
	end
	local skull = piece(parts.Skull:Clone(), "Skull", root.CFrame)
	local jaw = piece(parts.Jaw:Clone(), "Jaw", root.CFrame)
	local light = Instance.new("PointLight") -- в темноте лицо видно
	light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 226, 205), 16, 1.1
	light:SetAttribute("MonsterPart", true)
	local front = Instance.new("Attachment")
	front.Name, front.Position, front.Parent = "Front", Vector3.new(0, 0, -10), skull
	light.Parent = front
	local needles = {}
	for side, x in { R = 7, L = -7 } do
		local needle = Instance.new("Part")
		needle.Size, needle.Color, needle.Material = Vector3.new(0.4, LENGTH, 0.4), Color3.fromRGB(96, 92, 98), Enum.Material.Metal
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType, mesh.MeshId, mesh.Scale = Enum.MeshType.FileMesh, "rbxassetid://1033714", Vector3.new(0.42, LENGTH / 0.75, 0.42)
		mesh.Parent = needle
		needles[side] = piece(needle, "Needle" .. side, root.CFrame * CFrame.new(x, 0, -8) * CFrame.Angles(-math.pi / 2, 0, 0))
	end
	model.Parent = character
	now = { player = player, character = character, model = model, skull = skull, jaw = jaw, needles = needles, motors = motors, held = {}, gui = panel(player) }
	for _, item in { skull, jaw, needles.R, needles.L } do
		own(item)
	end
	-- Владение могло сброситься (игрок сворачивал игру): возвращаем
	local session = now
	task.spawn(function()
		while now == session and model:IsDescendantOf(workspace) do
			for _, item in { skull, jaw, needles.R, needles.L } do
				if item:IsDescendantOf(workspace) and item:GetNetworkOwner() ~= player then
					own(item)
				end
			end
			task.wait(1)
		end
		if now == session then
			finish()
		end
	end)
end

api.eachPlayer(function(player)
	local function check()
		if player:GetAttribute("MonsterKind") == "head" then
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
return "Голова VR готова"
