-- Полёт и проход сквозь стены: персонажем управляет устройство игрока, поэтому это клиентский код.
-- Направление берётся из обычного управления, так что работает и на телефоне.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local mover: LinearVelocity?
local turner: AlignOrientation?
local solid: { [BasePart]: boolean } = {}

local function stopFly()
	if mover then
		mover:Destroy()
		mover = nil
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		end
	end
	if turner then
		turner:Destroy()
		turner = nil
	end
end

local function startFly(root: BasePart)
	local attachment = root:FindFirstChild("RootAttachment") or root:FindFirstChildOfClass("Attachment")
	if not attachment then
		return
	end
	local velocity = Instance.new("LinearVelocity")
	velocity.Attachment0 = attachment :: Attachment
	velocity.ForceLimitsEnabled = false
	velocity.VectorVelocity = Vector3.zero
	velocity.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment :: Attachment
	align.RigidityEnabled = true
	align.Parent = root
	mover, turner = velocity, align
end

RunService.RenderStepped:Connect(function()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = workspace.CurrentCamera
	if not player:GetAttribute("Fly") or not humanoid or humanoid.Health <= 0 or not root or not camera then
		stopFly()
		return
	end
	if not mover or mover.Parent ~= root then
		stopFly()
		startFly(root)
	end
	if not mover or not turner then
		return
	end
	humanoid.PlatformStand = true
	local look, right = camera.CFrame.LookVector, camera.CFrame.RightVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local move = humanoid.MoveDirection
	local direction = look * move:Dot(flat) + right * move:Dot(right)
	if not UserInputService:GetFocusedTextBox() then
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsKeyDown(Enum.KeyCode.E) then
			direction += Vector3.yAxis
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.Q) then
			direction -= Vector3.yAxis
		end
	end
	local speed = math.max(50, (player:GetAttribute("Speed") or 16) * 1.5)
	mover.VectorVelocity = direction * speed
	turner.CFrame = CFrame.lookAt(Vector3.zero, flat)
end)

RunService.Stepped:Connect(function()
	local character = player.Character
	if player:GetAttribute("Noclip") and character then
		for _, item in character:GetDescendants() do
			if item:IsA("BasePart") and item.CanCollide then
				solid[item] = true
				item.CanCollide = false
			end
		end
	elseif next(solid) then
		for item in solid do
			item.CanCollide = true
		end
		table.clear(solid)
	end
end)
