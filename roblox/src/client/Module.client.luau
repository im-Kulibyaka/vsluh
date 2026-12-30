--!nonstrict
-- Монстры из чужого модуля (метка LeapRig): добавляет им прыжок и кнопку удара.
-- Модуль двигает кости через CFrame, поэтому прыжок кладём поверх через Transform.
--   LeapMap: JSON { Кость = роль из Gait }. Кнопка с ObjectValue Relay и атрибутом Send (JSON), пока её держат,
--   отправляет эти данные в RemoteEvent модуля.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Leap = require(script.Parent:WaitForChild("Leap")) :: any

local rigs = {}
local function build(model)
	local ok, map = pcall(HttpService.JSONDecode, HttpService, model:GetAttribute("LeapMap") or "")
	if not ok or type(map) ~= "table" then
		return nil
	end
	local rig = { state = Leap.new(), bones = {}, still = true }
	for _, item in model:GetDescendants() do
		if item:IsA("Bone") and map[item.Name] then
			table.insert(rig.bones, { bone = item, role = map[item.Name] })
		end
	end
	return if #rig.bones > 0 then rig else nil
end

RunService.Stepped:Connect(function(_, delta)
	for model in rigs do
		if not model:IsDescendantOf(workspace) then
			rigs[model] = nil
		end
	end
	for _, model in CollectionService:GetTagged("LeapRig") do
		local root, humanoid = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or not model:IsDescendantOf(workspace) then
			continue
		end
		local rig = rigs[model] or build(model)
		rigs[model] = rig
		if not rig then
			continue
		end
		local stand = humanoid.HipHeight + root.Size.Y / 2
		if not Leap.update(rig.state, root, stand, model, delta) then
			if not rig.still then
				rig.still = true
				for _, item in rig.bones do
					item.bone.Transform = CFrame.identity
				end
			end
			continue
		end
		rig.still = false
		local turns, crouch = Leap.turns(rig.state)
		-- Насколько согнутые ноги короче прямых
		local drop = stand * 0.6 * (1 - (math.cos(math.rad(62 * crouch)) + math.cos(math.rad(38 * crouch))) / 2)
		for _, item in rig.bones do
			local turn = turns[item.role]
			if turn then
				local at = root.CFrame.Rotation:Inverse() * item.bone.WorldCFrame.Rotation
				local extra = at:Inverse() * turn * at
				if item.role == "Root" then
					extra += at:Inverse() * Vector3.new(0, -drop, 0)
				end
				item.bone.Transform = extra
			end
		end
	end
end)

local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
local function watch(button)
	if not button:IsA("GuiButton") or not button:GetAttribute("Live") then
		return
	end
	local finger
	button.InputBegan:Connect(function(input)
		if finger or (input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1) then
			return
		end
		finger = input
		while finger == input and button:IsDescendantOf(gui) do
			local relay, text = button:FindFirstChild("Relay"), button:GetAttribute("Send")
			local remote = relay and relay.Value
			if not remote or type(text) ~= "string" then
				break
			end
			remote:FireServer(HttpService:JSONDecode(text))
			task.wait(0.05)
		end
		finger = nil
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == finger then
			finger = nil
		end
	end)
end
gui.DescendantAdded:Connect(watch)
for _, item in gui:GetDescendants() do
	watch(item)
end
