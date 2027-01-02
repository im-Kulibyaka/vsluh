-- Тела убитых лежат три минуты. Игрок через пять секунд появляется заново, а на месте смерти остаётся копия: сначала падает и
-- обмякает, потом застывает и ни на что не влияет. Так же остаются тела мишеней (live/targets.luau).
-- Кнопка «Убрать тела» в меню владельца убирает их сразу, вместе с иглами дальней атаки Harken.
local api = ...
local STAY, MOST = 180, 25 -- сколько лежит и сколько тел бывает сразу: самое старое уступает место
local folder = Instance.new("Folder")
folder.Name = "Bodies"
folder.Parent = workspace
api.add(folder)
local JUNK = { LuaSourceContainer = true, Sound = true, ParticleEmitter = true, Tool = true, ForceField = true, BodyMover = true, BillboardGui = true, Highlight = true, Light = true, Trail = true, Beam = true, ClickDetector = true, ProximityPrompt = true }

local function leave(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health > 0 or model:GetAttribute("Left") then
		return nil
	end
	model:SetAttribute("Left", true)
	local root = model:FindFirstChild("HumanoidRootPart")
	local still = root and root.Anchored -- пригвождён или распластан: лежит как есть
	for _, item in model:GetDescendants() do
		item.Archivable = true
	end
	model.Archivable = true
	local body = model:Clone()
	for _, item in body:GetDescendants() do
		if item.Parent and (item:GetAttribute("MonsterPart") or item.Name:find("^Spider") and not item:IsA("BasePart")) then
			item:Destroy()
		elseif item.Parent then
			for class in JUNK do
				if item:IsA(class) then
					item:Destroy()
					break
				end
			end
		end
	end
	local parts = {}
	for _, item in body:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanTouch, item.CanQuery = false, false
			table.insert(parts, item)
		end
	end
	local soul = body:FindFirstChildOfClass("Humanoid") -- нужен только одежде
	if soul then
		soul.BreakJointsOnDeath, soul.RequiresNeck, soul.DisplayDistanceType, soul.HealthDisplayType = false, false, Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
		soul.EvaluateStateMachine = false
	end
	body.Name = "Тело"
	local function freeze()
		for _, part in parts do
			part.Anchored, part.CanCollide = true, false
		end
	end
	if still then
		freeze()
	end
	task.defer(function() -- прежнее тело к этому мигу уже убрано
		local all = folder:GetChildren()
		if #all >= MOST then
			all[1]:Destroy()
		end
		body.Parent = folder
		if not still then
			task.wait(5)
			freeze()
		end
		task.wait(STAY - 5)
		body:Destroy()
	end)
	return body
end
-- Умирающий не рассыпается на куски, а обмякает
local function watch(model)
	local humanoid = model:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	humanoid.BreakJointsOnDeath = false
	api.connect(humanoid.Died, function()
		task.wait()
		local root = model:FindFirstChild("HumanoidRootPart")
		if shared.Limp and root and not root.Anchored and not model:FindFirstChild("Limp", true) and not model:GetAttribute("Pinned") then
			shared.Limp(model)
		end
	end)
end
local function clear()
	local count = #folder:GetChildren()
	folder:ClearAllChildren()
	for _, item in workspace:GetChildren() do
		if item.Name == "HarkenLance" and item:GetAttribute("Done") then -- сцена доиграла: остались иглы
			item:Destroy()
		end
	end
	return count
end
shared.Bodies = { leave = leave, watch = watch, clear = clear }
api.onStop(function()
	shared.Bodies = nil
	workspace:SetAttribute("BodiesClean", nil)
end)
local pressed = 0
api.onInput(function(player, kind, value)
	if player.UserId == game.CreatorId and kind == "button" and value == "BodiesClean" and os.clock() - pressed > 0.4 then
		pressed = os.clock()
		local mark, count = pressed, clear()
		workspace:SetAttribute("BodiesClean", if count > 0 then `Убрано: {count}` else "Тел нет")
		task.wait(2)
		if pressed == mark then
			workspace:SetAttribute("BodiesClean", nil)
		end
	end
end)
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, watch)
	api.connect(player.CharacterRemoving, function(character)
		if not player:GetAttribute("MonsterKind") then
			leave(character)
		end
	end)
	if player.Character then
		watch(player.Character)
	end
end)
return "Тела лежат " .. STAY .. " секунд"
