--!nonstrict
-- Вселение: пока сервер держит у игрока ObjectValue PossessTarget с чужим персонажем, джойстик, прыжок и камера
-- управляют этим персонажем (движение считает это устройство: сервер отдал ему владение). См. live/possess.luau.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer

local controls
local function moveVector()
	if not controls then
		local module = player:WaitForChild("PlayerScripts"):FindFirstChild("PlayerModule")
		controls = module and (require :: any)(module):GetControls()
	end
	return if controls then controls:GetMoveVector() else Vector3.zero
end

local function body()
	local holder = player:FindFirstChild("PossessTarget")
	local model = holder and holder.Value
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

local guided
RunService:BindToRenderStep("Possess", Enum.RenderPriority.Input.Value + 5, function()
	local humanoid, camera = body(), workspace.CurrentCamera
	if humanoid then
		guided = humanoid
		if camera.CameraSubject ~= humanoid then
			camera.CameraSubject = humanoid
		end
		local move = moveVector()
		local _, yaw = camera.CFrame:ToOrientation()
		humanoid:Move(CFrame.Angles(0, yaw, 0) * Vector3.new(move.X, 0, move.Z), false)
	elseif guided and not player:FindFirstChild("PossessTarget") then
		guided = nil
		local own = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if own then
			camera.CameraSubject = own
		end
	end
end)
UserInputService.JumpRequest:Connect(function()
	local humanoid = body()
	if humanoid then
		humanoid.Jump = true
	end
end)
