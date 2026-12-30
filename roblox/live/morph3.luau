-- Change Avatar Script & Gui (PlaasBoer, 5298549186): проба на закрытом сервере, только владельцу.
local api = ...
if game.PrivateServerId == "" then
	return "Пробую только на закрытом сервере"
end
local model = game:GetService("InsertService"):LoadAsset(5298549186)
local kit = model.ChangeAvatar
local remote, script_, gui
for _, item in kit:GetChildren() do
	if item:IsA("RemoteEvent") then
		remote = item
	elseif item:IsA("ScreenGui") then
		gui = item
	elseif item:IsA("Script") and item.Name == "ChangeAvatar" then
		script_ = item
	end
end
api.add(remote, game:GetService("ReplicatedStorage"))
api.add(script_, game:GetService("ServerScriptService"))
gui.ResetOnSpawn = false
api.eachPlayer(function(player)
	if player.UserId == game.CreatorId then
		api.add(gui:Clone(), player:WaitForChild("PlayerGui"))
	end
end)
model:Destroy()
return "Change Avatar GUI стоит"
