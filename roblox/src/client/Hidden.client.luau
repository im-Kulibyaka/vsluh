-- Невидимость: персонаж с атрибутом Invisible плавно исчезает у всех, а сам себе виден полупрозрачным.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local FADE, SELF = 0.8, 0.6
local levels: { [Model]: number } = {}

RunService:BindToRenderStep("Hidden", Enum.RenderPriority.Last.Value, function(delta)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and (character:GetAttribute("Invisible") or levels[character]) then
			local goal = if character:GetAttribute("Invisible") then 1 else 0
			local level = levels[character] or 0
			level += math.clamp(goal - level, -delta / FADE, delta / FADE)
			levels[character] = if level > 0 then level else nil
			local clear = level * (if player == Players.LocalPlayer then SELF else 1)
			for _, item: any in character:GetDescendants() do
				if item:IsA("BasePart") or item:IsA("Decal") then
					item.LocalTransparencyModifier = clear
				end
			end
		end
	end
	for character in levels do
		if not character.Parent then
			levels[character] = nil
		end
	end
end)
