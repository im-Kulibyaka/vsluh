--!strict
-- Монстр «Жало» на устройстве владельца: летит туда, куда смотрит камера (обычный джойстик ходьбы), сам берёт на прицел ближайшего
-- впереди, а кнопка «ПРОНЗИТЬ» бросает его в цель: рывок доворачивает за ней, шип входит в тело, и жало отлетает назад.
-- Крыльями машет каждое устройство само. Тело и урон: live/stinger.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Report = require(script.Parent:WaitForChild("Gait")) :: any
local player = Players.LocalPlayer
local SEEK, CONE = 150, 0.45 -- на сколько шагов берёт на прицел и насколько в стороне от взгляда
local BODY = 1.3 -- радиус тела для столкновений

local mark: Highlight? = nil
local target: Model? = nil
local sought, rest = 0, 0
local loyal = 0 -- до какого времени держит уколотую цель, даже если она ушла из-под взгляда
local dash: { model: Model, began: number, hit: number?, away: Vector3 }? = nil
local pace, seen = Vector3.zero, "-"
local controls: any = nil

local solid = RaycastParams.new()
solid.RespectCanCollide, solid.IgnoreWater = true, true
pcall(function()
	solid.CollisionGroup = "Beasts" -- сквозь деревья, как и остальные монстры
end)

local function trunk(model: Model): BasePart?
	return (model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model:FindFirstChild("HumanoidRootPart")) :: any
end
local function alive(model: Instance): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return model ~= player.Character and humanoid ~= nil and humanoid.Health > 0 and model:FindFirstChild("HumanoidRootPart") ~= nil
end
local function seek(root: BasePart, look: Vector3)
	if dash or os.clock() - sought < 0.15 then
		return
	end
	sought = os.clock()
	local best, near = nil, SEEK
	local bodies: { Instance } = {}
	for _, model in workspace:GetChildren() do
		if model:IsA("Model") and model:FindFirstChildOfClass("Humanoid") then
			table.insert(bodies, model)
			local part = if alive(model) then trunk(model) else nil
			if part then
				local way = part.Position - root.Position
				local mine = model == target and os.clock() < loyal and way.Magnitude < 70
				if mine then
					best, near = model, 0
				elseif way.Magnitude < near and way.Unit:Dot(look) > CONE then
					best, near = model, way.Magnitude
				end
			end
		end
	end
	solid.FilterDescendantsInstances = bodies
	target = best :: Model?
	if not mark then
		local light = Instance.new("Highlight")
		light.Name, light.FillTransparency, light.OutlineColor = "StingMark", 1, Color3.fromRGB(255, 40, 30)
		light.Parent = player:WaitForChild("PlayerGui")
		mark = light
	end
	(mark :: Highlight).Adornee = target
end
local function stab()
	if target and target.Parent and not dash and os.clock() > rest then
		dash = { model = target, began = os.clock(), hit = nil, away = Vector3.zero }
	end
end

RunService:BindToRenderStep("Stinger", Enum.RenderPriority.Camera.Value + 2, function(delta: number)
	local character, camera = player.Character, workspace.CurrentCamera
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local motor = root and root:FindFirstChild("StingFly") :: LinearVelocity?
	local turn = root and root:FindFirstChild("StingTurn") :: AlignOrientation?
	if not root or not motor or not turn or not camera then
		if mark then
			mark:Destroy()
			mark, target, dash, pace = nil, nil, nil, Vector3.zero
		end
		return
	end
	if not controls then
		local module = player:WaitForChild("PlayerScripts"):FindFirstChild("PlayerModule")
		controls = module and (require :: any)(module):GetControls()
	end
	-- Скорость, рывок и длину шипа задаёт live/stinger.luau
	local SPEED, DASH, TIP = motor:GetAttribute("Speed") :: any or 95, motor:GetAttribute("Dash") :: any or 240, motor:GetAttribute("Tip") :: any or 4.2
	local look = camera.CFrame.LookVector
	seek(root, look)
	local stick = if controls then controls:GetMoveVector() else Vector3.zero
	local goal = camera.CFrame:VectorToWorldSpace(stick) * SPEED
	local face = if goal.Magnitude > 5 then goal.Unit:Lerp(look, 0.5) else look
	local now = dash
	if now then
		local part = trunk(now.model)
		local since = os.clock() - now.began
		if now.hit then -- вошёл: миг держится в теле, потом отлетает
			local after = os.clock() - now.hit
			goal = if after < 0.16 then Vector3.zero else now.away * 75
			face = -now.away
			pace = goal
			if after > 0.42 then
				dash, rest, loyal = nil, os.clock() + 0.6, os.clock() + 4
			end
		elseif not part or not alive(now.model) or since > 2.2 then
			dash = nil
		else
			local way = part.Position + part.AssemblyLinearVelocity * 0.05 - root.Position
			face = way.Unit
			goal = if since < 0.16 then -way.Unit * 22 else way.Unit * DASH -- короткий замах назад
			pace = goal
			if since > 0.16 and way.Magnitude < TIP + DASH * delta then
				now.hit, now.away = os.clock(), -(way.Unit) + Vector3.new(0, 0.1, 0)
				seen = `{now.model.Name} за {math.round(since * 100) / 100} с`
				local remotes = ReplicatedStorage:FindFirstChild("Remotes")
				local remote = remotes and remotes:FindFirstChild("Sting")
				if remote then
					(remote :: RemoteEvent):FireServer(now.model)
				end
			end
		end
	end
	if not dash then
		pace = pace:Lerp(goal, math.min(delta * 6, 1))
	end
	-- В землю и стены не влетает, а скользит вдоль них
	local move = pace
	for _ = 1, 2 do
		if move.Magnitude > 0.5 then
			local hit = workspace:Spherecast(root.Position - move.Unit * 0.4, BODY, move.Unit * (move.Magnitude * 0.05 + 0.8), solid)
			if hit and move:Dot(hit.Normal) < 0 then
				move -= hit.Normal * move:Dot(hit.Normal)
			end
		end
	end
	local clock = os.clock()
	motor.VectorVelocity = move + (if dash then Vector3.zero else Vector3.new(math.sin(clock * 2.3), math.sin(clock * 3.7) * 1.4, math.cos(clock * 1.9)))
	turn.CFrame = CFrame.lookAlong(Vector3.zero, if face.Magnitude > 0.05 then face.Unit else look)
	Report.sting = `цель {if target then target.Name else "нет"}, рывок {dash ~= nil}, скорость {math.round(root.AssemblyLinearVelocity.Magnitude)}, укол {seen}`
end)

-- Крылья всех таких монстров, которых видно
RunService.Heartbeat:Connect(function()
	for _, other in Players:GetPlayers() do
		local model = other.Character and other.Character:FindFirstChild("Stinger")
		for name, side in { LeftWing = 1, RightWing = -1 } do
			local wing = model and model:FindFirstChild(name)
			local weld, at = wing and wing:FindFirstChild("Hold") :: Weld?, wing and wing:GetAttribute("At") :: any
			if weld and at then
				-- машет вокруг места крепления у тела
				local base = Vector3.new(0, at.Position.Y, at.Position.Z)
				weld.C0 = CFrame.new(base) * CFrame.Angles(0, 0, (side :: any) * math.sin(os.clock() * 70) * 0.7) * CFrame.new(-base) * at
			end
		end
	end
end)

local function watch(item: Instance)
	if item.Name == "StingerStab" and item:IsA("GuiButton") then
		item.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				stab()
			end
		end)
	end
end
local gui = player:WaitForChild("PlayerGui")
gui.DescendantAdded:Connect(watch)
for _, item in gui:GetDescendants() do
	watch(item)
end
UserInputService.InputBegan:Connect(function(input, handled)
	if not handled and input.KeyCode == Enum.KeyCode.F then
		stab()
	end
end)
-- Приказ сервера вместо пальца, для проверок
player:GetAttributeChangedSignal("StingNow"):Connect(stab)
