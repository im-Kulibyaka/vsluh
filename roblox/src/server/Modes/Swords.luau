local Players = game:GetService("Players")
local Abilities = require(script.Parent.Parent.Abilities)

local GOAL = 10
local kills = {}

return {
	Name = "swords",
	Title = "Битва на мечах",
	Help = `первый, кто наберёт {GOAL} побед над соперниками, выигрывает!`,
	Map = "arena",
	MinPlayers = 2,
	Duration = 180,
	Start = function(round)
		kills = {}
		local function equip(player)
			local character = player.Character
			local humanoid = character and character:WaitForChild("Humanoid", 5)
			if not humanoid or not round.Running then
				return
			end
			local sword = Abilities.give(player, "sword")
			if sword then
				round.add(sword)
			end
			round.connect(humanoid.Died, function()
				local killer = Players:GetPlayerByUserId(humanoid:GetAttribute("LastHitBy") or 0)
				if killer and killer ~= player then
					kills[killer] = (kills[killer] or 0) + 1
					round.score(`{killer.DisplayName}: {kills[killer]}/{GOAL}`)
					if kills[killer] >= GOAL then
						round.finish({ killer })
					end
				end
			end)
		end
		for _, player in round.Players() do
			task.spawn(equip, player)
			round.connect(player.CharacterAdded, function()
				equip(player)
			end)
		end
	end,
	TimeUp = function(round)
		local best, winners = 1, {}
		for _, player in round.Players() do
			local value = kills[player] or 0
			if value > best then
				best, winners = value, { player }
			elseif value == best then
				table.insert(winners, player)
			end
		end
		return winners
	end,
}
