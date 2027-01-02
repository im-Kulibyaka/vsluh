-- Пример того, как выглядит живое изменение: такие файлы Claude пишет по вашей просьбе во время игры.
-- Здесь: клавиша T или кнопка на экране подбрасывает игрока, у каждого появляется кнопка.
local api = ...

local function launch(player)
	local character = player.Character
	if character then
		character:PivotTo(character:GetPivot() + Vector3.new(0, 60, 0))
		api.camera(player, { Shake = 2 })
	end
end

api.eachPlayer(function(player)
	local gui = Instance.new("ScreenGui")
	gui.Name = "LaunchGui"
	gui.ResetOnSpawn = false
	local button = Instance.new("TextButton")
	button.Name = "Launch"
	button.Text = "Вверх!"
	button.TextSize = 20
	button.Size = UDim2.fromOffset(120, 50)
	button.Position = UDim2.new(0, 20, 0.5, 0)
	button:SetAttribute("Live", true)
	button.Parent = gui
	api.add(gui, player:WaitForChild("PlayerGui"))
end)

api.onInput(function(player, kind, value)
	if (kind == "key" and value == "T") or (kind == "button" and value == "Launch") then
		launch(player)
	end
end)
return "Кнопка «Вверх!» появилась у всех"
