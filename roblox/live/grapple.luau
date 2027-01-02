-- Граплер каждому игроку: коснуться дерева, скалы или постройки - крюк цепляется и тянет туда. Тянет устройство игрока
-- (src/client/Grapple), здесь сам предмет, верёвка, которую видят все, и звук. Монстры граплером не пользуются.
local api = ...
local NAME, REACH = "Граплер", 190

-- Предмет готовый: Grapple Hook от Roblox (вид, крюк, звуки). Его скрипты не запускаются: им нужна LoadLibrary, которую Roblox
-- убрал, и крюк у них летит на сервере, а деревья стоят на телефонах. Поэтому скрипты сняты, тянет наш.
local GEAR = 30393548
local FULL, EMPTY = "rbxassetid://33393806", "rbxassetid://30308256" -- с крюком и без
local HOOK, SKIN = "rbxassetid://30307623", "rbxassetid://30307531"
local ready
for attempt = 1, 4 do
	local ok, result = pcall(function()
		return game:GetService("InsertService"):LoadAsset(GEAR)
	end)
	if ok then
		ready = result:FindFirstChildOfClass("Tool")
		ready.Parent = nil
		result:Destroy()
		break
	elseif attempt == 4 then
		error(`Граплер не загрузился: {result}`, 0)
	end
	task.wait(attempt)
end
for _, item in ready:GetDescendants() do
	if item:IsA("LuaSourceContainer") or item:IsA("Keyframe") or item:IsA("Camera") or item:IsA("Animation") then
		item:Destroy()
	end
end
ready.Name, ready.ToolTip, ready.CanBeDropped = NAME, "Коснитесь дерева или скалы, чтобы зацепиться", false
ready:SetAttribute("Grapple", REACH)
do
	local handle = ready.Handle
	handle.CanCollide, handle.CanTouch, handle.CanQuery, handle.Massless = false, false, false, true
	handle.Mesh.MeshId = FULL
end

local ropes = {} -- игрок -> верёвка
local function loose(player)
	local rope = ropes[player]
	if rope then
		ropes[player] = nil
		rope.model:Destroy()
		if rope.handle.Parent then
			rope.handle.Mesh.MeshId = FULL
		end
	end
end
local function give(player)
	local backpack = player:WaitForChild("Backpack", 10)
	local character = player.Character
	if not backpack or backpack:FindFirstChild(NAME) or character and character:FindFirstChild(NAME) then
		return
	end
	local tool = ready:Clone()
	tool.Equipped:Connect(function()
		if player:GetAttribute("IsMonster") then
			task.defer(function()
				if tool.Parent == player.Character and player:FindFirstChild("Backpack") then
					tool.Parent = player.Backpack
				end
			end)
		end
	end)
	tool.Unequipped:Connect(function()
		loose(player)
	end)
	api.add(tool, backpack)
end

local last = {}
api.onInput(function(player, kind, _, position)
	if kind == "unhook" then
		loose(player)
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local tool = character and character:FindFirstChild(NAME)
	local handle = tool and tool:FindFirstChild("Handle")
	if kind ~= "hook" or not position or not root or not handle or player:GetAttribute("IsMonster") or os.clock() - (last[player] or 0) < 0.2 then
		return
	elseif (position - root.Position).Magnitude > REACH + 20 then
		return
	end
	last[player] = os.clock()
	loose(player)
	local rope = Instance.new("Model")
	rope.Name = "GrappleRope"
	local hook = Instance.new("Part")
	hook.Name, hook.Anchored, hook.Size = "Hook", true, Vector3.new(1, 0.4, 1)
	hook.CanCollide, hook.CanTouch, hook.CanQuery = false, false, false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.MeshId, mesh.TextureId, mesh.Scale, mesh.Parent = Enum.MeshType.FileMesh, HOOK, SKIN, handle.Mesh.Scale, hook
	local way = (position - handle.Position).Unit
	hook.CFrame = CFrame.lookAlong(handle.Position + way * 2, way)
	hook.Parent = rope
	local far = Instance.new("Attachment")
	far.Parent = hook
	local line = Instance.new("Beam")
	line.Attachment0, line.Attachment1, line.FaceCamera, line.Segments = handle.RopeAttachment, far, true, 1
	line.Width0, line.Width1, line.Color, line.LightInfluence = 0.16, 0.16, ColorSequence.new(Color3.fromRGB(17, 17, 17)), 1
	line.Transparency = NumberSequence.new(0)
	line.Parent = hook
	local sounds = {}
	for _, name in { "Hit", "Connect" } do
		sounds[name] = handle[name]:Clone()
		sounds[name].Parent = hook
	end
	ropes[player] = { model = rope, handle = handle }
	api.add(rope, workspace)
	handle.Mesh.MeshId = EMPTY
	handle.Fire:Play()
	-- Крюк долетает за миг, потом верёвка натягивается
	local fly = game:GetService("TweenService"):Create(hook, TweenInfo.new(0.12, Enum.EasingStyle.Linear), { Position = position })
	fly.Completed:Once(function()
		if rope.Parent then
			sounds.Hit:Play()
			sounds.Connect:Play()
		end
	end)
	fly:Play()
	task.delay(12, function()
		if ropes[player] and ropes[player].model == rope then
			loose(player)
		end
	end)
end)
api.connect(game:GetService("Players").PlayerRemoving, function(player)
	loose(player)
	last[player] = nil
end)
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, function()
		loose(player)
		task.wait(0.7) -- после фонарика, лопаты и меча
		give(player)
	end)
	if player.Character then
		give(player)
	end
end)
return "Граплеры розданы"
