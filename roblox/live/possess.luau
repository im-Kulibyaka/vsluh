-- Вселение, только у владельца игры: в меню выбирается игрок, владелец управляет его персонажем, а кнопка «ВЗОРВАТЬ»
-- разрывает его изнутри, и на этом месте появляется Locust. Управление и камера: src/client/Possess.
-- Своё тело всё это время невидимо стоит высоко над картой. Превращает monster.luau по атрибуту Become.
local api = ...
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local TEXT, DARK = Color3.fromHex("#F0F1F4"), Color3.fromHex("#282A2F")
local AWAY = CFrame.new(0, 900, 0)
local BANG, TEARS = 365001429, { 138367509087203, 122400661694721, 96089362902673, 100897179439880 }
local SCREAMS = { 9116454870, 9116454942, 9116454961, 9116455473, 9116455235 } -- Male Screams In Pain, ProSoundEffects
local SPLASH = { 9119229504, 88105098975797 }
local TweenService = game:GetService("TweenService")
local owner, gui, card, now

local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function button(parent, name, properties, radius)
	properties.Name, properties.Font, properties.TextColor3 = name, Enum.Font.GothamBold, TEXT
	local item = make("TextButton", nil, properties)
	item:SetAttribute("Live", true)
	make("UICorner", item, { CornerRadius = radius })
	item.Parent = parent
	return item
end

local function alive(model)
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 and model:IsDescendantOf(workspace) then
		return humanoid, root
	end
	return nil, nil
end

local function refresh()
	if gui then
		gui.Explode.Visible, gui.Leave.Visible, gui.Status.Visible = now ~= nil, now ~= nil, now ~= nil
		gui.Status.Text = if now then `Вы управляете: {now.name}` else ""
		card.Visible = owner:GetAttribute("PossessMenu") == true
	end
end
local function list()
	if not card then
		return
	end
	for _, item in card:GetChildren() do
		if item:IsA("TextButton") then
			item:Destroy()
		end
	end
	local function row(id, text, order)
		button(card, `Possess_{id}`, {
			Text = text, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 34),
			BackgroundColor3 = DARK, BackgroundTransparency = 0.5,
		}, UDim.new(0, 9))
	end
	for index, player in Players:GetPlayers() do
		if player ~= owner then
			row(player.UserId, player.DisplayName, index)
		end
	end
	if workspace:FindFirstChild("Мишень") then
		row(0, "Мишень (проба)", 100)
	end
end

-- Вернуть владельца в его тело на место place
local function finish(place)
	local session = now
	if not session then
		return
	end
	now = nil
	session.holder:Destroy()
	local victim, root = session.model, session.root
	victim:SetAttribute("Possessed", nil)
	if root:IsDescendantOf(workspace) and not root.Anchored then
		if session.player and session.player.Parent then
			root:SetNetworkOwner(session.player)
		else
			root:SetNetworkOwnershipAuto()
		end
	end
	local character, own = session.character, session.character:FindFirstChild("HumanoidRootPart")
	if own and owner.Character == character then
		character:PivotTo(place or session.back)
		own.AssemblyLinearVelocity = Vector3.zero
		own.Anchored = false
		character:SetAttribute("Invisible", nil)
	end
	refresh()
end

local function groundUnder(root, model, stand)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { model }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -60, 0), params)
	local at = if hit then hit.Position + Vector3.new(0, stand + 0.3, 0) else root.Position
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	return CFrame.lookAlong(at, if look.Magnitude > 0.1 then look.Unit else -Vector3.zAxis)
end

local starting = false
local function possess(id)
	if now or starting then
		return
	end
	local target = Players:GetPlayerByUserId(id)
	local model = if id == 0 then nil else target and target.Character
	if id == 0 then -- для пробы ближайшая мишень
		local mine, best = owner.Character and owner.Character:GetPivot().Position or Vector3.zero, math.huge
		for _, item in workspace:GetChildren() do
			local _, root = alive(item)
			if item.Name == "Мишень" and root and (root.Position - mine).Magnitude < best then
				model, best = item, (root.Position - mine).Magnitude
			end
		end
	end
	if not alive(model) or model:GetAttribute("Possessed") then
		return
	end
	starting = true
	if owner:GetAttribute("IsMonster") then
		owner:SetAttribute("Become", "human")
		local limit = os.clock() + 6
		while owner:GetAttribute("IsMonster") and os.clock() < limit do
			task.wait(0.1)
		end
		task.wait(0.5)
	end
	starting = false
	local humanoid, root = alive(model)
	local mine, own = alive(owner.Character)
	if not humanoid or not mine or owner:GetAttribute("IsMonster") or root.Anchored then
		return
	end
	mine:UnequipTools()
	local character = owner.Character
	local session = { model = model, root = root, player = target, character = character, back = character:GetPivot(), name = if target then target.DisplayName else "Мишень" }
	character:SetAttribute("Invisible", true)
	own.Anchored = true
	character:PivotTo(AWAY)
	model:SetAttribute("Possessed", true)
	humanoid.Sit = false
	root:SetNetworkOwner(owner)
	session.holder = Instance.new("ObjectValue")
	session.holder.Name, session.holder.Value = "PossessTarget", model
	session.holder.Parent = owner
	now = session
	owner:SetAttribute("PossessMenu", false)
	refresh()
	task.spawn(function() -- цель погибла, вышла или возродилась
		while now == session do
			if not alive(model) or owner.Character ~= character then
				finish(if root:IsDescendantOf(workspace) then groundUnder(root, model, 3) else nil)
			end
			task.wait(0.15)
		end
	end)
end

local function emit(at, color, size, count, speed)
	local spray = make("ParticleEmitter", at, {
		Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(color), LightInfluence = 0.4,
		Size = NumberSequence.new(size, size * 0.3), Transparency = NumberSequence.new(0.05, 1), Lifetime = NumberRange.new(0.6, 1.5),
		Speed = NumberRange.new(speed * 0.4, speed), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -60, 0), Rate = 0,
	})
	task.delay(0.1, function() -- частицы, выпущенные в кадр создания, до устройств не доходят
		spray:Emit(count)
	end)
end

-- Вспышка изнутри, красная волна и лужи крови вокруг
local function gore(center, model)
	local flash = make("Part", workspace, {
		Name = "PossessWave", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Color3.fromRGB(150, 10, 14), Transparency = 0.35,
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = Vector3.one * 2, Position = center,
	})
	local light = make("PointLight", flash, { Color = Color3.fromRGB(255, 40, 30), Range = 45, Brightness = 9 })
	local info = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(flash, info, { Size = Vector3.one * 24, Transparency = 1 }):Play()
	TweenService:Create(light, info, { Brightness = 0 }):Play()
	Debris:AddItem(flash, 1)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { model }
	params.RespectCanCollide = true
	for index = 1, 8 do
		local far = if index == 1 then 0 else math.random(3, 13)
		local turn = math.random() * 2 * math.pi
		local hit = workspace:Raycast(center + Vector3.new(math.cos(turn) * far, 3, math.sin(turn) * far), Vector3.new(0, -25, 0), params)
		if hit then
			local wide = if index == 1 then 9 else math.random(20, 50) / 10
			local pool = make("Part", workspace, {
				Name = "PossessBlood", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Glass, Color = Color3.fromRGB(85, 4, 8), Reflectance = 0.05,
				Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = Vector3.new(0.12, 0.5, 0.5),
				CFrame = CFrame.lookAlong(hit.Position + hit.Normal * 0.05, hit.Normal) * CFrame.Angles(0, math.pi / 2, 0),
			})
			TweenService:Create(pool, TweenInfo.new(0.7 + math.random() * 0.5, Enum.EasingStyle.Quad), { Size = Vector3.new(0.12, wide, wide) }):Play()
			task.delay(9, function()
				TweenService:Create(pool, TweenInfo.new(3), { Transparency = 1 }):Play()
			end)
			Debris:AddItem(pool, 12.5)
		end
	end
end

local function explode()
	local session = now
	local humanoid = session and alive(session.model)
	if not humanoid then
		return
	end
	local model, root = session.model, session.root
	local own = session.character:FindFirstChildOfClass("Humanoid")
	local ownRoot = session.character:FindFirstChild("HumanoidRootPart")
	local place = groundUnder(root, model, if own and ownRoot then own.HipHeight + ownRoot.Size.Y / 2 else 3)
	local center = root.Position
	finish(place)
	local spot = make("Part", workspace, {
		Name = "PossessBurst", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one, Position = center,
	})
	Debris:AddItem(spot, 5)
	emit(spot, Color3.fromRGB(130, 6, 10), 1.1, 160, 60)
	emit(spot, Color3.fromRGB(110, 5, 9), 2.4, 90, 42)
	emit(spot, Color3.fromRGB(60, 2, 6), 6, 45, 20)
	gore(center, model)
	make("Sound", spot, {
		SoundId = `rbxassetid://{SCREAMS[math.random(#SCREAMS)]}`, Volume = 4, RollOffMaxDistance = 350, RollOffMinDistance = 25,
		PlaybackSpeed = 0.92 + math.random() * 0.16,
	}):Play()
	for _, id in { BANG, SPLASH[math.random(#SPLASH)], TEARS[math.random(#TEARS)], TEARS[math.random(#TEARS)] } do
		make("Sound", spot, { SoundId = `rbxassetid://{id}`, Volume = 2.5, RollOffMaxDistance = 250 }):Play()
	end
	humanoid.Health = 0
	for _, item in model:GetDescendants() do
		if item:IsA("Motor6D") or item:IsA("AnimationConstraint") or item:IsA("BallSocketConstraint") then
			item:Destroy()
		end
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and not part.Anchored then
			if part:CanSetNetworkOwnership() then
				part:SetNetworkOwner(nil)
			end
			local way = Vector3.new(math.random() - 0.5, math.random() * 0.8 + 0.3, math.random() - 0.5).Unit
			if part.Transparency < 1 then -- за кусками тянется кровь
				local trail = make("ParticleEmitter", part, {
					Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(Color3.fromRGB(115, 5, 9)), LightInfluence = 0.4,
					Size = NumberSequence.new(0.9, 0.2), Transparency = NumberSequence.new(0.1, 1), Lifetime = NumberRange.new(0.4, 0.8),
					Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -30, 0), Rate = 35,
				})
				task.delay(1.6, function()
					trail.Enabled = false
				end)
			end
			part.AssemblyLinearVelocity = way * math.random(45, 85)
			part.AssemblyAngularVelocity = Vector3.new(math.random(-25, 25), math.random(-25, 25), math.random(-25, 25))
		end
	end
	for _, other in Players:GetPlayers() do
		local near = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if other == owner or near and (near.Position - center).Magnitude < 90 then
			api.camera(other, { Shake = 3 })
		end
	end
	owner:SetAttribute("Become", "locust")
end

api.eachPlayer(function(player)
	if player.UserId ~= game.CreatorId then
		return
	end
	owner = player
	player:SetAttribute("PossessMenu", false)
	gui = make("ScreenGui", nil, { Name = "PossessPanel", ResetOnSpawn = false })
	card = make("Frame", gui, {
		Name = "Card", Position = UDim2.fromOffset(292, 12), Size = UDim2.fromOffset(170, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromHex("#5E6169"), BackgroundTransparency = 0.45, Visible = false,
	})
	make("UIScale", card, { Scale = 0.78 })
	make("UICorner", card, { CornerRadius = UDim.new(0, 14) })
	local gap = UDim.new(0, 8)
	make("UIPadding", card, { PaddingLeft = gap, PaddingRight = gap, PaddingTop = gap, PaddingBottom = gap })
	make("UIListLayout", card, { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
	make("TextLabel", card, {
		Name = "Title", Text = "В КОГО ВСЕЛИТЬСЯ", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromHex("#D3D5DB"),
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 0,
	})
	local function round(name, text, position, size, textSize)
		local item = button(gui, name, {
			Text = text, TextSize = textSize, AnchorPoint = Vector2.new(1, 1), Position = position, Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = Color3.fromHex("#6B6E75"), BackgroundTransparency = 0.5, Visible = false,
		}, UDim.new(1, 0))
		make("UIStroke", item, { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Color3.fromHex("#C9CBD1"), Thickness = 2, Transparency = 0.6 })
	end
	round("Explode", "ВЗОРВАТЬ", UDim2.new(1, -104, 1, -62), 74, 11)
	round("Leave", "ВЫЙТИ", UDim2.new(1, -186, 1, -62), 60, 11)
	make("TextLabel", gui, {
		Name = "Status", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(230, 24), Visible = false,
		BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = TEXT,
	})
	api.add(gui, player:WaitForChild("PlayerGui"))
	refresh()
end)
api.connect(Players.PlayerAdded, function()
	list()
end)
api.connect(Players.PlayerRemoving, function(player)
	if player == owner then
		if now then
			now.model:SetAttribute("Possessed", nil)
			if now.root:IsDescendantOf(workspace) and now.player and now.player.Parent then
				now.root:SetNetworkOwner(now.player)
			end
		end
		owner, gui, card, now = nil, nil, nil, nil
	else
		task.defer(list)
	end
end)
api.onInput(function(player, kind, value)
	if player ~= owner or kind ~= "button" then
		return
	end
	local id = value:match("^Possess_(%d+)$")
	if id then
		possess(tonumber(id))
	elseif value == "PossessToggle" and not now then
		list()
		owner:SetAttribute("PossessMenu", not owner:GetAttribute("PossessMenu"))
		refresh()
	elseif value == "Explode" then
		explode()
	elseif value == "Leave" and now then
		finish(groundUnder(now.root, now.model, 3) * CFrame.new(4, 0, 4))
	end
end)
api.onStop(function()
	finish()
end)
return "Вселение готово"
