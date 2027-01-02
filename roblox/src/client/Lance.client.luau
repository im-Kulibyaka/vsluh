--!nonstrict
-- Дальняя атака Harken на каждом устройстве: иглы и тело жертвы идут по времени (счёт - ReplicatedStorage.Lance).
-- Сцену (папка HarkenLance) ставит live/harken.luau: Target - модель, Began - начало, Base - место, Tall - высота таза.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lance = require(ReplicatedStorage:WaitForChild("Lance")) :: any
local Gait = require(script.Parent:WaitForChild("Gait")) :: any -- показания для Report
local scenes = {}

local function begin(folder)
	local target = folder:WaitForChild("Target", 5)
	local model = target and target.Value
	if not model then
		return
	end
	local joints, extra = Lance.joints(model)
	scenes[folder] = { joints = joints, root = extra, spears = {}, from = {} }
	for _, item in joints do
		scenes[folder].from[item[1]] = item[1].CFrame -- начинает с того, как стоял
	end
end
workspace.ChildAdded:Connect(function(item)
	if item.Name == "HarkenLance" then
		begin(item)
	end
end)
RunService.PreRender:Connect(function()
	for folder, scene in scenes do
		if not folder:IsDescendantOf(workspace) then
			scenes[folder] = nil
			continue
		end
		local t = workspace:GetServerTimeNow() - folder:GetAttribute("Began")
		if folder:GetAttribute("Done") then
			scenes[folder] = nil -- дальше всё стоит там, куда поставил сервер
			continue
		end
		t = math.clamp(t, 0, Lance.LONG)
		local base = folder:GetAttribute("Base")
		for _, item in folder:GetChildren() do
			local index = tonumber(item.Name)
			if index then
				item.CFrame = base * Lance.spear(index, t) * item:GetAttribute("Seat")
			end
		end
		local soft = math.clamp(t / 0.3, 0, 1)
		local body = Lance.body(scene.joints, folder:GetAttribute("Tall"), t)
		local low = math.huge
		for part, place in body do
			if part.Parent then
				part.CFrame = scene.from[part]:Lerp(base * place, soft)
				low = math.min(low, place.Y)
			end
		end
		if scene.root and scene.root.Parent then
			scene.root.CFrame = scene.joints[1][1].CFrame
		end
		Gait.lance = `t {math.round(t * 100) / 100} таз {math.round((base:Inverse() * scene.joints[1][1].Position).Y * 10) / 10} суставов {#scene.joints} ниже всего {math.round(low * 10) / 10}`
	end
end)
