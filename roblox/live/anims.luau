-- У всех людей стандартные движения Roblox: купленные наборы (зомби, ниндзя и другие) заменяются обычными.
-- Монстров не касается: их тела двигает расчёт Gait. Танцы из круга эмоций выключены в файле игры (UserEmotesEnabled).
local api = ...
local USUAL = {
	idle = { { 507766388, 9 }, { 507766666, 1 } }, walk = { { 913402848 } }, run = { { 913376220 } }, jump = { { 507765000 } }, fall = { { 507767968 } },
	climb = { { 507765644 } }, sit = { { 2506281703 } }, swim = { { 913384386 } }, swimidle = { { 913389285 } },
}
local function link(id)
	return `http://www.roblox.com/asset/?id={id}`
end
local function same(folder, list)
	local found = 0
	for _, item in folder:GetChildren() do
		if not item:IsA("Animation") then
			continue
		end
		found += 1
		local known = false
		for _, info in list do
			known = known or item.AnimationId:match("%d+$") == tostring(info[1])
		end
		if not known then
			return false
		end
	end
	return found == #list
end
local function usual(character)
	local animate = character:WaitForChild("Animate", 10)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not animate or not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	local changed = false
	for name, list in USUAL do
		local folder = animate:FindFirstChild(name)
		if folder and not same(folder, list) then
			changed = true
			folder:ClearAllChildren()
			for index, info in list do
				local item = Instance.new("Animation")
				item.Name, item.AnimationId = `Animation{index}`, link(info[1])
				if info[2] then
					local weight = Instance.new("NumberValue")
					weight.Name, weight.Value, weight.Parent = "Weight", info[2], item
				end
				item.Parent = folder
			end
		end
	end
	for _, name in { "pose", "mood" } do -- поза из набора и «настроение» аватара: оно может сгибать всё тело
		local extra = animate:FindFirstChild(name)
		if extra then
			changed = true
			extra:Destroy()
		end
	end
	character:SetAttribute("UsualMoves", if changed or character:GetAttribute("UsualMoves") == "заменены" then "заменены" else "были стандартные")
end
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, usual)
	api.connect(player.CharacterAppearanceLoaded, usual) -- набор мог прийти вместе с внешностью
	if player.Character then
		usual(player.Character)
	end
end)
return "Движения у всех стандартные"
