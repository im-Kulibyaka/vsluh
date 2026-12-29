-- Кто что может. Ранг открывает набор команд, а /grant выдаёт отдельные команды поверх ранга.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(script.Parent.Data)

local Perms = {}
Perms.OWNER = 4
Perms.CONSOLE = 5

local groupOwners: { [number]: boolean } = {}

-- Вызывается один раз при входе: GetRankInGroup ходит в сеть.
function Perms.prepare(player: Player)
	if Config.CreatorIsOwner and game.CreatorType == Enum.CreatorType.Group then
		local ok, rank = pcall(function()
			return player:GetRankInGroup(game.CreatorId)
		end)
		groupOwners[player.UserId] = ok and rank == 255
	end
end

function Perms.isRootOwner(player: Player): boolean
	if RunService:IsStudio() then
		return true -- при проверке в Studio вы всегда владелец
	end
	if Config.CreatorIsOwner and game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true
	end
	return groupOwners[player.UserId] == true or table.find(Config.Owners, player.UserId) ~= nil
end

function Perms.rank(player: Player?): number
	if not player then
		return Perms.CONSOLE
	end
	if Perms.isRootOwner(player) then
		return Perms.OWNER
	end
	return Data.get(player).rank
end

function Perms.can(player: Player?, command: any): boolean
	if Perms.rank(player) >= command.Rank then
		return true
	end
	return player ~= nil and Data.get(player).grants[command.Name] == true
end

-- strict: для наказаний и прав нужен ранг строго выше, чем у цели.
-- Игрок без ранга с выданной командой действует как VIP, то есть на обычных игроков.
function Perms.canTarget(player: Player?, target: Player, strict: boolean?): boolean
	if player == target then
		return true
	end
	local mine, theirs = math.max(Perms.rank(player), 1), Perms.rank(target)
	if strict then
		return mine > theirs
	end
	return mine >= theirs
end

-- Передаёт тег и ранг клиентам: ими пользуются чат, табличка над головой и панель.
function Perms.publish(player: Player)
	local profile = Data.get(player)
	local rank = Perms.rank(player)
	local info = Config.Ranks[rank]
	player:SetAttribute("Rank", rank)
	player:SetAttribute("Tag", profile.tag or info.Tag)
	player:SetAttribute("TagColor", profile.tagColor or info.Color)
	player:SetAttribute("PermsVersion", ((player:GetAttribute("PermsVersion") or 0) :: number) + 1)
end

function Perms.clear(player: Player)
	groupOwners[player.UserId] = nil
end

return Perms
