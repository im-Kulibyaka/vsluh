-- Остальные игроки не могут отдалить камеру дальше обычного: иначе они заметят монстра
-- из-за пределов круга ESP. Число совпадает с CAMERA в monster.luau. Владельца не касается.
local api = ...
local Players = game:GetService("Players")
local LIMIT = 12.5
local usual = game:GetService("StarterPlayer").CameraMaxZoomDistance

local function limit(player, distance)
	player.CameraMaxZoomDistance = distance
	api.camera(player, { MaxZoom = distance })
end

local count = 0
api.eachPlayer(function(player)
	if player.UserId ~= game.CreatorId then
		count += 1
		limit(player, LIMIT)
	end
end)
api.onStop(function()
	for _, player in Players:GetPlayers() do
		if player.UserId ~= game.CreatorId then
			limit(player, usual)
		end
	end
end)
return `Камера ограничена, других игроков сейчас: {count}`
