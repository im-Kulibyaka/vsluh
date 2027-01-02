-- Тот, кого пронзили сверху (дальняя атака головы, live/head.luau), видит себя со стороны: камера отъезжает вверх и назад.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Gait = require(script.Parent:WaitForChild("Gait")) :: any -- показания для Report
local OUT = 2.6 -- секунд отъезжает
local start, from, point = 0, CFrame.identity, Vector3.zero
local active = false

player:GetAttributeChangedSignal("PinnedAt"):Connect(function()
	local at, camera = player:GetAttribute("PinnedAt"), workspace.CurrentCamera
	if typeof(at) == "Vector3" and camera then
		start, from, point, active = os.clock(), camera.CFrame, at, true
		camera.CameraType = Enum.CameraType.Scriptable
	end
end)
player.CharacterAdded:Connect(function()
	local camera = workspace.CurrentCamera
	if active and camera then
		active = false
		camera.CameraType = Enum.CameraType.Custom
		Gait.vr = nil
	end
end)
-- Сервер может сменить тело без возрождения (нож: live/knife.luau). Камера должна перейти на новое
player.CharacterAdded:Connect(function(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	task.wait(0.1)
	local camera = workspace.CurrentCamera
	local subject = camera and camera.CameraSubject
	if humanoid and camera and player.Character == character and not (subject and subject:IsDescendantOf(workspace)) then
		camera.CameraSubject = humanoid :: Humanoid
	end
end)
RunService:BindToRenderStep("Pinned", Enum.RenderPriority.Last.Value, function()
	local camera = workspace.CurrentCamera
	if not active or not camera then
		return
	end
	local share = math.clamp((os.clock() - start) / OUT, 0, 1)
	share = 1 - (1 - share) ^ 3
	local back = from.LookVector * Vector3.new(1, 0, 1)
	back = if back.Magnitude > 0.1 then back.Unit else -Vector3.zAxis
	local side = player:GetAttribute("PinnedFrom") -- откуда смотреть, если важно видеть сбоку: live/harken.luau
	local goal = if typeof(side) == "Vector3" then CFrame.lookAt(side, point + Vector3.new(0, 3.5, 0)) else CFrame.lookAt(point - back * 15 + Vector3.new(0, 13, 0), point)
	camera.CFrame = from:Lerp(goal, share)
	Gait.vr = `камера жертвы от головы {(camera.CFrame.Position - point).Magnitude // 0.1 / 10}`
	local character = player.Character
	for _, item in if character then character:GetDescendants() else {} do -- от первого лица своё тело скрыто, а здесь оно видно
		if item:IsA("BasePart") then
			item.LocalTransparencyModifier = 0
		end
	end
end)
