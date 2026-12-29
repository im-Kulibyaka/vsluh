local RunService = game:GetService("RunService")

local alive = {}

return {
	Name = "lava",
	Title = "Лава",
	Help = "поднимайтесь на башню, лава растёт!",
	Map = "tower",
	MinPlayers = 1,
	Duration = 150,
	Start = function(round)
		alive = {}
		for _, player in round.Players() do
			alive[player] = true
		end
		local lava = round.add(Instance.new("Part"))
		lava.Name = "Lava"
		lava.Anchored = true
		lava.CanCollide = false
		lava.Material = Enum.Material.Neon
		lava.Color = Color3.fromHex("#FF6A1A")
		lava.Transparency = 0.15
		lava.Size = Vector3.new(400, 1, 400)
		lava.Position = Vector3.new(0, -20, 0)
		lava.Parent = workspace

		local started = os.clock()
		round.connect(RunService.Heartbeat, function()
			-- 10 секунд форы, затем 1,3 стада в секунду
			local level = -12 + math.max(0, os.clock() - started - 10) * 1.3
			lava.Position = Vector3.new(0, level, 0)
			local count = 0
			for _, player in round.Players() do
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if alive[player] and humanoid and root then
					if humanoid.Health <= 0 or root.Position.Y - 2.5 < level then
						alive[player] = nil
						humanoid.Health = 0
					elseif root.Position.Y > 186 then
						round.finish({ player })
						return
					end
				elseif alive[player] then
					alive[player] = nil
				end
				if alive[player] then
					count += 1
				end
			end
			round.score(`Осталось игроков: {count}`)
			if count == 0 then
				round.finish({})
			end
		end)
	end,
	TimeUp = function(round)
		local winners = {}
		for _, player in round.Players() do
			if alive[player] then
				table.insert(winners, player)
			end
		end
		return winners
	end,
}
