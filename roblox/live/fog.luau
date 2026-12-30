-- Плотный туман, видимый и ночью: обычный туман Lighting с заданным цветом и дымка вокруг игроков.
-- Atmosphere не подходит: ночью она чернеет, а FogEnd при ней не действует.
local api = ...
local Lighting = game:GetService("Lighting")
local COLOR = Color3.fromRGB(112, 118, 130)

local before = { FogStart = Lighting.FogStart, FogEnd = Lighting.FogEnd, FogColor = Lighting.FogColor }
api.onStop(function()
	for name, value in before do
		Lighting[name] = value
	end
end)
for _, item in Lighting:GetChildren() do
	if item:IsA("Atmosphere") or item:IsA("Sky") then
		item.Parent = nil
		api.onStop(function()
			item.Parent = Lighting
		end)
	end
end
local sky = Instance.new("Sky")
sky.StarCount = 0
sky.CelestialBodiesShown = false
api.add(sky, Lighting)
Lighting.FogColor = COLOR
Lighting.FogStart = 0
Lighting.FogEnd = 55

local function mist(character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	local cloud = Instance.new("Part")
	cloud.Name = "Mist"
	cloud.Size = Vector3.new(80, 14, 80)
	cloud.Transparency = 1
	cloud.CanCollide, cloud.CanQuery, cloud.CanTouch = false, false, false
	cloud.Massless = true
	cloud.CFrame = root.CFrame * CFrame.new(0, 3, 0)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(COLOR)
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new(16, 24)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.8),
		NumberSequenceKeypoint.new(0.75, 0.8), NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(6, 9)
	emitter.Rate = 35
	emitter.Speed = NumberRange.new(0.5, 2)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-8, 8)
	emitter.Parent = cloud
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, cloud
	weld.Parent = cloud
	api.add(cloud, character)
end
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, mist)
	if player.Character then
		mist(player.Character)
	end
end)
return "Туман переделан"
