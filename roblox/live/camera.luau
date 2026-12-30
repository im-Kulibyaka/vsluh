-- Люди видят от первого лица. Вид со стороны остаётся монстру, тому, кто вселился в другого,
-- и владельцу, пока у него в руках F3X (иначе строить неудобно).
local api = ...
local Players = game:GetService("Players")
local BUILD = "Building Tools"
local OUT = 14 -- на столько камера отъезжает, когда возвращается вид со стороны
local starter = game:GetService("StarterPlayer")
local LEAST, MOST = starter.CameraMinZoomDistance, starter.CameraMaxZoomDistance
local modes = {} -- игрок -> вид, который стоит сейчас

local function set(player, first)
	if modes[player] == first then
		return
	end
	modes[player] = first
	if first then
		player.CameraMinZoomDistance = LEAST
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = MOST
		api.camera(player, { MaxZoom = MOST })
		player.CameraMinZoomDistance = OUT -- отодвигаем камеру от головы, потом снова разрешаем приближать
		task.delay(0.6, function()
			if player.Parent and modes[player] ~= true then
				player.CameraMinZoomDistance = LEAST
			end
		end)
	end
end
local function wanted(player)
	local character = player.Character
	return not (
		player:GetAttribute("IsMonster")
		or player:FindFirstChild("PossessTarget")
		or player.UserId == game.CreatorId and character and character:FindFirstChild(BUILD)
	)
end
api.spawn(function()
	while true do
		for _, player in Players:GetPlayers() do
			set(player, wanted(player))
		end
		task.wait(0.15)
	end
end)
api.connect(Players.PlayerRemoving, function(player)
	modes[player] = nil
end)
api.onStop(function()
	for _, player in Players:GetPlayers() do
		set(player, false)
	end
end)
return `Вид от первого лица, игроков сейчас: {#Players:GetPlayers()}`
