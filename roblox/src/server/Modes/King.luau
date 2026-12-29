local GOAL = 40
local points = {}

local function leaders(round)
	local best, list = 0, {}
	for _, player in round.Players() do
		local value = points[player] or 0
		if value > best then
			best, list = value, { player }
		elseif value == best and best > 0 then
			table.insert(list, player)
		end
	end
	return list, best
end

return {
	Name = "king",
	Title = "Царь горы",
	Help = `удержите золотую вершину {GOAL} секунд!`,
	Map = "arena",
	MinPlayers = 1,
	Duration = 180,
	Start = function(round)
		points = {}
		task.spawn(function()
			while round.Running do
				task.wait(1)
				local onTop = {}
				for _, player in round.Players() do
					local character = player.Character
					local root = character and character:FindFirstChild("HumanoidRootPart")
					local humanoid = character and character:FindFirstChildOfClass("Humanoid")
					if root and humanoid and humanoid.Health > 0 then
						local spot = root.Position
						if math.abs(spot.X) < 7 and math.abs(spot.Z) < 7 and spot.Y > 15 and spot.Y < 30 then
							table.insert(onTop, player)
						end
					end
				end
				-- Очки идут, только когда наверху один игрок.
				if #onTop == 1 then
					points[onTop[1]] = (points[onTop[1]] or 0) + 1
				end
				local list, best = leaders(round)
				round.score(if list[1] then `Лидер: {list[1].DisplayName} {best}/{GOAL}` else "Вершина свободна")
				if best >= GOAL then
					round.finish(list)
				end
			end
		end)
	end,
	TimeUp = function(round)
		return (leaders(round))
	end,
}
