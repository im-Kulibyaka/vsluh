local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = script.Parent
local Config = require(ReplicatedStorage.Shared.Config)
local Map = require(Game.Map)
Map.load(Config.StartMap) -- раньше остального, чтобы игрокам было где появиться

local Abilities = require(Game.Abilities)
local Chat = require(Game.Chat)
local Data = require(Game.Data)
local ModeService = require(Game.ModeService)
local Perms = require(Game.Perms)
local Registry = require(Game.Registry)
local Remotes = require(Game.Remotes)

Data.start()
ModeService.init(Game.Modes)
Registry.start(Game.Commands)
Chat.start()

local function onPlayer(player: Player)
	Perms.prepare(player)
	local profile = Data.load(player)
	if player.Parent ~= Players then
		return -- вышел, пока грузились данные
	end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local wins = Instance.new("IntValue")
	wins.Name = "Победы"
	wins.Value = profile.wins
	wins.Parent = stats
	stats.Parent = player
	Perms.publish(player)
	Abilities.start(player)
	Chat.refresh()
end

Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(function(player)
	Data.release(player)
	Perms.clear(player)
end)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

-- Панель: сервер сам проверяет права, клиенту не верим.
local lastRun: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
Remotes.Run.OnServerEvent:Connect(function(player: Player, line: unknown)
	local now = os.clock()
	if type(line) ~= "string" or #line > 1000 or now - (lastRun[player] or 0) < 0.15 then
		return
	end
	lastRun[player] = now
	Registry.execute(player, line)
end)

Remotes.GetPanel.OnServerInvoke = function(player: Player)
	local list = {}
	for _, command in Registry.available(player) do
		table.insert(list, {
			Name = command.Name,
			Category = command.Category,
			Args = command.Args,
			Help = command.Help,
			Staff = command.Rank > 0,
		})
	end
	return list
end

-- Команды извне: tools/roblox.py cmd "..." (нужен ключ Open Cloud владельца игры).
task.spawn(function()
	local ok, err = pcall(function()
		MessagingService:SubscribeAsync(Config.LiveTopic, function(message)
			local decoded, data = pcall(function()
				return HttpService:JSONDecode(message.Data)
			end)
			if decoded and type(data) == "table" and type(data.command) == "string" then
				print("[Извне]", data.command)
				Registry.execute(nil, data.command)
			end
		end)
	end)
	if not ok then
		warn("[Извне] канал недоступен (в Studio это нормально):", err)
	end
end)

print("Игра готова")
