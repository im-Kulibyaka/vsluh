-- На полях у игроков из предметов только фонарик и барьер: меч, лопата, граплер и прочее забираются сразу, как появились.
-- Владельца это не касается. Гиры, которые он сам выдал через меню (catalog.luau, атрибут Given), остаются.
local api = ...
local KEEP = { ["Фонарик"] = true, ["Барьер"] = true }
local function extra(item)
	return item:IsA("Tool") and not KEEP[item.Name] and not item:GetAttribute("Given")
end
local function strip(player)
	if workspace:GetAttribute("Map") ~= "fields" then
		return
	end
	player:SetAttribute("ThirdPerson", nil) -- вид включался забранной «Камерой»
	for _, place in { player:FindFirstChildOfClass("Backpack") or false, player.Character or false } do
		for _, item in if place then place:GetChildren() else {} do
			if extra(item) then
				item:Destroy()
			end
		end
	end
end
api.eachPlayer(function(player)
	if player.UserId == game.CreatorId then
		return
	end
	local function check(item)
		if extra(item) then
			task.defer(strip, player) -- убирать предмет прямо во время его выдачи нельзя
		end
	end
	local function watch(place)
		if place:IsA("Backpack") or place == player.Character then
			api.connect(place.ChildAdded, check)
			strip(player)
		end
	end
	api.connect(player.ChildAdded, watch) -- рюкзак после каждой гибели новый
	api.connect(player.CharacterAdded, watch)
	for _, place in { player:FindFirstChildOfClass("Backpack") or false, player.Character or false } do
		if place then
			watch(place)
		end
	end
	api.connect(workspace:GetAttributeChangedSignal("Map"), function()
		strip(player)
	end)
end)
return "На полях у игроков только фонарики и барьеры"
