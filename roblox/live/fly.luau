-- Панель полёта для владельца игры: включение, скорость, проход сквозь стены.
local api = ...
local owner = game.CreatorId
local speeds = {}

local function button(parent, name, text, x, y, width)
	local item = Instance.new("TextButton")
	item.Name = name
	item.Text = text
	item.Font = Enum.Font.GothamBold
	item.TextSize = 16
	item.TextColor3 = Color3.new(1, 1, 1)
	item.BackgroundColor3 = Color3.fromHex("#3A3D4D")
	item.Position = UDim2.fromOffset(x, y)
	item.Size = UDim2.fromOffset(width, 38)
	item:SetAttribute("Live", true)
	Instance.new("UICorner").Parent = item
	item.Parent = parent
	return item
end

local function refresh(player)
	local gui = player.PlayerGui:FindFirstChild("FlyPanel")
	if gui then
		local frame = gui.Frame
		local fly, noclip = player:GetAttribute("Fly"), player:GetAttribute("Noclip")
		frame.FlyToggle.Text = if fly then "Полёт: ВКЛ" else "Полёт: ВЫКЛ"
		frame.FlyToggle.BackgroundColor3 = Color3.fromHex(if fly then "#2FA866" else "#3A3D4D")
		frame.FlyNoclip.Text = if noclip then "Сквозь стены: ВКЛ" else "Сквозь стены: ВЫКЛ"
		frame.FlyNoclip.BackgroundColor3 = Color3.fromHex(if noclip then "#2FA866" else "#3A3D4D")
		frame.Speed.Text = "Скорость " .. speeds[player]
	end
end

api.eachPlayer(function(player)
	if player.UserId ~= owner then
		return
	end
	speeds[player] = 50
	player:SetAttribute("FlySpeed", 50)
	player:SetAttribute("Fly", true)
	local gui = Instance.new("ScreenGui")
	gui.Name = "FlyPanel"
	gui.ResetOnSpawn = false
	local frame = Instance.new("Frame")
	frame.Name = "Frame"
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.new(0, 12, 0.4, 0)
	frame.Size = UDim2.fromOffset(204, 142)
	frame.BackgroundColor3 = Color3.fromHex("#1B1C24")
	frame.BackgroundTransparency = 0.15
	Instance.new("UICorner").Parent = frame
	frame.Parent = gui
	button(frame, "FlyToggle", "", 8, 8, 188)
	button(frame, "FlySlower", "-", 8, 52, 40)
	button(frame, "FlyFaster", "+", 156, 52, 40)
	button(frame, "FlyNoclip", "", 8, 96, 188)
	local label = Instance.new("TextLabel")
	label.Name = "Speed"
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 15
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Position = UDim2.fromOffset(48, 52)
	label.Size = UDim2.fromOffset(108, 38)
	label.Parent = frame
	api.add(gui, player:WaitForChild("PlayerGui"))
	refresh(player)
end)

api.onInput(function(player, kind, value)
	if player.UserId ~= owner or not speeds[player] or kind ~= "button" then
		return
	end
	if value == "FlyToggle" then
		player:SetAttribute("Fly", not player:GetAttribute("Fly"))
	elseif value == "FlyNoclip" then
		player:SetAttribute("Noclip", not player:GetAttribute("Noclip"))
	elseif value == "FlySlower" or value == "FlyFaster" then
		speeds[player] = math.clamp(speeds[player] + (if value == "FlyFaster" then 25 else -25), 25, 300)
		player:SetAttribute("FlySpeed", speeds[player])
	end
	refresh(player)
end)

api.onStop(function()
	for player in speeds do
		for _, name in { "Fly", "Noclip", "FlySpeed" } do
			player:SetAttribute(name, nil)
		end
	end
end)
return "Панель полёта готова"
