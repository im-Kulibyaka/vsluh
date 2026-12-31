--!strict
-- Скример: лицо монстра бросается на весь экран с криком. Команду шлёт live/scare.luau, лица лежат в ReplicatedStorage.ScareFaces.
-- Картинка не мигает: одно появление и плавное исчезновение.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Report = require(script.Parent:WaitForChild("Gait")) :: any
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local busy = false

local function play(name: string, sound: string)
	local faces = ReplicatedStorage:FindFirstChild("ScareFaces")
	local face = faces and faces:FindFirstChild(name)
	if busy or not face then
		return
	end
	busy = true
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.IgnoreGuiInset, gui.ResetOnSpawn = "Scare", 500, true, false
	local view = Instance.new("ViewportFrame")
	view.Size, view.BackgroundColor3, view.BorderSizePixel = UDim2.fromScale(1, 1), Color3.fromRGB(5, 2, 2), 0
	view.Ambient, view.LightColor, view.LightDirection = Color3.fromRGB(70, 55, 55), Color3.fromRGB(255, 225, 210), Vector3.new(0.3, -0.5, 1)
	local eye = Instance.new("Camera")
	eye.FieldOfView, eye.Parent = 60, view
	view.CurrentCamera = eye
	local body = face:Clone()
	body.Parent = view
	view.Parent, gui.Parent = gui, Players.LocalPlayer:WaitForChild("PlayerGui")
	local scream = Instance.new("Sound")
	scream.SoundId, scream.Volume, scream.Parent = sound, 2.5, gui
	scream:Play()
	local size = face:GetAttribute("Face") :: any or 4
	local began = os.clock()
	Report.scare = `{name}: деталей {#body:GetDescendants()}`
	while true do
		local now = os.clock() - began
		if now > 1.9 then
			break
		end
		local rush = 1 - (1 - math.clamp(now / 0.22, 0, 1)) ^ 3
		local gap = size * (5 - 3.75 * rush) - size * 0.12 * math.min(now, 1.4)
		local shake = size * 0.045 * (1 - math.clamp(now / 1.5, 0, 1))
		local at = Vector3.new(math.noise(now * 21, 1) * shake * 2, math.noise(now * 21, 9) * shake * 2, -gap)
		eye.CFrame = CFrame.lookAt(at, Vector3.zero) * CFrame.Angles(0, 0, math.noise(now * 9, 4) * 0.2)
		local fade = math.clamp((now - 1.4) / 0.5, 0, 1)
		view.ImageTransparency, view.BackgroundTransparency = fade, fade
		RunService.RenderStepped:Wait()
	end
	gui:Destroy()
	busy = false
end
local function listen(item: Instance)
	if item.Name == "Scare" and item:IsA("RemoteEvent") then
		item.OnClientEvent:Connect(play)
	end
end
remotes.ChildAdded:Connect(listen)
for _, item in remotes:GetChildren() do
	listen(item)
end
