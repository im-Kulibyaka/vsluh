--!strict
-- Граплер: касание цепляет крюк и тянет игрока к этому месту. К ветви дерева подтягивает так, что игрок встаёт на неё сверху.
-- Держится, пока не прыгнешь или не коснёшься экрана снова. Предмет и верёвка: live/grapple.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Report = require(script.Parent:WaitForChild("Gait")) :: any
local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Input") :: RemoteEvent
local SPEED = 85

type Pull = { goal: Vector3, motor: LinearVelocity, grip: Attachment, name: string, limb: BasePart?, began: number, slow: number, there: boolean }
local pull: Pull? = nil
local touched: Vector3? = nil -- последнее касание экрана

local function release(hop: boolean)
	local now = pull
	if not now then
		return
	end
	pull = nil
	now.motor:Destroy()
	now.grip:Destroy()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hop and root then
		root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X * 0.5, 42, root.AssemblyLinearVelocity.Z * 0.5)
	end
	local limb = now.limb
	if limb then
		limb.CanCollide = true
	end
	remote:FireServer("unhook", "")
end

local function hookTo(at: Vector3, normal: Vector3, item: BasePart)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	release(false)
	local feet = root.Size.Y / 2 + humanoid.HipHeight
	local limb: BasePart? = nil
	local goal = at + normal * 2.2 + Vector3.new(0, if normal.Y > 0.5 then feet - 1.5 else 0, 0)
	if item.Name == "Limb" then -- ветвь: сквозь неё и встать сверху
		limb = item
		local along = math.clamp(item.CFrame:PointToObjectSpace(at).X, -item.Size.X / 2 + 4, item.Size.X / 2 - 2)
		goal = item.CFrame * Vector3.new(along, item.Size.Y / 2, 0) + Vector3.new(0, feet + 0.6, 0)
		item.CanCollide = false
	end
	local grip = Instance.new("Attachment")
	grip.Name, grip.Parent = "GrappleGrip", root
	local motor = Instance.new("LinearVelocity")
	motor.Name, motor.Attachment0, motor.RelativeTo, motor.MaxForce = "GrapplePull", grip, Enum.ActuatorRelativeTo.World, math.huge
	motor.VectorVelocity, motor.Parent = Vector3.zero, root
	pull = { goal = goal, motor = motor, grip = grip, name = item.Name, limb = limb, began = os.clock(), slow = 0, there = false }
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	remote:FireServer("hook", "", at)
end

local rays = RaycastParams.new()
rays.RespectCanCollide, rays.IgnoreWater = true, true
local function cast(reach: number)
	if pull then
		release(true)
		return
	end
	local camera, character = workspace.CurrentCamera, player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not camera or not character or not root or not humanoid or humanoid.Health <= 0 or humanoid.PlatformStand or humanoid.SeatPart or root.Anchored or player:GetAttribute("IsMonster") then
		return
	end
	rays.FilterDescendantsInstances = { character }
	local ray = if touched then camera:ScreenPointToRay(touched.X, touched.Y) else Ray.new(camera.CFrame.Position, camera.CFrame.LookVector)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * (reach + 40), rays)
	if hit and (hit.Position - root.Position).Magnitude <= reach and hit.Instance:IsA("BasePart") then
		hookTo(hit.Position, hit.Normal, hit.Instance)
	end
end

RunService.PreSimulation:Connect(function(delta)
	local now = pull
	if not now then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = character and character:FindFirstChild("Граплер")
	if not root or not humanoid or humanoid.Health <= 0 or not tool or root.Anchored or not now.motor:IsDescendantOf(workspace) or player:GetAttribute("IsMonster") then
		release(false)
		return
	end
	local way = now.goal - root.Position
	local away = way.Magnitude
	if away < 1.2 then
		now.there = true
		if now.limb then -- встал на ветвь: больше не держим
			release(false)
			return
		end
	end
	-- Разгон в начале и плавная остановка в конце
	local pace = math.min(SPEED * math.clamp((os.clock() - now.began) / 0.25, 0.2, 1), away * 9)
	now.motor.VectorVelocity = if away > 0.05 then way.Unit * pace else Vector3.zero
	-- Упёрся по дороге: дальше не протащить
	now.slow = if not now.there and os.clock() - now.began > 0.5 and root.AssemblyLinearVelocity.Magnitude < pace * 0.25 then now.slow + delta else 0
	if now.slow > 0.35 or os.clock() - now.began > 12 then
		release(now.slow > 0.35)
		return
	end
	Report.grapple = `крюк {now.name}, до него {math.round(away)}, скорость {math.round(root.AssemblyLinearVelocity.Magnitude)}, висит {now.there}`
end)

UserInputService.JumpRequest:Connect(function()
	local now = pull
	if now and os.clock() - now.began > 0.25 then
		release(true)
	end
end)
UserInputService.InputBegan:Connect(function(input, handled)
	if not handled and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
		touched = input.Position
	end
end)

-- Приказ сервера вместо пальца, для проверок: точка, в которую целиться
player:GetAttributeChangedSignal("GrappleNow"):Connect(function()
	local at = player:GetAttribute("GrappleNow")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if typeof(at) == "Vector3" and root and character then
		rays.FilterDescendantsInstances = { character }
		local hit = workspace:Raycast(root.Position, (at - root.Position) * 1.5, rays)
		if hit and hit.Instance:IsA("BasePart") then
			hookTo(hit.Position, hit.Normal, hit.Instance)
		end
	end
end)

local seen: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function watch(character: Model)
	pull = nil
	local function check(item: Instance)
		local reach = item:GetAttribute("Grapple")
		if item:IsA("Tool") and type(reach) == "number" and not seen[item] then
			seen[item] = true
			item.Activated:Connect(function()
				cast(reach)
			end)
		end
	end
	character.ChildAdded:Connect(check)
	for _, item in character:GetChildren() do
		check(item)
	end
end
player.CharacterAdded:Connect(watch)
if player.Character then
	watch(player.Character)
end
