-- Building Tools by F3X: официальный модуль автора (GigsD4X), который отдаёт свежую версию инструмента.
-- Получает только владелец игры; выбросить или передать нельзя.
local api = ...
local LATEST, NAME = 580330877, "Building Tools"
local source = require(LATEST)()
assert(typeof(source) == "Instance" and source:IsA("Tool"), "модуль F3X не вернул инструмент")
source.CanBeDropped = false
local given = {}
-- Окна инструментов слева поднимаем, чтобы на них не налезала нижняя строка F3X
for _, window in source.Interfaces:GetChildren() do
	if window:IsA("GuiObject") and window.Name:match("ToolGUI$") then
		window.Position = if window.Size.Y.Offset > 200 then UDim2.fromOffset(window.Position.X.Offset, 40) else window.Position - UDim2.fromOffset(0, 32)
	end
end

local function give(player)
	local backpack = player:WaitForChild("Backpack", 10)
	if not backpack then
		return
	end
	for _, place in { backpack, player.Character } do
		local old = place and place:FindFirstChild(NAME)
		if old then
			old:Destroy()
		end
	end
	local tool = source:Clone()
	tool.Name = NAME
	-- Если инструмент окажется у кого-то другого, он исчезнет
	tool.AncestryChanged:Connect(function(moved, parent)
		if moved ~= tool or not parent then
			return -- переместился персонаж или рюкзак, а не сам инструмент
		end
		if parent ~= player.Character and parent ~= player:FindFirstChild("Backpack") then
			task.defer(tool.Destroy, tool)
		end
	end)
	tool.Parent = backpack
	given[player] = tool
end

api.eachPlayer(function(player)
	if player.UserId ~= game.CreatorId then
		return
	end
	api.connect(player.CharacterAdded, function()
		task.wait(0.5)
		give(player)
	end)
	if player.Character then
		give(player)
	end
end)
api.onStop(function()
	for _, tool in given do
		tool:Destroy()
	end
	source:Destroy()
end)
return "F3X выдан"
