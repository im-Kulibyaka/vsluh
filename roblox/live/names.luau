-- Ники и полоски здоровья над головами не видны никому, список игроков Roblox тоже скрыт (PlayerList.client.luau).
local api = ...
local before = {}
local function hide(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	before[humanoid] = before[humanoid] or humanoid.DisplayDistanceType
	local function apply()
		if humanoid.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	apply()
	api.connect(humanoid:GetPropertyChangedSignal("DisplayDistanceType"), apply)
	api.connect(humanoid.Destroying, function()
		before[humanoid] = nil
	end)
end
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, hide)
	if player.Character then
		hide(player.Character)
	end
end)
workspace:SetAttribute("HidePlayers", true)
api.onStop(function()
	workspace:SetAttribute("HidePlayers", nil)
	for humanoid, kind in before do
		humanoid.DisplayDistanceType = kind
	end
end)
return "Ники спрятаны"
