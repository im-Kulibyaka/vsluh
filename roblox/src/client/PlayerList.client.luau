-- Список игроков Roblox в углу экрана. Прячется, пока у workspace стоит атрибут HidePlayers (ставит live/names.luau).
local StarterGui = game:GetService("StarterGui")

local function apply()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not workspace:GetAttribute("HidePlayers"))
end
workspace:GetAttributeChangedSignal("HidePlayers"):Connect(apply)
apply()
