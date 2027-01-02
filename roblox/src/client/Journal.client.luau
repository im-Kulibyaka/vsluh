--!strict
-- Сообщает серверу об ошибках наших скриптов на этом устройстве и раз в полторы минуты - как идёт игра: кадры, память, карта.
-- Личного здесь нет. Записывает src/server/Journal.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")
local Stats = game:GetService("Stats")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Journal") :: RemoteEvent

local told: { [string]: boolean } = {}
local count = 0
ScriptContext.Error:Connect(function(message, trace)
	local key = message:gsub("%d+", "#")
	if told[key] or count >= 25 then
		return
	end
	told[key] = true
	count += 1
	remote:FireServer("error", `{message:sub(1, 300)} | {trace:sub(1, 200)}`)
end)

local frames, slow, began = 0, 0, os.clock()
RunService.RenderStepped:Connect(function(delta)
	frames += 1
	slow += if delta > 1 / 20 then 1 else 0
end)
while true do
	task.wait(90)
	local camera = workspace.CurrentCamera
	local long = os.clock() - began
	remote:FireServer("report", `{workspace:GetAttribute("Map")}: {math.round(frames / long)} к/с, рывков {slow}, память {math.round(Stats:GetTotalMemoryUsageMb())} МБ, экран {if camera then `{camera.ViewportSize.X // 1}x{camera.ViewportSize.Y // 1}` else "?"}, страх {Gait.fear}`)
	frames, slow, began = 0, 0, os.clock()
end
