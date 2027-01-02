-- Щит для названных игроков: пока он в руках и монстр спереди, удары не наносят урона. Сзади и сбоку бьют как обычно.
local api = ...
local OWNERS = { NIKILS_112232 = true }
local NAME, REACH = "Щит", 45
local Players = game:GetService("Players")

local function give(player)
	local backpack = player:WaitForChild("Backpack", 10)
	if not backpack or backpack:FindFirstChild(NAME) or (player.Character and player.Character:FindFirstChild(NAME)) then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name, tool.ToolTip, tool.CanBeDropped = NAME, "Держите лицом к монстру", false
	local handle
	local function part(name, size, cframe, color, material, shape)
		local item = Instance.new("Part")
		item.Name, item.Size, item.Color, item.Material = name, size, Color3.fromHex(color), material
		item.Shape, item.CanCollide, item.Massless, item.CFrame = shape or Enum.PartType.Block, false, true, cframe
		if handle then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = handle, item, item
		end
		item.Parent = tool
		return item
	end
	handle = part("Handle", Vector3.new(0.3, 1.2, 0.3), CFrame.new(), "#3A2A1C", Enum.Material.Wood)
	local face = CFrame.new(-0.9, 0, -0.45) * CFrame.Angles(0, math.rad(90), 0) -- круг смотрит вперёд
	part("Rim", Vector3.new(0.28, 4.4, 4.4), face, "#6B6E75", Enum.Material.Metal, Enum.PartType.Cylinder)
	part("Wood", Vector3.new(0.36, 3.9, 3.9), face, "#6B4728", Enum.Material.WoodPlanks, Enum.PartType.Cylinder)
	part("BandA", Vector3.new(3.9, 0.35, 0.44), CFrame.new(-0.9, 0, -0.45), "#6B6E75", Enum.Material.Metal)
	part("BandB", Vector3.new(0.35, 3.9, 0.44), CFrame.new(-0.9, 0, -0.45), "#6B6E75", Enum.Material.Metal)
	part("Boss", Vector3.new(1.1, 1.1, 1.1), CFrame.new(-0.9, 0, -0.5), "#8B8E96", Enum.Material.Metal, Enum.PartType.Ball)
	api.add(tool, backpack)
end

local guards = {}
local function guarded(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not character:FindFirstChild(NAME) then
		return false
	end
	for _, other in Players:GetPlayers() do
		local foe = other ~= player and other:GetAttribute("IsMonster") and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if foe then
			local way = (foe.Position - root.Position) * Vector3.new(1, 0, 1)
			if way.Magnitude < REACH and (way.Magnitude < 1 or way.Unit:Dot(root.CFrame.LookVector) > 0.3) then
				return true
			end
		end
	end
	return false
end
api.spawn(function()
	while true do
		task.wait(0.05)
		for name in OWNERS do
			local player = Players:FindFirstChild(name)
			local field = guards[name]
			if player and guarded(player) then
				if not field or field.Parent ~= player.Character then
					field = Instance.new("ForceField")
					field.Name, field.Visible, field.Parent = "ShieldGuard", false, player.Character
					guards[name] = field
				end
			elseif field then
				field:Destroy()
				guards[name] = nil
			end
		end
	end
end)
api.onStop(function()
	for _, field in guards do
		field:Destroy()
	end
end)

api.eachPlayer(function(player)
	if not OWNERS[player.Name] then
		return
	end
	api.connect(player.CharacterAdded, function()
		task.wait(0.5)
		give(player)
	end)
	if player.Character then
		give(player)
	end
end)
return "Щит выдан"
