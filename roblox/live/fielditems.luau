-- На полях из предметов только фонарик, барьер и крюкомёт (hookgun.luau, он у игроков): меч, лопата, граплер, F3X и прочее
-- забираются сразу, как появились, у владельца тоже. Гиры, выданные через меню (catalog.luau, атрибут Given), остаются,
-- а у владельца остаётся и то, что он взял сам из своих скриптов: забираются предметы, которые выдаются всем и всегда.
local api = ...
local KEEP = { ["Фонарик"] = true, ["Барьер"] = true, ["Крюкомёт"] = true }
local USUAL = { ["Building Tools"] = true, ["Лопата"] = true, ["Меч"] = true, ["Граплер"] = true, ["Камера"] = true }
local function extra(item, player)
	return item:IsA("Tool") and not KEEP[item.Name] and not item:GetAttribute("Given") and (player.UserId ~= game.CreatorId or USUAL[item.Name])
end
local function strip(player)
	if workspace:GetAttribute("Map") ~= "fields" then
		return
	end
	player:SetAttribute("ThirdPerson", nil) -- вид включался забранной «Камерой»
	for _, place in { player:FindFirstChildOfClass("Backpack") or false, player.Character or false } do
		for _, item in if place then place:GetChildren() else {} do
			if extra(item, player) then
				item:Destroy()
			end
		end
	end
end
api.eachPlayer(function(player)
	local function check(item)
		if extra(item, player) then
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
return "На полях только фонарики, барьеры и крюкомёты"
