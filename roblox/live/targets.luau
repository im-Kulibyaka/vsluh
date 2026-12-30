-- 30 мишеней равномерно по всей карте. У каждой 100 HP; убитая появляется снова через 5 секунд.
local api = ...
local Players = game:GetService("Players")
local COLUMNS, ROWS, EDGE = 6, 5, 900

local look = Instance.new("HumanoidDescription")
local RED, WHITE = Color3.fromRGB(190, 45, 40), Color3.fromRGB(235, 235, 235)
look.HeadColor, look.TorsoColor = WHITE, RED
look.LeftArmColor, look.RightArmColor, look.LeftLegColor, look.RightLegColor = WHITE, WHITE, RED, RED
local sample = Players:CreateHumanoidModelFromDescriptionAsync(look, Enum.HumanoidRigType.R15)
sample.HumanoidRootPart.Anchored = true -- стоят на месте и не нагружают физику

local running, current = true, {}
local function place(index, spot)
	local target = sample:Clone()
	target.Name = `Мишень {index}`
	target:PivotTo(spot)
	target.Parent = workspace
	current[index] = target
	target.Humanoid.Died:Once(function()
		task.wait(5)
		target:Destroy()
		if running then
			place(index, spot)
		end
	end)
end

local random = Random.new()
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain, workspace.Baseplate }
local stand = sample.Humanoid.HipHeight + sample.HumanoidRootPart.Size.Y / 2
local width, depth = 2 * EDGE / COLUMNS, 2 * EDGE / ROWS
for index = 1, COLUMNS * ROWS do
	local column, row = (index - 1) % COLUMNS, (index - 1) // COLUMNS
	-- Своя клетка у каждой, но место внутри неё случайное, чтобы не стояли рядами
	local x = -EDGE + (column + 0.5 + random:NextNumber(-0.3, 0.3)) * width
	local z = -EDGE + (row + 0.5 + random:NextNumber(-0.3, 0.3)) * depth
	local hit = workspace:Raycast(Vector3.new(x, 100, z), Vector3.new(0, -200, 0), params)
	local y = (if hit then hit.Position.Y else 10) + stand
	place(index, CFrame.new(x, y, z) * CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0))
	if index % 5 == 0 then
		task.wait(0.1)
	end
end

api.onStop(function()
	running = false
	for _, target in current do
		target:Destroy()
	end
	sample:Destroy()
end)
return `Мишеней: {#current}`
