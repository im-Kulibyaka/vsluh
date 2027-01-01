--!strict
-- Бессмертие (live/god.luau): смерть решает устройство игрока, поэтому состояние Dead отключаем и здесь
local player = game:GetService("Players").LocalPlayer
local function apply()
	local character = player.Character
	local humanoid = character and character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, player:GetAttribute("GodOn") ~= true)
	end
end
player:GetAttributeChangedSignal("GodOn"):Connect(apply)
player.CharacterAdded:Connect(apply)
apply()
