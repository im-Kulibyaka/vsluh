-- Morph Gui Tutorial (ThePLANEbuilder12, 11940781899): проба на закрытом сервере, только владельцу.
local api = ...
if game.PrivateServerId == "" then
	return "Пробую только на закрытом сервере"
end
local model = game:GetService("InsertService"):LoadAsset(11940781899)
local kit = model["Open me!"]
local out = {}
for _, item in kit["Ungroup in Replicated storage"]:GetChildren() do
	api.add(item, game:GetService("ReplicatedStorage"))
end
for _, item in kit["Ungroup in ServerScriptService"]:GetChildren() do
	api.add(item, game:GetService("ServerScriptService"))
end
local gui = kit["Ungroup in StarterGui"].MorphGui
gui.ResetOnSpawn = false
-- Окно 783x436 не помещается на телефон, а кнопка попадает на своё меню
local frame = gui.Frame
frame.AnchorPoint, frame.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
Instance.new("UIScale", frame).Scale = 0.6
gui.MorphsButton.Position, gui.MorphsButton.Size = UDim2.fromOffset(200, 12), UDim2.fromOffset(100, 34)
gui.BlackLine.Visible = false
-- Скрипт модели ищет в облике папку GuIs, которой автор не приложил
for _, look in game:GetService("ReplicatedStorage").Morphs:GetChildren() do
	if not look:FindFirstChild("GuIs") then
		Instance.new("Folder", look).Name = "GuIs"
	end
end
for _, item in gui:GetDescendants() do
	if item:IsA("GuiObject") and #out < 14 then
		table.insert(out, `{item.ClassName} {item.Parent.Name}.{item.Name} {item.Position} {item.Size} {item.Visible} {if item:IsA("TextButton") then item.Text else ""}`)
	end
end
api.eachPlayer(function(player)
	if player.UserId == game.CreatorId then
		api.add(gui:Clone(), player:WaitForChild("PlayerGui"))
	end
end)
model:Destroy()
return table.concat(out, "\n")
