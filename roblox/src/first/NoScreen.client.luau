-- Без экрана загрузки при входе и при переходе на другой сервер (перезапуск): сразу видно игру
game:GetService("ReplicatedFirst"):RemoveDefaultLoadingScreen()
local empty = Instance.new("ScreenGui")
empty.Name = "NoTeleportScreen"
pcall(function()
	game:GetService("TeleportService"):SetTeleportGui(empty)
end)
