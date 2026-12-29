local seconds = {}

local function rootOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then character:FindFirstChild("HumanoidRootPart") else nil
end

return {
	Name = "tag",
	Title = "Догонялки",
	Help = "водящий светится красным. Побеждает тот, кто водил меньше всех!",
	Map = "islands",
	MinPlayers = 2,
	Duration = 120,
	Start = function(round)
		seconds = {}
		for _, player in round.Players() do
			seconds[player] = 0
		end
		local mark = round.add(Instance.new("Highlight"))
		mark.FillColor = Color3.fromHex("#FF3B3B")
		mark.Parent = workspace
		local list = round.Players()
		local it = list[math.random(#list)]
		local canPassAt = os.clock() + 5
		task.spawn(function()
			while round.Running do
				local players = round.Players()
				if #players < 2 then
					round.finish(players)
					return
				end
				if not table.find(players, it) then
					it = players[math.random(#players)]
				end
				seconds[it] += 0.1
				mark.Adornee = it.Character
				round.score(`Водит: {it.DisplayName}`)
				local root = rootOf(it)
				if root and os.clock() >= canPassAt then
					for _, player in players do
						local other = rootOf(player)
						if player ~= it and other and (other.Position - root.Position).Magnitude < 5.5 then
							it = player
							canPassAt = os.clock() + 2
							break
						end
					end
				end
				task.wait(0.1)
			end
		end)
	end,
	TimeUp = function(round)
		local best, winners = math.huge, {}
		for _, player in round.Players() do
			local value = seconds[player] or 0
			if value < best - 0.01 then
				best, winners = value, { player }
			elseif math.abs(value - best) <= 0.01 then
				table.insert(winners, player)
			end
		end
		return winners
	end,
}
