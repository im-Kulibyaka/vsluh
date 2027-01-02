--!strict
-- «Шейдеры»: своих Roblox загружать не даёт, поэтому вид собран из встроенного. Тени от каждого источника даёт стиль освещения
-- Realistic (default.project.json, скриптом он не меняется), здесь остальное: свечение ламп, цветокоррекция, размытие вдали, отражения,
-- затемнённые края. Включает владелец кнопкой в меню (workspace.ShadersOn, live/shaders.luau). Если кадров мало, каждый телефон сам
-- убирает самое тяжёлое. Сколько ламп бросают тени, берёт отсюда Rooms.client (Gait.shade)
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local Land = require(ReplicatedStorage:WaitForChild("Land")) :: any

local glow, tone, blur = Instance.new("BloomEffect"), Instance.new("ColorCorrectionEffect"), Instance.new("DepthOfFieldEffect")
glow.Name, tone.Name, blur.Name = "ShaderGlow", "ShaderTone", "ShaderBlur"
glow.Intensity, glow.Size, glow.Threshold = 0.55, 28, 1
blur.NearIntensity = 0
for _, effect in { glow, tone, blur } :: { PostEffect } do
	effect.Enabled = false
	effect.Parent = Lighting
end
-- Затемнение по краям экрана, под всеми кнопками
local shade = Instance.new("ScreenGui")
shade.Name, shade.DisplayOrder, shade.IgnoreGuiInset, shade.ResetOnSpawn, shade.Enabled = "ShaderEdges", -100, true, false, false
for index, turn in { 0, 90, 180, 270 } do -- слева, сверху, справа, снизу
	local flat = index % 2 == 0
	local edge = Instance.new("Frame")
	edge.BackgroundColor3, edge.BorderSizePixel, edge.Active, edge.Interactable = Color3.new(), 0, false, false
	edge.Size = if flat then UDim2.fromScale(1, 0.34) else UDim2.fromScale(0.24, 1)
	edge.AnchorPoint = if index >= 3 then Vector2.one else Vector2.zero
	edge.Position = if index >= 3 then UDim2.fromScale(1, 1) else UDim2.fromScale(0, 0)
	local fade = Instance.new("UIGradient")
	fade.Rotation, fade.Transparency = turn, NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.5, 0.88), NumberSequenceKeypoint.new(1, 1) })
	fade.Parent, edge.Parent = edge, shade
end
shade.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

-- 3 - всё, 2 - без размытия и с тенями только от двух ламп, 1 - без теней от ламп
local level, slow, frame, began = 3, 0, 1 / 60, os.clock()
local SHADE = { 0, 2, 4 }
local function apply()
	local on = workspace:GetAttribute("ShadersOn") == true
	local inside = Land.rooms() ~= nil or Land.ready() ~= nil
	local open = Gait.sky ~= nil and Gait.sky ~= "закрыто"
	shade.Enabled, tone.Enabled = on, on
	glow.Enabled = on and not open -- под открытым небом светится солнце: DayGlow в Sky.client
	blur.Enabled = on and level == 3
	tone.Contrast, tone.Saturation = if inside then 0.13 else 0.1, if inside then 0.06 else 0.12
	tone.TintColor = if inside then Color3.fromRGB(255, 250, 236) else Color3.fromRGB(255, 252, 246)
	blur.FarIntensity, blur.FocusDistance, blur.InFocusRadius = if inside then 0.22 else 0.1, if inside then 30 else 80, if inside then 55 else 150
	local day = Lighting:FindFirstChild("DayGlow")
	if day and day:IsA("BloomEffect") then
		day.Intensity, day.Threshold = if on then 0.45 else 0.25, if on then 1.35 else 1.6
	end
	Lighting.EnvironmentSpecularScale = if on and not inside then 0.6 else 0
	Lighting.EnvironmentDiffuseScale = if on and not inside then 0.3 else 0
	Gait.shade = if on then SHADE[level] else 0
	Gait.shaders = `{if on then "включены" else "выключены"}, уровень {level}, кадров {math.round(1 / frame)}, свечение {glow.Enabled}, размытие {blur.Enabled}, теней {Gait.shade}, стиль {Lighting.LightingStyle.Name}`
end
workspace:GetAttributeChangedSignal("ShadersOn"):Connect(function()
	level, slow, began = 3, 0, os.clock() -- включили заново - пробует полное качество
	apply()
end)
RunService.RenderStepped:Connect(function(delta: number)
	frame += (delta - frame) * math.min(delta, 1)
end)
while true do
	apply()
	task.wait(0.5)
	slow = if workspace:GetAttribute("ShadersOn") and os.clock() - began > 12 and 1 / frame < 38 then slow + 0.5 else 0
	if slow > 5 and level > 1 then
		level -= 1
		slow, began = 0, os.clock() - 6
	end
end
