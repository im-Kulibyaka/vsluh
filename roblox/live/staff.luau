-- TechnoWizard Staff: родной скрипт гира сломан (Roblox убрал функцию, которая ему нужна), catalog.luau его вынимает,
-- а молнию бьём здесь. Коснуться и держать: молния тянется к ближайшему врагу впереди, и чем дольше, тем больнее.
local api = ...
local GEAR = 718245473
local RANGE, CONE, TICK = 70, 0.55, 0.1
local LEAST, MOST = 1.2, 6 -- секунд: от короткого касания и самое долгое
local WEAK, STRONG = 1.5, 7 -- урон за удар в начале и через GROW секунд
local GROW, REST, BENDS = 3, 0.4, 9
local COLORS = { Color3.fromRGB(90, 235, 255), Color3.fromRGB(215, 250, 255) }

local function find(character, root)
	local best, nearest = nil, RANGE
	local way = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	for _, humanoid in workspace:QueryDescendants("Humanoid") do
		local model = humanoid.Parent
		local body = model:FindFirstChild("HumanoidRootPart")
		if model ~= character and body and humanoid.Health > 0 then
			local gap = body.Position - root.Position
			local flat = gap * Vector3.new(1, 0, 1)
			if gap.Magnitude < nearest and (flat.Magnitude < 4 or flat.Unit:Dot(way.Unit) > CONE) then
				local params = RaycastParams.new()
				params.FilterDescendantsInstances = { character, model }
				params.RespectCanCollide = true
				if not workspace:Raycast(root.Position, gap, params) then
					best, nearest = { humanoid = humanoid, body = body, model = model }, gap.Magnitude
				end
			end
		end
	end
	return best
end

local function bolt() -- ломаная из светящихся палочек, меняется каждый миг
	local folder = Instance.new("Folder")
	folder.Name = "StaffBolt"
	local sticks = {}
	for index = 1, BENDS do
		local stick = Instance.new("Part")
		stick.Anchored, stick.CanCollide, stick.CanQuery, stick.CanTouch, stick.CastShadow = true, false, false, false, false
		stick.Material, stick.Color, stick.Transparency = Enum.Material.Neon, COLORS[index % 2 + 1], 0.1
		stick.Size = Vector3.new(0.2, 0.2, 1)
		stick.Parent = folder
		sticks[index] = stick
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = COLORS[1], 18, 4
	light.Parent = sticks[BENDS]
	folder.Parent = workspace
	return folder, function(from, to)
		local last, spread = from, math.min((to - from).Magnitude * 0.09, 3)
		for index, stick in sticks do
			local point = from:Lerp(to, index / BENDS)
			if index < BENDS then
				point += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * spread
			end
			local size = (point - last).Magnitude
			if size > 0.05 then
				stick.Size = Vector3.new(0.2, 0.2, size)
				stick.CFrame = CFrame.lookAt((last + point) / 2, point)
			end
			last = point
		end
	end
end

local wired = setmetatable({}, { __mode = "k" })
local function wire(player, tool)
	local handle = tool:FindFirstChild("Handle")
	if wired[tool] or not handle then
		return
	end
	wired[tool] = true
	local held, busy = false, false
	local function able()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		return humanoid and humanoid.Health > 0 and tool.Parent == character and not player:GetAttribute("IsMonster")
	end
	local function cast()
		local character = player.Character
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		local folder, draw = bolt()
		local hum, zap = handle:FindFirstChild("Lightning"), handle:FindFirstChild("Zap")
		if hum then
			hum.Looped = true
			hum:Play()
		end
		local began, target, onto = os.clock(), nil, 0 -- onto: сколько уже держим эту цель
		pcall(function()
			while able() and root.Parent and os.clock() - began < MOST and (held or os.clock() - began < LEAST) do
				local now = find(character, root)
				if not now or not target or now.model ~= target.model then
					onto = 0
					if now and zap then
						zap:Play()
					end
				end
				target = now
				local from = (handle.CFrame * CFrame.new(0, handle.Size.Y / 2, 0)).Position
				if target then
					onto += TICK
					draw(from, target.body.Position + Vector3.new(0, target.body.Size.Y * 0.2, 0))
					target.humanoid:TakeDamage(WEAK + (STRONG - WEAK) * math.min(onto / GROW, 1))
				else
					local params = RaycastParams.new()
					params.FilterDescendantsInstances = { character }
					local way = root.CFrame.LookVector * 28
					local hit = workspace:Raycast(from, way, params)
					draw(from, if hit then hit.Position else from + way)
				end
				task.wait(TICK)
			end
		end)
		if hum then
			hum:Stop()
		end
		folder:Destroy()
	end
	api.connect(tool.Activated, function()
		held = true
		if busy or not able() then
			return
		end
		busy = true
		cast()
		task.wait(REST)
		busy = false
	end)
	api.connect(tool.Deactivated, function()
		held = false
	end)
	api.connect(tool.Unequipped, function()
		held = false
	end)
end

api.eachPlayer(function(player)
	local function watch(character)
		local function check(item)
			if item:IsA("Tool") and item:GetAttribute("GearId") == GEAR then
				wire(player, item)
			end
		end
		api.connect(character.ChildAdded, check) -- посох взяли в руку
		for _, item in character:GetChildren() do
			check(item)
		end
	end
	api.connect(player.CharacterAdded, watch)
	if player.Character then
		watch(player.Character)
	end
end)
return "Посох бьёт молнией"
