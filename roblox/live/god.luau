-- Бессмертие владельца: кнопка GodToggle в меню. Урон сразу возвращается, броски и хватание не действуют (невидимое ForceField),
-- а моментальная смерть отключена состоянием Dead: на сервере здесь, на устройстве в src/client/God.
local api = ...
local store = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local pressed, unsaved = 0, false

api.eachPlayer(function(player)
	if player.UserId ~= game.CreatorId then
		return
	end
	local guarded -- Humanoid, за которым следим
	local function guard()
		local on, character = player:GetAttribute("GodOn") == true, player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		local field = character:FindFirstChild("GodField")
		if on and not field then
			field = Instance.new("ForceField")
			field.Name, field.Visible, field.Parent = "GodField", false, character
		elseif not on and field then
			field:Destroy()
		end
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, not on)
		if on and humanoid.Health < humanoid.MaxHealth then
			humanoid.Health = humanoid.MaxHealth
		end
		if guarded ~= humanoid then
			guarded = humanoid
			api.connect(humanoid.HealthChanged, function(health)
				if player:GetAttribute("GodOn") and health < humanoid.MaxHealth then
					humanoid.Health = humanoid.MaxHealth
				end
			end)
		end
	end
	api.connect(player:GetAttributeChangedSignal("GodOn"), guard)
	api.connect(player.CharacterAdded, function(character)
		character:WaitForChild("Humanoid", 10)
		guard()
	end)
	api.connect(player:GetAttributeChangedSignal("MonsterKind"), function()
		task.wait(1) -- у модульных монстров другое тело
		guard()
	end)
	api.onStop(function()
		player:SetAttribute("GodOn", nil)
		guard()
	end)
	api.spawn(function()
		if player:GetAttribute("GodOn") == nil then
			local ok, last = pcall(store.GetAsync, store, "god")
			player:SetAttribute("GodOn", ok and last == true)
		end
		guard()
	end)
end)
api.onInput(function(player, kind, value)
	if player.UserId == game.CreatorId and kind == "button" and value == "GodToggle" and os.clock() - pressed > 0.3 then
		pressed, unsaved = os.clock(), true
		player:SetAttribute("GodOn", not player:GetAttribute("GodOn"))
	end
end)
api.spawn(function() -- помнится между серверами
	while true do
		task.wait(5)
		local player = unsaved and game:GetService("Players"):GetPlayerByUserId(game.CreatorId)
		if player then
			unsaved = false -- до записи: она долгая, и за это время ползунок могут сдвинуть снова
			unsaved = not pcall(store.SetAsync, store, "god", player:GetAttribute("GodOn") == true) or unsaved
		end
	end
end)
return "Кнопка бессмертия готова"
