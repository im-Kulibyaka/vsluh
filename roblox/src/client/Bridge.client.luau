-- Постоянный мост для живых изменений. Код с сервера здесь не исполняется:
-- наверх уходят действия игрока, вниз приходят только данные для камеры.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local inputRemote = remotes:WaitForChild("Input") :: RemoteEvent
local cameraRemote = remotes:WaitForChild("Camera") :: RemoteEvent

local lastTap = 0
local function tap(screen: Vector2)
	local camera = workspace.CurrentCamera
	if not camera or os.clock() - lastTap < 0.1 then
		return
	end
	lastTap = os.clock()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if player.Character then { player.Character } else {}
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
	if hit then
		inputRemote:FireServer("tap", hit.Instance.Name:sub(1, 90), hit.Position)
	end
end

UserInputService.InputBegan:Connect(function(input, handled)
	if handled then
		return
	end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		inputRemote:FireServer("key", input.KeyCode.Name)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		tap(UserInputService:GetMouseLocation())
	end
end)
UserInputService.TouchTapInWorld:Connect(function(position, handled)
	if not handled then
		local camera = workspace.CurrentCamera
		if camera then
			local ray = camera:ScreenPointToRay(position.X, position.Y)
			local point = camera:WorldToViewportPoint(ray.Origin + ray.Direction * 10)
			tap(Vector2.new(point.X, point.Y))
		end
	end
end)

-- Кнопки, которые сервер положил в PlayerGui с атрибутом Live = true.
local function watch(item: Instance)
	if item:IsA("GuiButton") and item:GetAttribute("Live") then
		item.Activated:Connect(function()
			inputRemote:FireServer("button", item.Name:sub(1, 90))
		end)
	end
end
local gui = player:WaitForChild("PlayerGui")
gui.DescendantAdded:Connect(watch)
for _, item in gui:GetDescendants() do
	watch(item)
end

local shakePower, shakeEnds = 0, 0
cameraRemote.OnClientEvent:Connect(function(settings: { [string]: any })
	local camera = workspace.CurrentCamera
	if camera and type(settings.FieldOfView) == "number" then
		camera.FieldOfView = math.clamp(settings.FieldOfView, 10, 120)
	end
	if type(settings.MaxZoom) == "number" then
		player.CameraMaxZoomDistance = math.max(settings.MaxZoom, player.CameraMinZoomDistance)
	end
	if type(settings.Shake) == "number" then
		shakePower, shakeEnds = math.clamp(settings.Shake, 0, 5), os.clock() + 1
	end
end)
RunService:BindToRenderStep("LiveShake", Enum.RenderPriority.Camera.Value + 1, function()
	local camera = workspace.CurrentCamera
	local left = shakeEnds - os.clock()
	if camera and left > 0 then
		local power = shakePower * left
		camera.CFrame *= CFrame.new((math.random() - 0.5) * power, (math.random() - 0.5) * power, 0)
	end
end)
