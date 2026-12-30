-- Скрываемое меню владельца игры. Здесь только кнопки: нажатия обрабатывают fog, night и monster,
-- а надписи берутся из атрибутов, которые они выставляют (FogOn, IsDay, IsMonster, EspOn).
local api = ...
local GREY = Color3.fromHex("#6B6E75")

local function button(parent, name, x, y, width, height)
	local item = Instance.new("TextButton")
	item.Name = name
	item.Font = Enum.Font.GothamBold
	item.TextSize = 12
	item.TextColor3 = Color3.new(1, 1, 1)
	item.BackgroundColor3 = GREY
	item.BackgroundTransparency = 0.5
	item.Position = UDim2.fromOffset(x, y)
	item.Size = UDim2.fromOffset(width, height)
	item:SetAttribute("Live", true)
	Instance.new("UICorner").Parent = item
	item.Parent = parent
	return item
end

local open = {}
api.eachPlayer(function(player)
	if player.UserId ~= game.CreatorId then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "MainMenu"
	gui.ResetOnSpawn = false
	local frame = Instance.new("Frame")
	frame.Name = "Frame"
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.new(0, 12, 0.4, 0)
	frame.Size = UDim2.fromOffset(250, 62)
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	local toggle = button(frame, "MenuToggle", 0, 0, 40, 62)
	toggle.TextSize = 22
	local list = Instance.new("Frame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(46, 0)
	list.Size = UDim2.fromOffset(204, 62)
	list.BackgroundTransparency = 1
	list.Parent = frame
	local fog = button(list, "FogToggle", 0, 0, 98, 28)
	local day = button(list, "DayToggle", 104, 0, 98, 28)
	local monster = button(list, "MonsterToggle", 0, 34, 98, 28)
	local esp = button(list, "EspToggle", 104, 34, 98, 28)

	open[player] = true
	local function refresh()
		list.Visible = open[player]
		toggle.Text = if open[player] then "‹" else "›"
		fog.Text = if workspace:GetAttribute("FogOn") then "Туман: ВКЛ" else "Туман: ВЫКЛ"
		day.Text = if workspace:GetAttribute("IsDay") then "Сейчас: день" else "Сейчас: ночь"
		monster.Text = if player:GetAttribute("IsMonster") then "Человек" else "Монстр"
		esp.Visible = player:GetAttribute("IsMonster") == true
		esp.Text = if player:GetAttribute("EspOn") then "ESP: ВКЛ" else "ESP: ВЫКЛ"
	end
	refresh()
	api.connect(workspace.AttributeChanged, refresh)
	api.connect(player.AttributeChanged, refresh)
	api.onInput(function(from, kind, value)
		if from == player and kind == "button" and value == "MenuToggle" then
			open[player] = not open[player]
			refresh()
		end
	end)
	api.add(gui, player:WaitForChild("PlayerGui"))
end)
return "Меню готово"
