-- Игроки видят от первого лица. У владельца камера обычная; вид со стороны остаётся и монстру, и тому, кто вселился.
-- У игроков из OWNERS есть предмет «Камера»: касание с ним в руке включает вид от третьего лица, ещё одно - возвращает обычный.
local api = ...
local Players = game:GetService("Players")
local OUT = 14 -- на столько камера отъезжает, когда возвращается вид со стороны
local starter = game:GetService("StarterPlayer")
local LEAST, MOST = starter.CameraMinZoomDistance, starter.CameraMaxZoomDistance
local OWNERS = { [11686106729] = true } -- NIKILS_112232
local modes = {} -- игрок -> вид, который стоит сейчас

local function set(player, first)
	if modes[player] == first then
		return
	end
	modes[player] = first
	if first then
		player.CameraMinZoomDistance = LEAST
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = MOST
		api.camera(player, { MaxZoom = MOST })
		player.CameraMinZoomDistance = OUT -- отодвигаем камеру от головы, потом снова разрешаем приближать
		task.delay(0.6, function()
			if player.Parent and modes[player] ~= true then
				player.CameraMinZoomDistance = LEAST
			end
		end)
	end
end
local function wanted(player)
	return player.UserId ~= game.CreatorId and not player:GetAttribute("IsMonster") and not player:FindFirstChild("PossessTarget") and not player:GetAttribute("ThirdPerson")
end

local function part(tool, name, size, place, color, shape)
	local item = Instance.new("Part")
	item.Name, item.Size, item.Color, item.Material = name, size, Color3.fromHex(color), Enum.Material.SmoothPlastic
	item.CanCollide, item.Massless = false, true
	if shape then
		item.Shape = shape
	end
	item.Parent = tool
	local handle = tool:FindFirstChild("Handle")
	if item ~= handle then
		item.CFrame = handle.CFrame * place
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = handle, item, item
	end
	return item
end
local function give(player)
	local backpack = player:WaitForChild("Backpack", 10)
	if not backpack or backpack:FindFirstChild("Камера") or player.Character and player.Character:FindFirstChild("Камера") then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name, tool.ToolTip, tool.CanBeDropped = "Камера", "Касание: вид от 3 лица", false
	tool.Grip = CFrame.new(0, -0.1, 0.1)
	part(tool, "Handle", Vector3.new(1.1, 0.75, 0.5), nil, "#33353B")
	part(tool, "Top", Vector3.new(0.45, 0.18, 0.4), CFrame.new(0, 0.45, 0), "#4A4D54")
	part(tool, "Lens", Vector3.new(0.35, 0.5, 0.5), CFrame.new(0, 0, -0.4) * CFrame.Angles(0, math.rad(90), 0), "#1B1C20", Enum.PartType.Cylinder)
	local lamp = part(tool, "Lamp", Vector3.new(0.14, 0.14, 0.14), CFrame.new(0.4, 0.45, 0), "#8C2F2F", Enum.PartType.Ball)
	local function show()
		local on = player:GetAttribute("ThirdPerson") == true
		lamp.Color = Color3.fromHex(if on then "#3DFF6E" else "#8C2F2F") -- зелёный огонёк: вид со стороны включён
		lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	tool.Activated:Connect(function()
		player:SetAttribute("ThirdPerson", if player:GetAttribute("ThirdPerson") then nil else true)
		show()
	end)
	show()
	api.add(tool, backpack)
end
api.eachPlayer(function(player)
	if OWNERS[player.UserId] then
		api.connect(player.CharacterAdded, function()
			task.wait(0.5)
			give(player)
		end)
		if player.Character then
			give(player)
		end
	end
end)
api.spawn(function()
	while true do
		for _, player in Players:GetPlayers() do
			set(player, wanted(player))
		end
		task.wait(0.15)
	end
end)
api.connect(Players.PlayerRemoving, function(player)
	modes[player] = nil
end)
api.onStop(function()
	for _, player in Players:GetPlayers() do
		set(player, false)
	end
end)
return `Вид от первого лица, игроков сейчас: {#Players:GetPlayers()}`
