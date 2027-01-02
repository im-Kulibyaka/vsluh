--!strict
-- Крюкомёт: зацепленного волочит за гончей на жёсткой штанге. Сервер (live/hookgun.luau) соединяет их Motor6D с меткой HookPole,
-- а каждое устройство поворачивает штангу у себя: стрелок едет следом, как прицеп, лежит на земле головой к гончей и не вертится.
-- Расстояние до места, куда вонзился крюк, всегда ровно Length.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Input") :: RemoteEvent
local FLAT = Vector3.new(1, 0, 1)

type Drag = { spot: Vector3, high: number, long: number, began: number }
local drags: { [Motor6D]: Drag } = {}
local floor = RaycastParams.new()
floor.FilterType = Enum.RaycastFilterType.Include

RunService.PreSimulation:Connect(function(delta: number)
	local said: string? = nil
	for _, item in CollectionService:GetTagged("HookPole") do
		local pole = item :: Motor6D
		local prey, body = pole.Part0, pole.Part1
		local character = body and body.Parent
		if not prey or not body or not character or not pole:IsDescendantOf(workspace) then
			continue
		end
		local anchor = prey.CFrame * (pole:GetAttribute("Near") :: any or Vector3.zero)
		local length = pole:GetAttribute("Length") :: any or 24
		local drag = drags[pole]
		if not drag then
			drag = { spot = body.Position, high = body.Position.Y, long = math.max((body.Position - anchor).Magnitude, length), began = os.clock() }
			drags[pole] = drag
		end
		drag.long = math.max(length, drag.long - (pole:GetAttribute("Reel") :: any or 260) * delta)
		local away = (drag.spot - anchor) * FLAT
		away = if away.Magnitude > 0.1 then away.Unit else -prey.CFrame.LookVector * FLAT
		-- Высота: по земле, на бегу подскакивает; в прыжке гончей поднимается за ней
		local guess = anchor + away * drag.long
		local base = workspace:FindFirstChild("Baseplate")
		floor.FilterDescendantsInstances = if base then { workspace.Terrain :: Instance, base } else { workspace.Terrain :: Instance }
		local hit = workspace:Raycast(Vector3.new(guess.X, anchor.Y + 120, guess.Z), Vector3.new(0, -3000, 0), floor)
		local land = if hit then hit.Position.Y else anchor.Y - 6
		local pace = (prey.AssemblyLinearVelocity * FLAT).Magnitude
		local goal = land + 1.5 + math.abs(math.sin(os.clock() * 9)) * math.min(pace / 200, 1.1)
		drag.high += (goal - drag.high) * (1 - math.exp(-delta * 18))
		drag.high = math.clamp(math.max(drag.high, land + 1.2), anchor.Y - drag.long * 0.95, anchor.Y + drag.long * 0.95)
		local drop = drag.high - anchor.Y
		local spot = anchor + away * math.sqrt(math.max(drag.long ^ 2 - drop ^ 2, 1)) + Vector3.new(0, drop, 0)
		drag.spot = spot
		pole.C0 = prey.CFrame:Inverse() * CFrame.lookAlong(spot, -away) * CFrame.Angles(-1.35, 0, 0)
		for _, part in character:GetChildren() do -- не цепляется за кочки
			if part:IsA("BasePart") and part.CanCollide then
				part.CanCollide = false
			end
		end
		said = `{character.Name}: штанга {math.round((body.Position - prey.CFrame * (pole:GetAttribute("Near") :: any)).Magnitude * 10) / 10}, над землёй {math.round((body.Position.Y - land) * 10) / 10}`
	end
	for pole in drags do
		if not pole:IsDescendantOf(workspace) then
			drags[pole] = nil
		end
	end
	Gait.hook = said
end)
UserInputService.JumpRequest:Connect(function()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:FindFirstChild("HookPole") then
		remote:FireServer("unhook", "")
	end
end)
