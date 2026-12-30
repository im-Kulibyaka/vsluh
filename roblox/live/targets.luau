-- Мишени для проверки ударов: стоят и ходят перед пещерой, после гибели или броска возвращаются на место.
local api = ...
local Players = game:GetService("Players")
local STANDING, WALKING = 7, 5

local function ground(x, z)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain, workspace.Baseplate }
	local hit = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -400, 0), params)
	return if hit then hit.Position else Vector3.new(x, 3, z)
end

local function make(x, z)
	local look = Instance.new("HumanoidDescription")
	local main, limbs = Color3.fromRGB(196, 40, 34), Color3.fromRGB(235, 235, 235)
	look.HeadColor, look.TorsoColor = limbs, main
	look.LeftArmColor, look.RightArmColor, look.LeftLegColor, look.RightLegColor = limbs, limbs, main, main
	local model = Players:CreateHumanoidModelFromDescriptionAsync(look, Enum.HumanoidRigType.R15)
	model.Name = "Мишень"
	local humanoid = model.Humanoid
	humanoid.WalkSpeed = 10
	humanoid.BreakJointsOnDeath = true
	local home = ground(x, z)
	api.add(model, workspace)
	model:PivotTo(CFrame.new(home + Vector3.new(0, 4, 0)))
	return model, humanoid, home
end

local function keep(x, z, walks)
	while true do
		local model, humanoid, home = make(x, z)
		local away = 0
		while model.Parent and humanoid.Health > 0 do
			task.wait(1)
			local root = model:FindFirstChild("HumanoidRootPart")
			if not root then
				break
			end
			if walks and not model:GetAttribute("Possessed") and not humanoid.PlatformStand and math.random() < 0.4 then
				humanoid:MoveTo(home + Vector3.new(math.random(-18, 18), 0, math.random(-18, 18)))
			end
			-- Отбросили далеко: через несколько секунд на место
			away = if (root.Position - home).Magnitude > 40 and not humanoid.PlatformStand and not model:GetAttribute("Possessed") then away + 1 else 0
			if away > 5 then
				model:PivotTo(CFrame.new(home + Vector3.new(0, 4, 0)))
				humanoid.Health = humanoid.MaxHealth
			end
		end
		task.wait(3)
		model:Destroy()
	end
end

for index = 1, STANDING do
	api.spawn(function()
		keep((index - 4) * 16, -135 - math.abs(index - 4) * 5, false)
	end)
end
for index = 1, WALKING do
	api.spawn(function()
		keep((index - 3) * 34, -190, true)
	end)
end
return `Мишени: {STANDING} стоят, {WALKING} ходят`
