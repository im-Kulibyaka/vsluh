--!strict
-- Крюкомёт: пока трос натянут, своего персонажа волочит за гончей по земле. Кто зацеплен, решает live/hookgun.luau:
-- ObjectValue HookTo в игроке указывает на тело гончей, атрибут HookToss - сорвало на скорости.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Input") :: RemoteEvent
local LENGTH = 24 -- длина троса: хвост гончей не достаёт
local FLAT = Vector3.new(1, 0, 1)

local motor: LinearVelocity? = nil
local grip: Attachment? = nil
local since, down = 0, 0 -- когда натянулся; до какого времени лежит после срыва
local floor = RaycastParams.new()
floor.RespectCanCollide, floor.IgnoreWater = true, true

local function stop()
	if motor then
		motor:Destroy()
	end
	if grip then
		grip:Destroy()
	end
	motor, grip = nil, nil
end
local function rise(humanoid: Humanoid, after: number)
	task.delay(after, function()
		if not motor and os.clock() >= down and humanoid.Parent and humanoid.Health > 0 then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end
RunService.PreSimulation:Connect(function(delta: number)
	local link = player:FindFirstChild("HookTo")
	local prey = link and link:IsA("ObjectValue") and link.Value :: any
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not prey or not prey:IsDescendantOf(workspace) or not root or not humanoid or humanoid.Health <= 0 or player:GetAttribute("IsMonster") then
		if motor then
			stop()
			if humanoid then
				rise(humanoid, 0.8)
			end
		end
		Gait.hook = nil
		return
	end
	local body = prey :: BasePart
	local gap = (body.Position - root.Position) * FLAT
	local pace = body.AssemblyLinearVelocity
	if not motor then
		if gap.Magnitude > LENGTH then -- трос натянулся: сбило с ног
			local hold = Instance.new("Attachment")
			hold.Name, hold.Parent = "HookGrip", root
			local pull = Instance.new("LinearVelocity")
			pull.Name, pull.Attachment0, pull.RelativeTo, pull.MaxForce = "HookPull", hold, Enum.ActuatorRelativeTo.World, math.huge
			pull.VectorVelocity, pull.Parent = root.AssemblyLinearVelocity, root
			motor, grip, since = pull, hold, os.clock()
			humanoid.Sit, humanoid.PlatformStand = false, true
		end
		Gait.hook = `трос свободен, до гончей {math.round(gap.Magnitude)}`
		return
	elseif gap.Magnitude < LENGTH - 2 and (pace * FLAT).Magnitude < 8 and os.clock() - since > 0.6 then
		stop() -- гончая стоит: можно встать и идти
		rise(humanoid, 0)
		return
	end
	local way = if gap.Magnitude > 0.1 then gap.Unit else Vector3.zAxis
	local extra = gap.Magnitude - LENGTH
	-- Догоняет плавно: сначала рывок, потом держится на длине троса
	local flat = (pace * FLAT) * (if extra > -1 then 1 else 0.7) + way * math.clamp(extra * 5, -60, 380)
	floor.FilterDescendantsInstances = { character :: Instance, body.Parent :: Instance }
	local ahead = root.Position + flat * delta
	local hit = workspace:Raycast(Vector3.new(ahead.X, math.max(root.Position.Y, body.Position.Y) + 30, ahead.Z), Vector3.new(0, -400, 0), floor)
	local low = if hit then hit.Position.Y + 1.6 else body.Position.Y - 3
	local goal = math.max(low + math.abs(math.sin(os.clock() * 9)) * math.min(flat.Magnitude / 130, 1.5), body.Position.Y - LENGTH) -- подпрыгивает на кочках; в прыжке гончей поднимает
	local up = math.clamp((goal - root.Position.Y) * 14, -260, 400)
	local pull = motor :: LinearVelocity
	pull.VectorVelocity = (pull.VectorVelocity * FLAT):Lerp(flat, math.min(delta * 14, 1)) + Vector3.new(0, up, 0)
	for _, part in (character :: Model):GetChildren() do -- не цепляется за кочки и стены
		if part:IsA("BasePart") and part.CanCollide then
			part.CanCollide = false
		end
	end
	Gait.hook = `тащит, трос {math.round(gap.Magnitude)}, скорость {math.round((root.AssemblyLinearVelocity * FLAT).Magnitude)} из {math.round((pace * FLAT).Magnitude)}, над землёй {math.round((root.Position.Y - low + 1.6) * 10) / 10}`
end)
player:GetAttributeChangedSignal("HookToss"):Connect(function()
	local speed = player:GetAttribute("HookToss")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if type(speed) ~= "number" or not root or not humanoid then
		return
	end
	local way = root.AssemblyLinearVelocity * FLAT
	stop()
	humanoid.PlatformStand, down = true, os.clock() + 2.3
	root.AssemblyLinearVelocity = (if way.Magnitude > 1 then way.Unit else Vector3.zAxis) * 150 + Vector3.new(math.random(-50, 50), 85, math.random(-50, 50))
	root.AssemblyAngularVelocity = Vector3.new(math.random(-10, 10), math.random(-6, 6), math.random(-10, 10))
	rise(humanoid, 2.4)
end)
UserInputService.JumpRequest:Connect(function()
	if player:FindFirstChild("HookTo") and os.clock() - since > 0.5 then
		remote:FireServer("unhook", "")
	end
end)
