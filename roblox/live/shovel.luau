-- Лопата каждому игроку: коснуться земли рядом и держать - копает туда, куда смотрит палец (src/client/Dig).
-- Можно прорыть ход в холме. Пещера не копается, монстры лопатой не пользуются.
local api = ...
local Debris = game:GetService("Debris")
local Land = require(game:GetService("ReplicatedStorage"):WaitForChild("Land", 5))
local terrain = workspace.Terrain
local NAME, REACH, WIDE, PAUSE = "Лопата", 19, 5.2, 0.42
local SOUNDS = { 9114083746, 9114083260, 9114083394, 9114083373, 9114083475 } -- Dirt Throws From Shovel, ProSoundEffects

local function part(tool, name, size, at, color, material)
	local item = Instance.new("Part")
	item.Name, item.Size, item.Color, item.Material = name, size, Color3.fromHex(color), material
	item.CanCollide, item.CanTouch, item.CanQuery, item.Massless = false, false, false, true
	item.TopSurface, item.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	item.CFrame = at
	local handle = tool:FindFirstChild("Handle")
	if handle then
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = handle, item
		weld.Parent = item
	end
	item.Parent = tool
	return item
end
local function give(player)
	local backpack = player:WaitForChild("Backpack", 10)
	local character = player.Character
	if not backpack or backpack:FindFirstChild(NAME) or character and character:FindFirstChild(NAME) then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name, tool.ToolTip, tool.CanBeDropped = NAME, "Коснитесь земли и держите, чтобы копать", false
	tool:SetAttribute("Dig", REACH)
	-- Черенок вдоль Z, лезвие впереди
	local wood, iron = Enum.Material.Wood, Enum.Material.Metal
	part(tool, "Handle", Vector3.new(0.24, 0.24, 3.6), CFrame.identity, "#5B3F28", wood)
	part(tool, "Grip", Vector3.new(0.9, 0.22, 0.24), CFrame.new(0, 0, 1.85), "#4A3220", wood)
	part(tool, "Neck", Vector3.new(0.3, 0.3, 0.6), CFrame.new(0, 0, -1.95), "#4B4E55", iron)
	part(tool, "Blade", Vector3.new(1.05, 0.1, 1.2), CFrame.new(0, 0, -2.75), "#6A6E76", iron)
	for _, side in { 0, 1 } do -- острый конец из двух клиньев
		local tip = Instance.new("WedgePart")
		tip.Name, tip.Size, tip.Color, tip.Material = "Tip", Vector3.new(0.1, 0.52, 0.5), Color3.fromHex("#6A6E76"), iron
		tip.CanCollide, tip.CanTouch, tip.CanQuery, tip.Massless = false, false, false, true
		tip.CFrame = CFrame.new(0, 0, -3.6) * CFrame.Angles(0, 0, if side == 0 then math.pi / 2 else -math.pi / 2) * CFrame.new(0, 0.26, 0)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = tool.Handle, tip
		weld.Parent = tip
		tip.Parent = tool
	end
	tool.Grip = CFrame.new(0, 0, 0.7) * CFrame.Angles(math.rad(-20), 0, 0)
	tool.Equipped:Connect(function()
		if player:GetAttribute("IsMonster") then
			task.defer(function()
				if tool.Parent == player.Character and player:FindFirstChild("Backpack") then
					tool.Parent = player.Backpack
				end
			end)
		end
	end)
	api.add(tool, backpack)
end

local COLORS = {
	[Enum.Material.Rock] = Color3.fromRGB(88, 84, 82), [Enum.Material.Slate] = Color3.fromRGB(66, 67, 74), [Enum.Material.Basalt] = Color3.fromRGB(44, 44, 50),
}
local function crumbs(at, back, color)
	local spot = Instance.new("Part")
	spot.Name, spot.Anchored, spot.Transparency, spot.Size = "DigDust", true, 1, Vector3.new(1, 1, 1)
	spot.CanCollide, spot.CanTouch, spot.CanQuery = false, false, false
	spot.CFrame = CFrame.lookAlong(at, back)
	local dust = Instance.new("ParticleEmitter")
	dust.Texture, dust.Color, dust.LightInfluence = "rbxasset://textures/particles/smoke_main.dds", ColorSequence.new(color), 1
	dust.Size, dust.Transparency = NumberSequence.new(0.7, 2.6), NumberSequence.new(0.35, 1)
	dust.Lifetime, dust.Speed, dust.SpreadAngle = NumberRange.new(0.5, 0.9), NumberRange.new(5, 11), Vector2.new(35, 35)
	dust.Acceleration, dust.EmissionDirection, dust.Enabled = Vector3.new(0, -16, 0), Enum.NormalId.Front, false
	dust.Parent = spot
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Volume, sound.RollOffMaxDistance, sound.PlaybackSpeed = `rbxassetid://{SOUNDS[math.random(#SOUNDS)]}`, 0.8, 90, 0.95 + math.random() * 0.2
	sound.Parent = spot
	spot.Parent = workspace
	sound:Play()
	task.delay(0.05, function() -- только что созданный источник частиц телефон ещё не знает
		dust:Emit(14)
	end)
	Debris:AddItem(spot, 3)
end

-- Где копали: шары складываются в норы, их показывает ESP (monster.luau), а очищает grass.luau, когда строит землю заново
local ServerStorage = game:GetService("ServerStorage")
local zones = ServerStorage:FindFirstChild("DigZones") or Instance.new("Folder")
zones.Name, zones.Parent = "DigZones", ServerStorage
local MANY = 400
local function remember(player, center)
	local nearest, gap = nil, 14
	for _, zone in zones:GetChildren() do
		local away = (zone:GetAttribute("At") - center).Magnitude
		if away < gap then
			nearest, gap = zone, away
		end
	end
	if nearest and gap < 3 and nearest:GetAttribute("Who") == player.DisplayName then
		return -- здесь уже отмечено
	end
	local all = zones:GetChildren()
	if #all >= MANY then
		all[1]:Destroy()
	end
	local zone = Instance.new("Configuration")
	zone:SetAttribute("At", center)
	zone:SetAttribute("Wide", WIDE)
	zone:SetAttribute("Who", player.DisplayName)
	-- Соседние шары того же игрока - одна нора с одной подписью
	local same = nearest and nearest:GetAttribute("Who") == player.DisplayName
	zone:SetAttribute("Hole", if same then nearest:GetAttribute("Hole") else game:GetService("HttpService"):GenerateGUID(false))
	zone.Parent = zones
end

local last = {}
local function dig(player, point)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = character and character:FindFirstChild(NAME)
	if not root or not tool or not humanoid or humanoid.Health <= 0 or player:GetAttribute("IsMonster") or os.clock() - (last[player] or 0) < PAUSE then
		return
	end
	local gap = point - root.Position
	if gap.Magnitude > REACH + 3 or gap.Magnitude < 0.1 then
		return
	end
	last[player] = os.clock()
	local move = Instance.new("StringValue") -- по этому значению стандартный Animate играет взмах
	move.Name, move.Value = "toolanim", "Slash"
	move.Parent = tool
	Debris:AddItem(move, 1)
	local center = point + gap.Unit * 2.6
	-- Стены и пол пещеры целы
	local near = Land.hollow(center.X, math.max(center.Y, Land.GROUND + 4), center.Z)
	if center.X ^ 2 + center.Z ^ 2 < (Land.CAVE + 20) ^ 2 and center.Y > Land.GROUND - 20 and near < WIDE + 7 then
		return
	end
	local cell = Vector3.new(center.X // 4, center.Y // 4, center.Z // 4) * 4
	local kinds = terrain:ReadVoxels(Region3.new(cell, cell + Vector3.one * 4), 4)
	if kinds[1][1][1] == Enum.Material.Water then
		return -- воду не копаем
	end
	terrain:FillBall(center, WIDE, Enum.Material.Air)
	remember(player, center)
	crumbs(point, -gap.Unit, COLORS[kinds[1][1][1]] or Color3.fromRGB(74, 58, 44))
end
api.onInput(function(player, kind, _, position)
	if kind == "dig" and position then
		dig(player, position)
	end
end)
api.connect(game:GetService("Players").PlayerRemoving, function(player)
	last[player] = nil
end)
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, function()
		task.wait(0.5)
		give(player)
	end)
	if player.Character then
		give(player)
	end
end)
return "Лопаты розданы"
