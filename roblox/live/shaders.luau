-- Шейдеры: кнопка ShadersToggle в меню владельца, действует на всех и запоминается. Сам вид делает src/client/Shaders.
local api = ...
local store = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local unsaved, touched, pressed = false, false, 0
workspace:SetAttribute("ShadersOn", true)
api.onStop(function()
	workspace:SetAttribute("ShadersOn", nil)
end)
api.onInput(function(player, kind, value)
	if player.UserId == game.CreatorId and kind == "button" and value == "ShadersToggle" and os.clock() - pressed > 0.3 then
		pressed, unsaved, touched = os.clock(), true, true
		workspace:SetAttribute("ShadersOn", not workspace:GetAttribute("ShadersOn"))
	end
end)
api.spawn(function()
	local ok, last = pcall(store.GetAsync, store, "shaders")
	if ok and type(last) == "boolean" and not touched then
		workspace:SetAttribute("ShadersOn", last)
	end
	while true do
		task.wait(5)
		if unsaved then
			unsaved = false
			unsaved = not pcall(store.SetAsync, store, "shaders", workspace:GetAttribute("ShadersOn") == true) or unsaved
		end
	end
end)
return "Шейдеры готовы"
