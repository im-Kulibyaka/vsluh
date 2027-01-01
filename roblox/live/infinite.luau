-- Infinite Yield по кнопке в меню владельца: первое нажатие запускает, дальше кнопка прячет и показывает окно.
-- Сам скрипт лежит в ServerStorage (src/vendor), поэтому другие игроки его не получают.
local api = ...
local source = game:GetService("ServerStorage"):FindFirstChild("InfiniteYield")
if not source then
	return "В этой версии игры нет Infinite Yield"
end
api.onInput(function(player, kind, value)
	if player.UserId ~= game.CreatorId or kind ~= "button" or value ~= "YieldToggle" then
		return
	end
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local copy = gui and gui:FindFirstChild("YieldHost")
	local on = player:GetAttribute("YieldOn") ~= true
	player:SetAttribute("YieldOn", on)
	if copy then
		copy.InfiniteYield:SetAttribute("Shown", on)
	elseif gui then
		copy = Instance.new("ScreenGui") -- не сбрасывается при гибели, иначе скрипт запускался бы заново
		copy.Name, copy.ResetOnSpawn = "YieldHost", false
		source:Clone().Parent = copy
		copy.Parent = gui
	end
end)
return "Кнопка Infinite Yield готова"
