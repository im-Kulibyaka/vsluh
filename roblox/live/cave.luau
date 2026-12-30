-- Костёр в пещере на месте появления. Саму пещеру вырезает grass.luau; пол на высоте 10.
local api = ...
local FLOOR = 10
local Players = game:GetService("Players")
local at = Vector3.new(0, FLOOR, -17)
local camp = Instance.new("Model")
camp.Name = "Campfire"
local random = Random.new(7)

local function part(size, cframe, color, material, shape)
	local item = Instance.new("Part")
	item.Anchored = true
	item.Shape = shape or Enum.PartType.Block
	item.Size, item.CFrame, item.Color, item.Material = size, cframe, color, material
	item.TopSurface, item.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	item.Parent = camp
	return item
end
-- Камни вокруг, поленья шалашом, угли
for index = 1, 11 do
	local place = CFrame.new(at) * CFrame.Angles(0, index / 11 * 2 * math.pi, 0) * CFrame.new(0, 0.3, -3.4)
	local size = Vector3.new(random:NextNumber(1.3, 1.9), random:NextNumber(0.9, 1.4), random:NextNumber(1.1, 1.6))
	local grey = random:NextInteger(70, 105)
	part(size, place * CFrame.Angles(random:NextNumber(-0.3, 0.3), random:NextNumber(0, 3), random:NextNumber(-0.3, 0.3)),
		Color3.fromRGB(grey, grey, grey + 4), Enum.Material.Slate)
end
for index = 1, 6 do
	part(Vector3.new(3.6, 0.6, 0.6),
		CFrame.new(at + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, index / 6 * 2 * math.pi, 0) * CFrame.new(1.1, 0, 0) * CFrame.Angles(0, 0, math.rad(-48)),
		Color3.fromRGB(74, 48, 30), Enum.Material.Wood, Enum.PartType.Cylinder)
end
local coals = part(Vector3.new(0.5, 4.2, 4.2), CFrame.new(at + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)),
	Color3.fromRGB(255, 96, 28), Enum.Material.Neon, Enum.PartType.Cylinder)
coals.Transparency = 0.25
-- Брёвна, чтобы сидеть у огня
for _, turn in { 90, -90 } do
	local log = part(Vector3.new(8, 1.8, 1.8), CFrame.new(at + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, math.rad(turn), 0) * CFrame.new(0, 0, -9),
		Color3.fromRGB(92, 62, 40), Enum.Material.Wood, Enum.PartType.Cylinder)
	log.Name = "Log"
end

local heart = part(Vector3.new(2, 1, 2), CFrame.new(at + Vector3.new(0, 1, 0)), Color3.new(), Enum.Material.SmoothPlastic)
heart.Transparency, heart.CanCollide, heart.CanQuery, heart.CanTouch = 1, false, false, false
local function emitter(properties)
	local item = Instance.new("ParticleEmitter")
	for name, value in properties do
		item[name] = value
	end
	item.Parent = heart
end
emitter({
	Texture = "rbxasset://textures/particles/fire_main.dds", LightEmission = 1, LightInfluence = 0, Rate = 38,
	Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 70, 20)),
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.6), NumberSequenceKeypoint.new(0.4, 2.2), NumberSequenceKeypoint.new(1, 0.4) }),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(1, 1) }),
	Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(4, 7), SpreadAngle = Vector2.new(9, 9),
	Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
})
emitter({ -- искры
	Texture = "rbxasset://textures/particles/sparkles_main.dds", LightEmission = 1, LightInfluence = 0, Rate = 9,
	Color = ColorSequence.new(Color3.fromRGB(255, 170, 70)), Size = NumberSequence.new(0.22, 0.05), Transparency = NumberSequence.new(0, 1),
	Lifetime = NumberRange.new(1.2, 2.4), Speed = NumberRange.new(5, 10), SpreadAngle = Vector2.new(22, 22), Drag = 1,
})
emitter({ -- дым
	Texture = "rbxasset://textures/particles/smoke_main.dds", LightInfluence = 1, Rate = 5, Color = ColorSequence.new(Color3.fromRGB(70, 68, 66)),
	Size = NumberSequence.new(2, 7), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.8), NumberSequenceKeypoint.new(1, 1) }),
	Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(4, 6), SpreadAngle = Vector2.new(12, 12),
})
local light = Instance.new("PointLight")
light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 150, 70), 55, 2.6, true
light.Parent = heart
local crackle = Instance.new("Sound")
crackle.SoundId = "rbxassetid://98383991515992" -- Knisterndes Kaminfeuer, лицензированная библиотека Roblox
crackle.Looped, crackle.Volume, crackle.RollOffMinDistance, crackle.RollOffMaxDistance = true, 0.7, 8, 90
crackle.Parent = heart
api.add(camp, workspace)
crackle:Play()

-- Внутри пещеры тумана нет: он начинается дальше выхода. Туман и дальность у каждого игрока свои.
-- Насколько игрок внутри (0..1), видно в его атрибуте CaveLevel; монстру зрение настраивает monster.luau.
local CLEAR, LIMIT = 90, 140 -- до какого расстояния чисто и где туман снова сплошной
local levels = {}
local function look(player)
	if player:GetAttribute("IsMonster") then
		return
	end
	local level, fog = levels[player] or 0, workspace:GetAttribute("FogAmount") or 0
	if level <= 0 or fog <= 0 then
		api.view(player, {})
		return
	end
	local shared = game:GetService("Lighting").FogEnd
	api.view(player, {
		FogStart = CLEAR * level, FogEnd = math.max(shared * (math.max(LIMIT, shared) / shared) ^ level, CLEAR * level + 1),
		HideParticles = if level > 0.3 then { "Mist", "HighMist" } else nil,
	})
end
local function inside(point)
	if point.Y > FLOOR + 45 or point.Y < FLOOR - 5 then
		return false
	end
	local hall = (point.X / 36) ^ 2 + (point.Z / 36) ^ 2 < 1
	return hall or (math.abs(point.X) < 17 and point.Z < 0 and point.Z > -84)
end
local function setLevel(player, level)
	levels[player] = level
	player:SetAttribute("CaveLevel", level)
	look(player)
end
api.spawn(function()
	while true do
		local delta = task.wait(0.1)
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local goal = if root and inside(root.Position) then 1 else 0
			local level = levels[player] or 0
			if level ~= goal then
				setLevel(player, level + math.clamp(goal - level, -delta / 1.5, delta / 1.5))
			end
		end
	end
end)
api.connect(Players.PlayerRemoving, function(player)
	levels[player] = nil
end)
api.connect(workspace:GetAttributeChangedSignal("FogAmount"), function()
	for player, level in levels do
		if level > 0 then
			look(player)
		end
	end
end)
api.eachPlayer(function(player)
	-- Монстр снова стал человеком: возвращаем зрение пещеры
	api.connect(player:GetAttributeChangedSignal("ViewAsk"), function()
		task.defer(look, player)
	end)
end)
api.onStop(function()
	for player in levels do
		if player.Parent then
			player:SetAttribute("CaveLevel", nil)
			if not player:GetAttribute("IsMonster") then
				api.view(player, {})
			end
		end
	end
end)

-- Roblox ставит появившегося игрока в толщу потолка: сразу переносим его на пол, лицом к костру.
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, function(character)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		local humanoid = character:WaitForChild("Humanoid", 10)
		while root and humanoid and player.Character == character and not character:IsDescendantOf(workspace) do
			task.wait()
		end
		if not root or not humanoid or player.Character ~= character then
			return
		end
		task.wait()
		local place = Vector3.new(random:NextNumber(-5, 5), FLOOR + humanoid.HipHeight + root.Size.Y / 2 + 0.2, random:NextNumber(-3, 5))
		character:PivotTo(CFrame.lookAt(place, Vector3.new(at.X, place.Y, at.Z)))
		setLevel(player, 1)
	end)
end)

api.spawn(function()
	local TweenService = game:GetService("TweenService")
	while true do -- огонь мерцает
		local time = random:NextNumber(0.12, 0.3)
		TweenService:Create(light, TweenInfo.new(time), { Brightness = random:NextNumber(2, 3.2), Range = random:NextNumber(50, 58) }):Play()
		task.wait(time)
	end
end)
return "Костёр горит"
