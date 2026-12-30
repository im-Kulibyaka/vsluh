-- Стена с предметами: нажатие на плитку выдаёт предмет. Все предметы созданы Roblox.
local api = ...
local InsertService = game:GetService("InsertService")

local gears = {
	{ 125013769, "Linked Sword" }, { 16641274, "Illumina" }, { 12187348, "Ronin Katana" }, { 18776718, "Golden Katana" },
	{ 21294489, "Jade Katana" }, { 168141301, "Ice Dragon Slayer" }, { 11452821, "Claymore" }, { 45177979, "Sledge Hammer" },
	{ 32356064, "Rocket Launcher" }, { 90718505, "Exponential Rocket" }, { 212296936, "Red Hyperlaser" }, { 97885508, "General's .45" },
	{ 11563251, "Fuse Bomb" }, { 11999247, "Subspace Tripmine" }, { 11377306, "Silver Ninja Star" }, { 53623295, "Web Blaster" },
	{ 16688968, "Gravity Coil" }, { 99119158, "Speed Coil" }, { 225921000, "Rainbow Carpet" }, { 34870758, "Wormhole Tunneler" },
	{ 99119240, "Crimson Periastron" }, { 127506105, "Korblox Staff" }, { 83021197, "RC Tank" }, { 119917513, "Instant Treehouse" },
	{ 212641536, "Golden Boombox" }, { 34399428, "Confetti Cannon" }, { 16969792, "Resize Tool" }, { 18474459, "Paint Bucket" },
	{ 78730532, "Body Swap Potion" }, { 11419319, "Healing Potion" }, { 10472779, "Bloxy Cola" }, { 22787248, "Watermelon" },
}
local COLUMNS, STEP = 8, 5.5
local rows = math.ceil(#gears / COLUMNS)
local width, height = COLUMNS * STEP + 1.5, rows * STEP + 5

local root = api.player("Bogdan1910201102").Character.HumanoidRootPart
local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
local feet = Vector3.new(root.Position.X, 0, root.Position.Z)
local center = feet + look * 28 + Vector3.new(0, height / 2, 0)
local wall = CFrame.lookAt(center, center - look) -- лицом к игроку

local model = Instance.new("Model")
model.Name = "GearWall"
local function part(size, cframe, color, material)
	local item = Instance.new("Part")
	item.Anchored = true
	item.Size = size
	item.CFrame = cframe
	item.Color = Color3.fromHex(color)
	item.Material = material
	item.TopSurface = Enum.SurfaceType.Smooth
	item.BottomSurface = Enum.SurfaceType.Smooth
	item.Parent = model
	return item
end
local function surface(target, pixels)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixels
	gui.LightInfluence = 0 -- видно и ночью
	gui.Parent = target
	return gui
end
local function label(parent, text, size, position)
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Font = Enum.Font.GothamBold
	item.TextScaled = true
	item.TextColor3 = Color3.new(1, 1, 1)
	item.Text = text
	item.Size = size
	item.Position = position
	item.Parent = parent
end

part(Vector3.new(width, height, 1), wall, "#20222E", Enum.Material.SmoothPlastic)
part(Vector3.new(width + 1, 0.6, 1.6), wall * CFrame.new(0, height / 2, 0), "#7C5CFF", Enum.Material.Neon)
local title = part(Vector3.new(width - 2, 3, 0.2), wall * CFrame.new(0, height / 2 - 2.2, -0.6), "#20222E", Enum.Material.SmoothPlastic)
label(surface(title, 30), "Нажмите на предмет, чтобы взять", UDim2.fromScale(1, 0.8), UDim2.fromScale(0, 0.1))

local ready: { [number]: Tool } = {}
local lastTake = {}
for index, gear in gears do
	local id, name = gear[1], gear[2]
	local column, row = (index - 1) % COLUMNS, (index - 1) // COLUMNS
	local x = ((COLUMNS - 1) / 2 - column) * STEP -- слева направо для смотрящего
	local y = height / 2 - 4.3 - STEP / 2 - row * STEP
	local tile = part(Vector3.new(5, 5, 0.6), wall * CFrame.new(x, y, -0.8), "#343848", Enum.Material.SmoothPlastic)
	tile.Name = name
	local gui = surface(tile, 40)
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Image = `rbxthumb://type=Asset&id={id}&w=150&h=150`
	image.ScaleType = Enum.ScaleType.Fit
	image.Size = UDim2.fromScale(0.9, 0.74)
	image.Position = UDim2.fromScale(0.05, 0.03)
	image.Parent = gui
	label(gui, name, UDim2.fromScale(0.94, 0.18), UDim2.fromScale(0.03, 0.79))

	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 60
	click.Parent = tile
	api.connect(click.MouseClick, function(player)
		local tool = ready[id]
		local backpack = player:FindFirstChildOfClass("Backpack")
		local character = player.Character
		if not tool or not backpack or os.clock() - (lastTake[player] or 0) < 0.3 then
			return
		end
		if backpack:FindFirstChild(tool.Name) or (character and character:FindFirstChild(tool.Name)) then
			return -- такой уже есть
		end
		lastTake[player] = os.clock()
		tool:Clone().Parent = backpack
		tile.Color = Color3.fromHex("#2FA866")
		task.delay(0.4, function()
			tile.Color = Color3.fromHex("#343848")
		end)
	end)
end
api.add(model, workspace)

local left, failed = #gears, {}
for _, gear in gears do
	task.spawn(function()
		local ok, asset = pcall(InsertService.LoadAsset, InsertService, gear[1])
		local tool = ok and asset:FindFirstChildWhichIsA("Tool", true)
		if tool then
			tool.Parent = nil
			ready[gear[1]] = tool
		else
			table.insert(failed, gear[2])
		end
		left -= 1
	end)
end
local deadline = os.clock() + 15
while left > 0 and os.clock() < deadline do
	task.wait(0.1)
end
api.onStop(function()
	table.clear(ready)
end)
return `Стена стоит, предметов готово: {#gears - #failed - left} из {#gears}. Не загрузились: {if #failed > 0 then table.concat(failed, ", ") else "нет"}`
