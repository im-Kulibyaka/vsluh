-- Player Morph GUI (foamycoolkid5, 94466481336891): проба, только владельцу.
local api = ...
if game.PrivateServerId == "" then
	return "Пробую только на закрытом сервере"
end
local model = game:GetService("InsertService"):LoadAsset(94466481336891)
local kit = model.READ_ME
api.add(kit.MorphRE, game:GetService("ReplicatedStorage"))
api.add(kit.MorphScript, game:GetService("ServerScriptService"))
local gui = kit.MorphGui
gui.Toggle.Position, gui.Toggle.Size = UDim2.fromOffset(200, 12), UDim2.fromOffset(90, 34) -- слева своё меню
gui.ResetOnSpawn = false
api.eachPlayer(function(player)
	if player.UserId == game.CreatorId then
		api.add(gui:Clone(), player:WaitForChild("PlayerGui"))
	end
end)
model:Destroy()
return "Player Morph GUI стоит"
