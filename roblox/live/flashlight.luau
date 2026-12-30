-- Фонарик вместо всех предметов. Нажатие включает и выключает свет, после возрождения выдаётся снова.
local api = ...
local player = api.player("Bogdan1910201102")

for _, place in { player:FindFirstChildOfClass("StarterGear"), player:FindFirstChildOfClass("Backpack"), player.Character } do
	for _, item in place:GetChildren() do
		if item:IsA("Tool") or item:IsA("HopperBin") then
			item:Destroy()
		end
	end
end

local function part(name, size, color, material)
	local item = Instance.new("Part")
	item.Name = name
	item.Size = size
	item.Color = Color3.fromHex(color)
	item.Material = material
	item.CanCollide = false
	item.Massless = true
	return item
end

local function give()
	local tool = Instance.new("Tool")
	tool.Name = "Фонарик"
	tool.ToolTip = "Нажмите, чтобы включить или выключить"
	tool.CanBeDropped = false
	local handle = part("Handle", Vector3.new(0.4, 0.4, 1.6), "#2B2D36", Enum.Material.Metal)
	handle.Parent = tool
	local lens = part("Lens", Vector3.new(0.6, 0.6, 0.3), "#FFF3C4", Enum.Material.Neon)
	lens.CFrame = handle.CFrame * CFrame.new(0, 0, -0.9)
	lens.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = handle, lens
	weld.Parent = handle
	local beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Front
	beam.Range, beam.Angle, beam.Brightness = 60, 60, 8
	beam.Color = Color3.fromHex("#FFF3C4")
	beam.Shadows = true
	beam.Parent = lens
	local glow = Instance.new("PointLight")
	glow.Range, glow.Brightness = 10, 0.8
	glow.Color = beam.Color
	glow.Parent = lens
	tool.Activated:Connect(function()
		beam.Enabled = not beam.Enabled
		glow.Enabled = beam.Enabled
		lens.Material = if beam.Enabled then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end)
	api.add(tool, player:WaitForChild("Backpack"))
	return tool
end

api.connect(player.CharacterAdded, function()
	task.wait(0.5)
	give()
end)
local tool = give()
local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
if humanoid then
	humanoid:EquipTool(tool) -- сразу в руку
end
return "Фонарик выдан"
