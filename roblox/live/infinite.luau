-- Infinite Yield и Fly GUI по кнопкам в меню владельца: первое нажатие запускает, дальше кнопка прячет и показывает окно.
-- Сами скрипты лежат в ServerStorage (src/vendor), поэтому другие игроки их не получают.
local api = ...
local ServerStorage = game:GetService("ServerStorage")
local SCRIPTS = {
	YieldToggle = { source = "InfiniteYield", host = "YieldHost", on = "YieldOn" },
	FlyGuiToggle = { source = "FlyGui", host = "FlyGuiHost", on = "FlyGuiOn" },
}
api.onInput(function(player, kind, value)
	local info = SCRIPTS[value]
	if player.UserId ~= game.CreatorId or kind ~= "button" or not info then
		return
	end
	local source, gui = ServerStorage:FindFirstChild(info.source), player:FindFirstChildOfClass("PlayerGui")
	if not source or not gui then -- старая версия игры
		return
	end
	local host = gui:FindFirstChild(info.host)
	local on = player:GetAttribute(info.on) ~= true
	player:SetAttribute(info.on, on)
	if host then
		host[info.source]:SetAttribute("Shown", on)
	else
		host = Instance.new("ScreenGui") -- не сбрасывается при гибели, иначе скрипт запускался бы заново
		host.Name, host.ResetOnSpawn = info.host, false
		source:Clone().Parent = host
		host.Parent = gui
	end
end)
return "Кнопки Infinite Yield и Fly GUI готовы"
