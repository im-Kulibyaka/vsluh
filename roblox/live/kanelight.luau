-- Яркость ламп в лабиринте Kane Pixels: ползунок KaneLight в меню владельца (виден только на этой карте), 0 - погашены,
-- 50 - обычная, 100 - самая яркая. Здесь только число и память, свет считают src/client/Senses и src/client/Rooms.
local api = ...
local store = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local unsaved, touched = false, false
workspace:SetAttribute("KaneLight", 50)
api.onStop(function()
	workspace:SetAttribute("KaneLight", nil)
end)
api.onInput(function(player, kind, value)
	local power = player.UserId == game.CreatorId and kind == "button" and tonumber(value:match("^KaneLight=(%d+)$"))
	if power then
		unsaved, touched = true, true
		workspace:SetAttribute("KaneLight", math.clamp(power, 0, 100))
	end
end)
api.spawn(function()
	local ok, last = pcall(store.GetAsync, store, "kaneLight")
	if ok and type(last) == "number" and not touched then
		workspace:SetAttribute("KaneLight", math.clamp(last, 0, 100))
	end
	while true do
		task.wait(5)
		if unsaved then
			unsaved = false -- до записи: она долгая, и за это время ползунок могут сдвинуть снова
			unsaved = not pcall(store.SetAsync, store, "kaneLight", workspace:GetAttribute("KaneLight")) or unsaved
		end
	end
end)
return "Ползунок ламп готов"
