--!strict
-- Лопата: пока палец на земле, раз в мгновение говорим серверу, куда копать. Копает live/shovel.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Input") :: RemoteEvent
local EVERY = 0.45
local held: InputObject? = nil

local rays = RaycastParams.new()
rays.FilterType, rays.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain }
rays.IgnoreWater = true

local function spot(input: InputObject, reach: number): Vector3?
	local camera = workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not camera or not root then
		return nil
	end
	local ray = camera:ScreenPointToRay(input.Position.X, input.Position.Y)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 300, rays)
	if hit and (hit.Position - root.Position).Magnitude <= reach then
		return hit.Position
	end
	-- Палец на далёком склоне или камера упёрлась в стену: копаем от себя в ту же сторону
	local aim = if hit then (hit.Position - root.Position).Unit else ray.Direction
	local ahead = workspace:Raycast(root.Position, aim * reach, rays)
	return ahead and ahead.Position
end

local function wield(tool: Tool)
	local reach = tool:GetAttribute("Dig")
	if type(reach) ~= "number" then
		return
	end
	local busy = false
	tool.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		repeat
			local input = held
			local point = input and spot(input, reach)
			if point then
				remote:FireServer("dig", "", point)
			end
			task.wait(EVERY)
		until not held or tool.Parent ~= player.Character
		busy = false
	end)
end

UserInputService.InputBegan:Connect(function(input, handled)
	if not handled and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
		held = input
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input == held then
		task.delay(0.05, function() -- короткое касание: Activated приходит уже после него
			if held == input then
				held = nil
			end
		end)
	end
end)

local seen: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function watch(character: Model)
	local function check(item: Instance)
		if item:IsA("Tool") and not seen[item] then
			seen[item] = true
			wield(item)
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
