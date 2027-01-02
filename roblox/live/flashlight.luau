-- Фонарик каждому игроку. Нажатие включает и выключает свет, после возрождения выдаётся снова.
-- В «Мглистом логе» у всех фонарь слабый и светит туда, куда смотрит камера: луч рисует src/client/Torch, а отсюда он берёт, включён ли фонарь
-- (SpotLight в Lens) и куда смотрят другие (атрибут игрока Gaze). Яркость там своя, ползунок LampBright её не меняет.
-- На других картах у игроков из LAMPS фонарь мощный, светит во все стороны, а пока он в руках, видно меню цвета и мощности.
local api = ...
local LAMPS = { NIKILS_112232 = true }
local COLORS = {
	{ "Белый", "#FFFFFF" }, { "Тёплый", "#FFD9A0" }, { "Красный", "#FF3B30" }, { "Оранжевый", "#FF8A1F" }, { "Жёлтый", "#FFE03A" },
	{ "Зелёный", "#3DFF6E" }, { "Голубой", "#3AE0FF" }, { "Синий", "#3A66FF" }, { "Фиолетовый", "#A24DFF" }, { "Розовый", "#FF5FC4" },
}
local lamps = {} -- игрок -> { color, power, tool, on, menu }: выбор помнится и на других серверах
local store = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local unsaved = {}

-- Яркость всех фонарей: ползунок LampBright владельца, 0..100 - это от 0 до 300%
local function boost()
	return (workspace:GetAttribute("LampBright") or 100 / 3) / 100 * 3
end
local function shine(player)
	local lamp = lamps[player]
	local tool = lamp.tool
	if tool and tool.Parent then
		local color = Color3.fromHex(COLORS[lamp.color][2])
		local light = tool.Lens.PointLight
		light.Color, light.Enabled = color, lamp.on
		light.Range = 24 + 36 * lamp.power / 100 -- 60 - предел Roblox
		light.Brightness = (0.6 + 7.4 * (lamp.power / 100) ^ 1.5) * boost()
		tool.Lens.Color = color
		tool.Lens.Material = if lamp.on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	if lamp.menu then
		lamp.menu.Enabled = tool ~= nil and tool.Parent ~= nil and tool.Parent == player.Character
		lamp.menu.Card.LampPower:SetAttribute("Value", lamp.power)
		for index in COLORS do
			lamp.menu.Card.Colors["LampColor" .. index].UIStroke.Transparency = if index == lamp.color then 0 else 1
		end
	end
end

local function menu(player)
	local TEXT, DARK, LIGHT = Color3.fromHex("#F0F1F4"), Color3.fromHex("#282A2F"), Color3.fromHex("#DEE0E5")
	local function make(class, parent, properties)
		local item = Instance.new(class)
		for name, value in properties do
			item[name] = value
		end
		item.Parent = parent
		return item
	end
	local function round(item, radius)
		make("UICorner", item, { CornerRadius = UDim.new(0, radius) })
		return item
	end
	local gui = make("ScreenGui", nil, { Name = "LampMenu", ResetOnSpawn = false, Enabled = false })
	local card = round(make("Frame", gui, {
		Name = "Card", Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(196, 148),
		BackgroundColor3 = Color3.fromHex("#5E6168"), BackgroundTransparency = 0.45,
	}), 14)
	make("UIStroke", card, { Color = Color3.fromHex("#D6D8DE"), Transparency = 0.65 })
	make("TextLabel", card, {
		Name = "Title", Text = "ФОНАРЬ", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromHex("#D3D5DB"), BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 6), Size = UDim2.fromOffset(120, 16), TextXAlignment = Enum.TextXAlignment.Left,
	})
	local colors = make("Frame", card, { Name = "Colors", Position = UDim2.fromOffset(10, 27), Size = UDim2.fromOffset(176, 66), BackgroundTransparency = 1 })
	make("UIGridLayout", colors, { CellSize = UDim2.fromOffset(30, 30), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	for index, info in COLORS do
		local swatch = round(make("TextButton", colors, {
			Name = "LampColor" .. index, Text = "", LayoutOrder = index, BackgroundColor3 = Color3.fromHex(info[2]), BackgroundTransparency = 0.1,
		}), 15)
		make("UIStroke", swatch, { Color = Color3.new(1, 1, 1), Thickness = 3, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		swatch:SetAttribute("Live", true)
	end
	local power = round(make("TextButton", card, {
		Name = "LampPower", Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(8, 96), Size = UDim2.fromOffset(180, 44),
		BackgroundColor3 = DARK, BackgroundTransparency = 0.5,
	}), 9)
	for name, side in { Title = Enum.TextXAlignment.Left, Amount = Enum.TextXAlignment.Right } do
		make("TextLabel", power, {
			Name = name, Text = if name == "Title" then "Мощность" else "", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = TEXT,
			BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -20, 0, 16), TextXAlignment = side,
		})
	end
	local bar = round(make("Frame", power, {
		Name = "Bar", Position = UDim2.new(0, 16, 1, -14), Size = UDim2.new(1, -32, 0, 6), BackgroundColor3 = DARK, BackgroundTransparency = 0.2,
	}), 3)
	round(make("Frame", bar, { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = LIGHT, BackgroundTransparency = 0.2 }), 3)
	round(make("Frame", bar, {
		Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = LIGHT,
	}), 8)
	power:SetAttribute("Value", lamps[player].power)
	power:SetAttribute("Slider", "LampPower") -- тянет src/client/Sliders
	return api.add(gui, player:WaitForChild("PlayerGui")) or gui
end
local function part(name, size, color, material)
	local item = Instance.new("Part")
	item.Name = name
	item.Size = size
	item.Color = Color3.fromHex(color)
	item.Material = material
	item.CanCollide = false
	item.Massless = true
	return item
end

-- Кисть при ходьбе качается, поэтому фонарь держится не за неё, а за корпус: место берём у руки (среднее), а
-- направление всегда прямо вперёд.
local function steady(tool)
	tool.Equipped:Connect(function()
		task.wait() -- рука берёт предмет чуть позже
		local character = tool.Parent
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
		local grip = hand and (hand:FindFirstChild("RightGrip") or hand:WaitForChild("RightGrip", 2))
		if not root or not grip or tool.Parent ~= character then
			return
		end
		local spot, count = Vector3.zero, 0
		for _ = 1, 9 do -- рука поднимается за треть секунды, потом усредняем
			task.wait(0.04)
			if not hand.Parent or tool.Parent ~= character then
				return
			end
			count += 1
			if count > 5 then
				spot += root.CFrame:PointToObjectSpace(tool.Handle.Position) / 4
			end
		end
		local hold = Instance.new("Weld")
		hold.Name, hold.Part0, hold.Part1, hold.C0 = "Steady", root, tool.Handle, CFrame.new(spot)
		grip.Enabled = false
		hold.Parent = tool.Handle
		tool.Unequipped:Once(function()
			hold:Destroy()
		end)
	end)
end

local function dim() -- карта со слабыми фонарями
	return workspace:GetAttribute("Map") == "valley"
end
local function give(player)
	local backpack = player:WaitForChild("Backpack", 10)
	if not backpack or backpack:FindFirstChild("Фонарик") then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name = "Фонарик"
	tool.ToolTip = "Нажмите, чтобы включить или выключить"
	tool.CanBeDropped = false
	local handle = part("Handle", Vector3.new(0.4, 0.4, 1.6), "#2B2D36", Enum.Material.Metal)
	handle.Parent = tool
	local lens = part("Lens", Vector3.new(0.6, 0.6, 0.3), "#FFF3C4", Enum.Material.Neon)
	lens.CFrame = handle.CFrame * CFrame.new(0, 0, -0.9)
	lens.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = handle, lens
	weld.Parent = handle
	steady(tool)
	local lamp = lamps[player]
	if lamp then
		lamp.tool = nil
	end
	if lamp and not dim() then
		local light = Instance.new("PointLight")
		light.Parent = lens
		lamp.tool = tool
		tool.Activated:Connect(function()
			lamp.on = not lamp.on
			shine(player)
		end)
		tool.AncestryChanged:Connect(function()
			task.defer(function()
				if lamps[player] then
					shine(player)
				end
			end)
		end)
		api.add(tool, backpack)
		shine(player)
		return
	end
	local beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Front
	beam.Range, beam.Angle, beam.Brightness = 60, 60, 8 * boost()
	beam.Color = Color3.fromHex("#FFF3C4")
	beam.Shadows = true
	beam.Parent = lens
	local glow = Instance.new("PointLight")
	glow.Range, glow.Brightness = 10, 0.8 * boost()
	glow.Color = beam.Color
	glow.Parent = lens
	if dim() then
		beam.Brightness, beam.Shadows, glow.Range, glow.Brightness = 0, false, 5, 0.25
		tool:SetAttribute("Weak", true)
	end
	tool.Activated:Connect(function()
		beam.Enabled = not beam.Enabled
		glow.Enabled = beam.Enabled
		lens.Material = if beam.Enabled then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end)
	api.add(tool, backpack)
end

api.eachPlayer(function(player)
	if LAMPS[player.Name] then
		local ok, last = pcall(store.GetAsync, store, "lamp" .. player.UserId)
		last = if ok and type(last) == "table" then last else {}
		lamps[player] = { color = if COLORS[last.color] then last.color else 1, power = math.clamp(tonumber(last.power) or 80, 0, 100), on = true }
		lamps[player].menu = menu(player)
	end
	api.connect(player.CharacterAdded, function()
		task.wait(0.5)
		give(player)
	end)
	if player.Character then
		give(player)
	end
end)
api.connect(game:GetService("Players").PlayerRemoving, function(player)
	lamps[player] = nil
end)
api.connect(workspace:GetAttributeChangedSignal("Map"), function() -- на новой карте фонарь другой
	for _, player in game:GetService("Players"):GetPlayers() do
		for _, place in { player:FindFirstChildOfClass("Backpack") or false, player.Character or false } do
			local tool = place and place:FindFirstChild("Фонарик")
			if tool and (tool:GetAttribute("Weak") == true) ~= dim() then
				tool:Destroy()
				task.spawn(give, player)
			end
		end
	end
end)
api.onInput(function(player, kind, _, way) -- куда смотрит камера игрока: остальным, чтобы видели его луч
	if kind == "gaze" and way and math.abs(way.Magnitude - 1) < 0.1 then
		player:SetAttribute("Gaze", way.Unit)
	end
end)
-- Насколько фонари рассеивают туман: ползунок LampClear владельца, 0 - никак, 50 - обычно, 100 - втрое (считает Senses)
workspace:SetAttribute("LampClear", 50)
local clearUnsaved, clearTouched = false, false
workspace:SetAttribute("LampBright", 100 / 3)
local brightUnsaved, brightTouched = false, false
api.connect(workspace:GetAttributeChangedSignal("LampBright"), function()
	for _, player in game:GetService("Players"):GetPlayers() do
		if lamps[player] then
			shine(player)
			continue
		end
		for _, place in { player:FindFirstChildOfClass("Backpack") or false, player.Character or false } do
			local tool = place and place:FindFirstChild("Фонарик")
			local beam = tool and tool:FindFirstChild("Lens") and tool.Lens:FindFirstChildOfClass("SpotLight")
			if beam and not tool:GetAttribute("Weak") then
				beam.Brightness, tool.Lens.PointLight.Brightness = 8 * boost(), 0.8 * boost()
			end
		end
	end
end)
api.onStop(function()
	workspace:SetAttribute("LampClear", nil)
	workspace:SetAttribute("LampBright", nil)
end)
api.onInput(function(player, kind, value)
	local clear = player.UserId == game.CreatorId and kind == "button" and tonumber(value:match("^LampClear=(%d+)$"))
	if clear then
		clearUnsaved, clearTouched = true, true
		workspace:SetAttribute("LampClear", math.clamp(clear, 0, 100))
	end
	local bright = player.UserId == game.CreatorId and kind == "button" and tonumber(value:match("^LampBright=([%d%.]+)$"))
	if bright then
		brightUnsaved, brightTouched = true, true
		workspace:SetAttribute("LampBright", math.clamp(bright, 0, 100))
	end
end)
api.onInput(function(player, kind, value)
	local lamp = lamps[player]
	if not lamp or kind ~= "button" then
		return
	end
	local color, power = tonumber(value:match("^LampColor(%d+)$")), tonumber(value:match("^LampPower=(%d+)$"))
	if color and COLORS[color] then
		lamp.color = color
	elseif power then
		lamp.power = math.clamp(power, 0, 100)
	else
		return
	end
	unsaved[player] = lamp
	shine(player)
end)
api.spawn(function()
	local ok, last = pcall(store.GetAsync, store, "lampClear")
	if ok and type(last) == "number" and not clearTouched then
		workspace:SetAttribute("LampClear", math.clamp(last, 0, 100))
	end
	ok, last = pcall(store.GetAsync, store, "lampBright")
	if ok and type(last) == "number" and not brightTouched then
		workspace:SetAttribute("LampBright", math.clamp(last, 0, 100))
	end
	while true do
		task.wait(7)
		if brightUnsaved then
			brightUnsaved = false -- до записи: она долгая, и за это время ползунок могут сдвинуть снова
			brightUnsaved = not pcall(store.SetAsync, store, "lampBright", workspace:GetAttribute("LampBright")) or brightUnsaved
		end
		if clearUnsaved then
			clearUnsaved = false -- до записи: она долгая, и за это время ползунок могут сдвинуть снова
			clearUnsaved = not pcall(store.SetAsync, store, "lampClear", workspace:GetAttribute("LampClear")) or clearUnsaved
		end
		for player, lamp in unsaved do
			unsaved[player] = nil
			if not pcall(store.SetAsync, store, "lamp" .. player.UserId, { color = lamp.color, power = lamp.power }) then
				unsaved[player] = lamp
			end
		end
	end
end)
return "Фонарик выдан"
