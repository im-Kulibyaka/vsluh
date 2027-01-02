-- Мишени для проверки ударов: стоят и ходят перед пещерой, после гибели или броска возвращаются на место.
-- Ставит и убирает их кнопка «Мишени» в меню владельца; на новом сервере мишеней нет.
local api = ...
local Players = game:GetService("Players")
local STANDING, WALKING = 7, 5

local threads, models = {}, {} -- пока мишени стоят

local function ground(x, z)
	if workspace:GetAttribute("Map") == "rooms" then -- в середину клетки, не в стену
		if shared.ReadySpot then
			x, z = shared.ReadySpot(x, z)
		else
			x, z = math.round(x / 26) * 26, math.round(z / 26) * 26
		end
	end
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
	local home = ground(x, z)
	model.Parent = workspace
	models[model] = true
	if shared.Bodies then -- убитая обмякает и лежит (live/bodies.luau)
		task.spawn(shared.Bodies.watch, model)
	end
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
		models[model] = nil
		if shared.Bodies and model.Parent then
			shared.Bodies.leave(model)
		end
		model:Destroy()
	end
end

local function clear()
	for _, thread in threads do
		if coroutine.status(thread) ~= "dead" then
			task.cancel(thread)
		end
	end
	threads = {}
	for model in models do
		model:Destroy() -- схваченную или захваченную мишень монстр при этом отпускает сам
	end
	models = {}
	workspace:SetAttribute("TargetsOn", nil)
end
local function place()
	clear()
	workspace:SetAttribute("TargetsOn", true)
	for index = 1, STANDING do
		if index ~= 4 or workspace:GetAttribute("Map") ~= "fields" then -- на полях среднюю владелец убрал
			table.insert(threads, task.spawn(keep, (index - 4) * 16, -135 - math.abs(index - 4) * 5, false))
		end
	end
	for index = 1, WALKING do
		table.insert(threads, task.spawn(keep, (index - 3) * 34, -190, true))
	end
end
local last = 0
api.onInput(function(player, kind, value)
	if player.UserId == game.CreatorId and kind == "button" and value == "TargetsToggle" and os.clock() - last > 0.4 then
		last = os.clock()
		if workspace:GetAttribute("TargetsOn") then
			clear()
		else
			place()
		end
	end
end)
api.connect(workspace:GetAttributeChangedSignal("CleanAt"), clear) -- общая очистка: restart.luau
api.onStop(function()
	shared.TargetsBack = if workspace:GetAttribute("TargetsOn") then os.clock() else nil
	clear()
end)
if os.clock() - (shared.TargetsBack or -99) < 10 then -- скрипт обновили при стоящих мишенях: ставим снова
	task.defer(place)
end
return "Кнопка мишеней готова"
