-- Бэкрумс на сервере: те же стены, что строит телефон (src/client/Rooms), только без вида, вокруг каждого игрока. Нужны
-- мишеням, ударам и броскам, которые считает сервер. Лежат в камере: её содержимое игрокам не пересылается.
local api = ...
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Land, Rooms = require(ReplicatedStorage:WaitForChild("Land", 5)), require(ReplicatedStorage:WaitForChild("Rooms", 5))
local home = Instance.new("Camera")
home.Name = "RoomsServer"
api.add(home, workspace)

local AROUND = 1.3 -- в кусках
local chunks, current = {}, nil
local function wall(size, at, parent)
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Locked, part.Transparency = "wall", true, true, 1
	part.Size, part.Position, part.Parent = size, at, parent
end
api.spawn(function()
	while true do
		local seed = Land.rooms()
		if seed ~= current then
			home:ClearAllChildren()
			table.clear(chunks)
			current = seed
		end
		if seed then
			local need = {}
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root then
					local x, z = (root.Position.X + Rooms.CELL / 2) / Rooms.SIDE, (root.Position.Z + Rooms.CELL / 2) / Rooms.SIDE
					for dx = -2, 2 do
						for dz = -2, 2 do
							local key = Vector3.new(x // 1 + dx, 0, z // 1 + dz)
							if Vector2.new(key.X + 0.5 - x, key.Z + 0.5 - z).Magnitude < AROUND then
								need[key] = true
							end
						end
					end
				end
			end
			for key in need do
				if not chunks[key] then
					local model = Instance.new("Model")
					for _, block in (Rooms.chunk(key.X, key.Z, seed)) do
						if block.kind == "wall" then
							wall(block.size, block.at, model)
						end
					end
					local middle = Vector3.new((key.X + 0.5) * Rooms.SIDE - Rooms.CELL / 2, Rooms.FLOOR, (key.Z + 0.5) * Rooms.SIDE - Rooms.CELL / 2)
					wall(Vector3.new(Rooms.SIDE, 1, Rooms.SIDE), middle - Vector3.new(0, 0.5, 0), model)
					wall(Vector3.new(Rooms.SIDE, 1, Rooms.SIDE), middle + Vector3.new(0, Rooms.HEIGHT + 0.5, 0), model)
					model.Parent = home
					chunks[key] = model
					task.wait()
				end
			end
			for key, model in chunks do
				if not need[key] then
					model:Destroy()
					chunks[key] = nil
				end
			end
		end
		task.wait(0.3)
	end
end)
return "Комнаты на сервере готовы"
