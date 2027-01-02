-- На полях из предметов только фонарик, барьер, меч (им разбивают барьеры) и крюкомёт (hookgun.luau): лопата, граплер, F3X и прочее
-- забираются сразу, как появились, у владельца тоже. Гиры, выданные через меню (catalog.luau, атрибут Given), остаются,
-- а у владельца остаётся и то, что он взял сам из своих скриптов: забираются предметы, которые выдаются всем и всегда.
local api = ...
local KEEP = { ["Фонарик"] = true, ["Барьер"] = true, ["Меч"] = true, ["Крюкомёт"] = true }
local USUAL = { ["Building Tools"] = true, ["Лопата"] = true, ["Граплер"] = true, ["Камера"] = true }
local function extra(item, player)
	if workspace:GetAttribute("Map") == "rooms" then -- в бэкрумс нечего копать
		return item.Name == "Лопата" and not item:GetAttribute("Given")
	end
	if workspace:GetAttribute("Map") == "valley" then -- в «Мглистом логе» у игроков есть только слабый фонарь
		return item:IsA("Tool") and item.Name ~= "Фонарик" and not item:GetAttribute("Given") and (player.UserId ~= game.CreatorId or USUAL[item.Name] or KEEP[item.Name])
	end
	return item:IsA("Tool") and not KEEP[item.Name] and not item:GetAttribute("Given") and (player.UserId ~= game.CreatorId or USUAL[item.Name])
end
local function strip(player)
	local map = workspace:GetAttribute("Map")
	if map ~= "fields" and map ~= "rooms" and map ~= "valley" then
		return
	end
	player:SetAttribute("ThirdPerson", if map ~= "rooms" then nil else player:GetAttribute("ThirdPerson")) -- вид включался забранной «Камерой»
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
return "На полях только фонарики, барьеры, крюкомёты и мечи"
