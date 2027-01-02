-- По запросу сервера сообщает, что видит сам игрок: экран, наши кнопки, туман и положение тела.
-- Состав отчёта постоянный, ничего другого отсюда не уходит.
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Gait = require(script.Parent:WaitForChild("Gait")) :: any

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Report") :: RemoteEvent

local frame = 1 / 60
RunService.RenderStepped:Connect(function(delta)
	frame += (delta - frame) * 0.05
end)

remote.OnClientEvent:Connect(function()
	local gui = player:WaitForChild("PlayerGui")
	local camera = workspace.CurrentCamera
	local buttons, body = {}, {}
	for _, item in gui:GetDescendants() do
		if item:IsA("GuiButton") and (item:GetAttribute("Live") or item:GetAttribute("Slider") or item.Name == "JumpButton" or item:FindFirstAncestor("HubKeys")) then
			local at, size = item.AbsolutePosition, item.AbsoluteSize
			buttons[item.Name] = `{at.X // 1},{at.Y // 1} {size.X // 1}x{size.Y // 1} {if item.Visible then "виден" else "скрыт"}`
		end
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and root then
		for _, name in { "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "Left Arm", "Right Arm", "Torso" } do
			local part = character:FindFirstChild(name)
			if part then
				local at = root.CFrame:PointToObjectSpace(part.Position)
				body[name] = `вперёд {math.round(-at.Z * 10) / 10} вверх {math.round(at.Y * 10) / 10} вправо {math.round(at.X * 10) / 10}`
			end
		end
	end
	-- Где на экране панели F3X
	local build = {}
	local tools = gui:FindFirstChild("Building Tools by F3X (UI)")
	for _, item in if tools then tools:GetChildren() else {} do
		if item:IsA("GuiObject") and item.Visible then
			local at, size = item.AbsolutePosition, item.AbsoluteSize
			build[item.Name] = `{at.X // 1},{at.Y // 1} {size.X // 1}x{size.Y // 1}`
		end
	end
	local held = character and character:FindFirstChild("Building Tools")
	if tools and held then
		local button = tools:FindFirstChild("ResetButton", true) :: any
		build.reset = if button then `{button.AbsolutePosition.X // 1},{button.AbsolutePosition.Y // 1} {button.AbsoluteSize.X // 1}x{button.AbsoluteSize.Y // 1}` else "нет"
		build.dragging, build.result = held:GetAttribute("Dragging"), held:GetAttribute("ResetResult")
	end
	-- Насколько прозрачны персонажи на этом экране и что показывает ползунок
	local seen = {}
	for _, other in Players:GetPlayers() do
		local head = other.Character and other.Character:FindFirstChild("Head") :: BasePart?
		if head then
			seen[other.Name] = math.round(head.LocalTransparencyModifier * 100) / 100
		end
	end
	local amount = gui:FindFirstChild("FogPower", true)
	local slider = amount and amount:FindFirstChild("Amount") :: any
	-- Фоновые звуки: загружен ли, громкость и что звучит на самом деле
	local ambient = {}
	local sounds = gui:FindFirstChild("AmbientSounds")
	for _, item in if sounds then sounds:GetDescendants() else {} :: { Instance } do
		if item:IsA("Sound") then
			ambient[item.Name] = `{item.TimeLength // 1} с, громкость {item.Volume // 0.01 / 100}, играет {item.IsPlaying}, слышно {item.PlaybackLoudness // 1}`
		end
	end
	-- Запустился ли Infinite Yield: сколько команд готово и последняя ошибка
	local host, flyHost = gui:FindFirstChild("YieldHost"), gui:FindFirstChild("FlyGuiHost")
	local yield, fly = host and host:FindFirstChild("InfiniteYield"), flyHost and flyHost:FindFirstChild("FlyGui")
	local flyWindow = gui:FindFirstChild("main")
	remote:FireServer(HttpService:JSONEncode({
		fly = fly and `готов {fly:GetAttribute("Ready")}, окно {flyWindow and (flyWindow :: ScreenGui).Enabled}, ошибка {fly:GetAttribute("Problem")}`,
		yield = yield and `команд {yield:GetAttribute("Ready")}, показан {yield:GetAttribute("Shown")}, ошибка {yield:GetAttribute("Problem")}`,
		ambient = ambient, said = Gait.said,
		camera = if camera and camera.CameraSubject then `{camera.CameraSubject:GetFullName()}, своё {character ~= nil and camera.CameraSubject:IsDescendantOf(character)}` else "нет",
		screen = if camera then `{camera.ViewportSize.X // 1}x{camera.ViewportSize.Y // 1}` else "",
		fps = math.round(1 / frame), fog = Lighting.FogEnd, buttons = buttons, build = build, seen = seen, slider = slider and slider.Text, list = game:GetService("StarterGui"):GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList), body = body, motion = Gait.info, haze = Gait.fog, deep = Gait.deep, vr = Gait.vr, first = Gait.first, woods = Gait.woods, scare = Gait.scare, climb = Gait.climb, grapple = Gait.grapple, sting = Gait.sting, beast = Gait.beast, spider = Gait.spider, mglets = Gait.mglets, torch = Gait.torch, lance = Gait.lance, shaders = Gait.shaders, sky = Gait.sky, ghost = Gait.ghost, hook = Gait.hook, rooms = Gait.rooms,
	}))
end)
