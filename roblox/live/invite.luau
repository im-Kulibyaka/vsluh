-- Кнопка «Пригласить друга» у каждого игрока: в верхней полосе экрана справа, рядом с кнопками самого Roblox.
-- Окно приглашений открывает src/client/Invite, он же показывает кнопку, если игроку можно приглашать.
local api = ...
api.eachPlayer(function(player)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.ScreenInsets = "InvitePanel", false, Enum.ScreenInsets.TopbarSafeInsets
	local button = Instance.new("TextButton")
	button.Name, button.Text, button.Font, button.TextSize = "InviteFriend", "Пригласить друга", Enum.Font.GothamBold, 12
	button.TextColor3, button.BackgroundColor3, button.BackgroundTransparency = Color3.fromHex("#F0F1F4"), Color3.fromHex("#4A4D54"), 0.4
	button.AnchorPoint, button.Position, button.Size = Vector2.new(1, 0.5), UDim2.new(1, -8, 0.5, 0), UDim2.fromOffset(134, 34)
	button.Visible = false
	button:SetAttribute("Live", true)
	button:SetAttribute("Invite", true)
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(1, 0), button
	local line = Instance.new("UIStroke")
	line.ApplyStrokeMode, line.Color, line.Transparency, line.Parent = Enum.ApplyStrokeMode.Border, Color3.fromHex("#D6D8DE"), 0.65, button
	button.Parent = gui
	api.add(gui, player:WaitForChild("PlayerGui"))
end)
return "Кнопка приглашения готова"
