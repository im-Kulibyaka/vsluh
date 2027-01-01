-- Меню владельца «Пещера»: вывести всех, кроме себя, наружу, унести их далеко от неё и закрыть вход каменными плитами, которые поднимаются из пола.
-- Закрыта ли пещера, видно в атрибуте workspace.CaveClosed: пока закрыта, cave.luau ставит появившихся снаружи.
-- Закрытое состояние запоминается и переходит на новые серверы.
local api = ...
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Land = require(game:GetService("ReplicatedStorage"):WaitForChild("Land", 5))
local TEXT, DARK, LIGHT = Color3.fromHex("#F0F1F4"), Color3.fromHex("#282A2F"), Color3.fromHex("#DEE0E5")

local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function round(parent, radius)
	make("UICorner", parent, { CornerRadius = UDim.new(0, radius) })
end
local function button(parent, name, properties)
	local item = make("TextButton", nil, { Name = name, Font = Enum.Font.GothamBold, TextColor3 = TEXT, TextSize = 11, BackgroundColor3 = DARK, BackgroundTransparency = 0.5 })
	for key, value in properties do
		item[key] = value
	end
	item:SetAttribute("Live", true)
	round(item, 8)
	item.Parent = parent
	return item
end
-- Серая карточка с заголовком, крестиком и строкой состояния; перетаскивает её src/client/Drag
local function window(name, title, size)
	local gui = make("ScreenGui", nil, { Name = name, ResetOnSpawn = false, DisplayOrder = 5 })
	local card = make("Frame", gui, {
		Name = "Card", Position = UDim2.fromOffset(292, 8), Size = size, BackgroundColor3 = Color3.fromHex("#5E6169"), BackgroundTransparency = 0.25, Active = true, Visible = false,
	})
	card:SetAttribute("Drag", "-")
	round(card, 14)
	make("UIStroke", card, { Color = Color3.fromHex("#D6D8DE"), Transparency = 0.65 })
	make("TextLabel", card, {
		Text = title, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = TEXT, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(12, 4), Size = UDim2.fromOffset(120, 26),
	})
	make("TextLabel", card, {
		Name = "Status", Text = "", Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = LIGHT, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(134, 4), Size = UDim2.new(1, -176, 0, 26),
	})
	button(card, name .. "Close", { Text = "×", TextSize = 18, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), Size = UDim2.fromOffset(30, 26) })
	return gui, card
end
local function panel(owner, card, name, toggle)
	local function show()
		card.Visible = owner:GetAttribute("Panel") == name and owner:GetAttribute("MenuOpen") == true
	end
	api.connect(owner:GetAttributeChangedSignal("Panel"), show)
	api.connect(owner:GetAttributeChangedSignal("MenuOpen"), show)
	api.onInput(function(player, kind, value)
		if player == owner and kind == "button" and (value == toggle or value == card.Parent.Name .. "Close") then
			local open = value == toggle and owner:GetAttribute("Panel") ~= name
			owner:SetAttribute("Panel", if open then name else nil)
			if open then
				owner:SetAttribute("PossessMenu", false)
			end
		end
	end)
	show()
end


-- Вход: ход шириной около 26 и высотой около 20, выходит в сторону -Z
local FLOOR, DOOR = 10, -66
local TALL, SUNK, SECONDS = 30, 34, 1.8
local gate = Instance.new("Model")
gate.Name = "CaveGate"
local dice, slabs = Random.new(5), {}
local SHADES = { Color3.fromRGB(88, 84, 82), Color3.fromRGB(66, 67, 74), Color3.fromRGB(76, 72, 70) }
for index = -2, 2 do
	local slab = Instance.new("Part")
	slab.Name, slab.Anchored, slab.Locked = "Slab", true, true
	slab.Size, slab.Color, slab.Material = Vector3.new(9, TALL, 5), SHADES[index % 3 + 1], Enum.Material.Slate
	slab.TopSurface, slab.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	local up = CFrame.new(index * 7, FLOOR - 4 + TALL / 2, DOOR + dice:NextNumber(-0.7, 0.7)) * CFrame.Angles(0, math.rad(dice:NextNumber(-5, 5)), 0)
	slab.CFrame = up - Vector3.new(0, SUNK, 0)
	slab.Parent = gate
	table.insert(slabs, { part = slab, up = up })
end
gate.Parent = workspace
api.add(gate)
local rumble = Instance.new("Sound")
rumble.SoundId, rumble.Volume, rumble.PlaybackSpeed, rumble.RollOffMaxDistance = "rbxassetid://365001429", 1.5, 0.6, 250
rumble.Parent = slabs[3].part

local function body(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 then
		return character, root, humanoid
	end
	return nil
end
local function inside(player)
	local _, root = body(player)
	if not root then
		return false
	end
	local at = root.Position
	return at.Z > -92 and at.Y > FLOOR - 7 and at.Y < FLOOR + 45 and at.X ^ 2 + at.Z ^ 2 < 100 ^ 2 and Land.hollow(at.X, math.max(at.Y, FLOOR + 2), at.Z) < 4
end
local function count()
	local number = 0
	for _, player in Players:GetPlayers() do
		number += if inside(player) then 1 else 0
	end
	return number
end

local ground = RaycastParams.new()
ground.FilterType, ground.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain }
local spot = 0
local function lead(player, center) -- поставить снаружи, спиной ко входу, или вокруг center; каждому своё место
	local character, root, humanoid = body(player)
	if not character then
		return false
	end
	if humanoid.Sit then
		humanoid.Sit = false
		task.wait(0.1)
	end
	spot += 1
	local x, z = (spot % 5 - 2) * 8, -112 - (spot // 5 % 3) * 9
	if center then
		x, z = center.X + x, center.Z + (spot // 5 % 3 - 1) * 9
	end
	if Land.rooms and Land.rooms() then -- середина клетки: там никогда нет стены
		if shared.ReadySpot then -- готовая карта: ближайшее место внутри
			x, z = shared.ReadySpot(x, z)
		else
			x, z = math.round(x / 26) * 26 + math.random(-4, 4), math.round(z / 26) * 26 + math.random(-4, 4)
		end
	end
	local hit = workspace:Raycast(Vector3.new(x, 420, z), Vector3.new(0, -520, 0), ground)
	local y = (if hit then hit.Position.Y elseif Land.fields and Land.fields() then Land.height(x, z) + 2 else FLOOR) + humanoid.HipHeight + root.Size.Y / 2 + 0.5
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(CFrame.lookAlong(Vector3.new(x, y, z), -Vector3.zAxis))
	return true
end
local function empty()
	local number = 0
	for _, player in Players:GetPlayers() do
		if player.UserId ~= game.CreatorId and inside(player) and lead(player) then -- владелец остаётся
			number += 1
		end
	end
	return number
end

-- Всех, кроме владельца, вместе в случайное место далеко от пещеры, но не у самого края карты
local FAR, SPREAD = 1300, 450
local function away()
	local center, number = nil, 0
	for _ = 1, 40 do -- на суше и не на горе
		local angle, far = math.random() * 2 * math.pi, FAR + math.random() * SPREAD
		center = Vector3.new(math.cos(angle) * far, 0, math.sin(angle) * far)
		local high = Land.height(center.X, center.Z)
		if high > Land.WATER + 3 and high < 90 then
			break
		end
	end
	for _, player in Players:GetPlayers() do
		number += if player.UserId ~= game.CreatorId and lead(player, center) then 1 else 0
	end
	return number
end

local memory = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local function set(closed)
	if closed == (workspace:GetAttribute("CaveClosed") == true) then
		return
	end
	workspace:SetAttribute("CaveClosed", closed or nil)
	for _, player in Players:GetPlayers() do
		local _, root = body(player)
		if root and (root.Position - Vector3.new(0, FLOOR, DOOR)).Magnitude < 130 then
			api.camera(player, { Shake = 1.2 })
		end
		if closed and root and math.abs(root.Position.Z - DOOR) < 7 and inside(player) then
			-- Стоял прямо в проёме, плиты бы его зажали: владельца сдвигаем внутрь, остальных выводим
			if player.UserId == game.CreatorId then
				player.Character:PivotTo(player.Character:GetPivot() + Vector3.new(0, 1, DOOR + 14 - root.Position.Z))
			else
				lead(player)
			end
		end
	end
	rumble:Play()
	for index, slab in slabs do
		local info = TweenInfo.new(SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, 0, false, (index % 3) * 0.2)
		TweenService:Create(slab.part, info, { CFrame = if closed then slab.up else slab.up - Vector3.new(0, SUNK, 0) }):Play()
	end
end
api.onStop(function()
	workspace:SetAttribute("CaveClosed", nil)
end)

api.eachPlayer(function(owner)
	if owner.UserId ~= game.CreatorId then
		return
	end
	local gui, card = window("Cave", "ПЕЩЕРА", UDim2.fromOffset(250, 182))
	local function line(name, text, order)
		return button(card, name, { Text = text, TextSize = 12, Position = UDim2.fromOffset(8, 34 + order * 36), Size = UDim2.new(1, -16, 0, 32) })
	end
	line("CaveOut", "ВЫВЕСТИ ВСЕХ, КРОМЕ МЕНЯ", 0)
	line("CaveFar", "ВСЕХ, КРОМЕ МЕНЯ, ДАЛЕКО", 1)
	local door = line("CaveDoor", "", 2)
	local both = line("CaveOutShut", "ВЫВЕСТИ ИХ И ЗАКРЫТЬ", 3)
	local note, till = "", 0
	local function refresh()
		local closed = workspace:GetAttribute("CaveClosed") == true
		door.Text = if closed then "ОТКРЫТЬ ПЕЩЕРУ" else "ЗАКРЫТЬ ПЕЩЕРУ"
		door.BackgroundColor3, door.BackgroundTransparency, door.TextColor3 = if closed then LIGHT else DARK, if closed then 0.1 else 0.5, if closed then DARK else TEXT
		both.Visible = not closed
		card.Status.Text = if os.clock() < till then note else `Внутри: {count()}`
	end
	local function press(player, kind, value)
		if player ~= owner or kind ~= "button" then
			return
		end
		if value == "CaveOut" or value == "CaveOutShut" then
			note, till = `Выведено: {empty()}`, os.clock() + 3
			if value == "CaveOutShut" then
				set(true)
			end
		elseif value == "CaveFar" then
			note, till = `Унесено: {away()}`, os.clock() + 3
		elseif value == "CaveDoor" then
			set(workspace:GetAttribute("CaveClosed") ~= true)
		end
		refresh()
		if value == "CaveDoor" or value == "CaveOutShut" then
			local ok, problem = pcall(memory.SetAsync, memory, "caveClosed", workspace:GetAttribute("CaveClosed") == true)
			if not ok then
				warn("[Пещера] не запомнилось:", problem)
			end
		end
	end
	api.onInput(press)
	api.spawn(function()
		while owner.Parent do
			if card.Visible then
				refresh()
			end
			task.wait(0.5)
		end
	end)
	refresh()
	panel(owner, card, "cave", "CaveToggle")
	api.add(gui, owner:WaitForChild("PlayerGui"))
end)
api.spawn(function()
	local ok, closed = pcall(memory.GetAsync, memory, "caveClosed")
	if ok and closed then
		set(true)
		for _ = 1, 4 do -- кто успел появиться внутри, пока сервер запускался, того выводим
			if workspace:GetAttribute("CaveClosed") and workspace.DistributedGameTime < 60 then
				empty()
			end
			task.wait(2)
		end
	end
end)
return "Меню пещеры готово"
