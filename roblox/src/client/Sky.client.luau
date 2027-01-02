--!strict
-- Небо на устройстве: дымка Atmosphere с цветами рассвета и заката, объёмные облака, лучи солнца, звёзды. Краски часа
-- присылает live/night.luau в атрибутах ReplicatedStorage.SkyNow. В тумане и под землёй всё это убрано: при Atmosphere
-- обычный туман (FogEnd) не действует, а небо всё равно закрыто. Насколько закрыто, считает Senses (Gait.veil).
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local Land = require(ReplicatedStorage:WaitForChild("Land")) :: any

local air = Instance.new("Atmosphere")
air.Name = "DayAir"
local rays, glow, tone = Instance.new("SunRaysEffect"), Instance.new("BloomEffect"), Instance.new("ColorCorrectionEffect")
rays.Name, glow.Name, tone.Name = "DayRays", "DayGlow", "DayTone"
rays.Spread, glow.Intensity, glow.Size, glow.Threshold = 0.7, 0.25, 20, 1.6
rays.Parent, glow.Parent, tone.Parent = Lighting, Lighting, Lighting
local clouds = Instance.new("Clouds")
clouds.Name = "DayClouds"

local function dress(item: Instance)
	if item:IsA("Sky") then
		item.StarCount, item.SunAngularSize, item.MoonAngularSize = 4500, 15, 10
	end
end
Lighting.ChildAdded:Connect(dress)
for _, item in Lighting:GetChildren() do
	dress(item)
end
if not Lighting:FindFirstChildOfClass("Sky") then -- без него звёзды и солнце не настроить
	Instance.new("Sky").Parent = Lighting
end

local OPEN = 0.12 -- при такой доле тумана дымка уже сошла на нет, дальше работает обычный туман
local shown = 0 -- 0 неба нет .. 1 видно целиком
RunService:BindToRenderStep("Sky", Enum.RenderPriority.Camera.Value + 6, function(delta: number)
	local now = ReplicatedStorage:FindFirstChild("SkyNow")
	local goal = if now then 1 - math.clamp((Gait.veil or 0) / OPEN, 0, 1) else 0
	shown += math.clamp(goal - shown, -delta * 3, delta * 0.7)
	local visible = shown > 0.01 and now ~= nil
	air.Parent = if visible then Lighting else nil
	clouds.Parent = if visible then workspace.Terrain else nil
	rays.Enabled, tone.Enabled, glow.Enabled = visible, visible, visible
	if not visible or not now then
		Gait.sky = "закрыто"
		return
	end
	local function get(name: string): any
		return now:GetAttribute(name)
	end
	air.Density = (get("Density") + if Land.fields() then 0.1 else 0) * shown -- край построенных полей тонет в дымке
	air.Offset = 0.1
	air.Color, air.Decay, air.Glare, air.Haze = get("Air"), get("Away"), get("Glare") * shown, get("Haze") * shown
	clouds.Cover, clouds.Density, clouds.Color = get("Cover") * shown, 0.55 * shown, get("Cloud")
	rays.Intensity = get("Rays") * shown
	tone.TintColor, tone.Saturation = Color3.new(1, 1, 1):Lerp(get("Tint"), shown), get("Color") * shown
	Gait.sky = `видно {math.round(shown * 100)}%, час {math.round(Lighting.ClockTime * 10) / 10}, дымка {math.round(air.Density * 100) / 100} {air.Color:ToHex()}, облака {clouds.Color:ToHex()}, сияние {math.round(air.Glare * 10) / 10}`
end)
