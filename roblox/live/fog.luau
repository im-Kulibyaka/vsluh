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
Lighting.FogEnd = 32

-- Обычный туман не закрывает само небо, зато любая далёкая деталь полностью становится цвета тумана.
-- Поэтому вокруг карты стоит коробка: на её месте игрок видит сплошную пелену.
local shell = Instance.new("Model")
shell.Name = "FogShell"
local function side(size, position)
	local item = Instance.new("Part")
	item.Anchored = true
	item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow = false, false, false, false
	item.Size = size
	item.Position = position
	item.Color = COLOR
	item.Material = Enum.Material.SmoothPlastic
	item.Parent = shell
end
side(Vector3.new(2048, 4, 2048), Vector3.new(0, 600, 0))
for _, sign in { -1, 1 } do
	side(Vector3.new(4, 640, 2048), Vector3.new(1022 * sign, 290, 0))
	side(Vector3.new(2048, 640, 4), Vector3.new(0, 290, 1022 * sign))
end
api.add(shell, workspace)

local function cloud(name, size, puff, opacity, rate)
	local item = Instance.new("Part")
	item.Name = name
	item.Size = size
	item.Transparency = 1
	item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
	item.Massless = true
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(COLOR)
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new(puff, puff * 1.5)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 1 - opacity),
		NumberSequenceKeypoint.new(0.8, 1 - opacity), NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(6, 9)
	emitter.Rate = rate
	emitter.Speed = NumberRange.new(0.5, 2)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-8, 8)
	emitter.Parent = item
	return item
end

local function mist(character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	local near = cloud("Mist", Vector3.new(70, 14, 70), 16, 0.3, 40)
	near.CFrame = root.CFrame * CFrame.new(0, 3, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, near
	weld.Parent = near
	api.add(near, character)
	-- Густой слой на высоте 25-55: следует за игроком только по горизонтали.
	local high = cloud("HighMist", Vector3.new(90, 30, 90), 26, 0.55, 45)
	high.Anchored = true
	high.Position = Vector3.new(root.Position.X, 40, root.Position.Z)
	api.add(high, workspace)
	api.spawn(function()
		while root.Parent and character.Parent do
			-- выше слоя облако поднимается вместе с игроком, чтобы туман не кончался
			high.Position = Vector3.new(root.Position.X, math.max(40, root.Position.Y), root.Position.Z)
			task.wait(0.2)
		end
		high:Destroy()
	end)
end
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, mist)
	if player.Character then
		mist(player.Character)
	end
end)
return "Туман гуще, небо закрыто"
