-- Плотный тёмный туман с кнопкой включения у владельца игры (действует на всех).
-- Atmosphere не подходит: ночью она чернеет, а FogEnd при ней не действует.
local api = ...
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local COLOR = Color3.fromRGB(38, 41, 49)
local before = { FogStart = Lighting.FogStart, FogEnd = Lighting.FogEnd, FogColor = Lighting.FogColor }

local enabled = false
local undo: { () -> () } = {} -- что снять при выключении
local function keep(item, parent)
	item.Parent = parent
	table.insert(undo, function()
		item:Destroy()
	end)
end

local function cloud(name, size, puff, opacity, rate)
	local item = Instance.new("Part")
	item.Name = name
	item.Size = size
	item.Transparency = 1
	item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
	item.Massless = true
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(COLOR)
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new(puff, puff * 1.5)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 1 - opacity),
		NumberSequenceKeypoint.new(0.8, 1 - opacity), NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(6, 9)
	emitter.Rate = rate
	emitter.Speed = NumberRange.new(0.5, 2)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-8, 8)
	emitter.Parent = item
	return item
end

local function mist(character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or not enabled or character:FindFirstChild("Mist") then
		return
	end
	local near = cloud("Mist", Vector3.new(70, 14, 70), 16, 0.3, 40)
	near.CFrame = root.CFrame * CFrame.new(0, 3, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, near
	weld.Parent = near
	keep(near, character)
	-- Густой слой на высоте 25-55; если игрок выше, облако поднимается вместе с ним.
	local high = cloud("HighMist", Vector3.new(90, 30, 90), 26, 0.55, 45)
	high.Anchored = true
	high.Position = Vector3.new(root.Position.X, 40, root.Position.Z)
	keep(high, workspace)
	task.spawn(function()
		while high.Parent and root.Parent and character.Parent do
			high.Position = Vector3.new(root.Position.X, math.max(40, root.Position.Y), root.Position.Z)
			task.wait(0.2)
		end
		high:Destroy()
	end)
end

local function turnOff()
	enabled = false
	for index = #undo, 1, -1 do
		undo[index]()
	end
	table.clear(undo)
	for name, value in before do
		Lighting[name] = value
	end
end

local function turnOn()
	enabled = true
	for _, item in Lighting:GetChildren() do
		if item:IsA("Atmosphere") or item:IsA("Sky") then
			item.Parent = nil
			table.insert(undo, function()
				item.Parent = Lighting
			end)
		end
	end
	local sky = Instance.new("Sky")
	sky.StarCount = 0
	sky.CelestialBodiesShown = false
	keep(sky, Lighting)
	Lighting.FogColor = COLOR
	Lighting.FogStart = 0
	Lighting.FogEnd = 32
	-- Обычный туман не закрывает небо, зато далёкая деталь полностью становится его цвета:
	-- коробка вокруг карты выглядит сплошной пеленой.
	local shell = Instance.new("Model")
	shell.Name = "FogShell"
	local function side(size, position)
		local item = Instance.new("Part")
		item.Anchored = true
		item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow = false, false, false, false
		item.Size = size
		item.Position = position
		item.Color = COLOR
		item.Material = Enum.Material.SmoothPlastic
		item.Parent = shell
	end
	side(Vector3.new(2048, 4, 2048), Vector3.new(0, 600, 0))
	for _, sign in { -1, 1 } do
		side(Vector3.new(4, 640, 2048), Vector3.new(1022 * sign, 290, 0))
		side(Vector3.new(2048, 640, 4), Vector3.new(0, 290, 1022 * sign))
	end
	keep(shell, workspace)
	for _, player in Players:GetPlayers() do
		if player.Character then
			task.spawn(mist, player.Character)
		end
	end
end
api.onStop(turnOff)

local function refresh(button)
	button.Text = if enabled then "Туман: ВКЛ" else "Туман: ВЫКЛ"
end

local button
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, mist)
	if player.UserId ~= game.CreatorId then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "FogPanel"
	gui.ResetOnSpawn = false
	button = Instance.new("TextButton")
	button.Name = "FogToggle"
	button.Font = Enum.Font.GothamBold
	button.TextSize = 12
	button.BackgroundColor3 = Color3.fromHex("#6B6E75")
	button.BackgroundTransparency = 0.5
	button.TextColor3 = Color3.new(1, 1, 1)
	button.AnchorPoint = Vector2.new(0, 0.5)
	button.Position = UDim2.new(0, 12, 0.4, 0)
	button.Size = UDim2.fromOffset(92, 28)
	button:SetAttribute("Live", true)
	Instance.new("UICorner").Parent = button
	refresh(button)
	button.Parent = gui
	api.add(gui, player:WaitForChild("PlayerGui"))
end)

local lastPress = 0
local function toggle()
	if enabled then
		turnOff()
	else
		turnOn()
	end
	if button then
		refresh(button)
	end
end
api.onInput(function(player, kind, value)
	if player.UserId == game.CreatorId and kind == "button" and value == "FogToggle" and os.clock() - lastPress > 0.4 then
		lastPress = os.clock()
		toggle()
	end
end)
toggle()
-- Проверка: выключение и повторное включение
toggle()
local cleared = Lighting.FogEnd == before.FogEnd and workspace:FindFirstChild("FogShell") == nil
toggle()
return `Туман темнее, включён: {enabled}, выключение работает: {cleared}`
