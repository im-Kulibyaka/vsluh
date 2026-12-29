-- Живое управление без перезапуска: команды и новый код приходят через MessagingService,
-- ответ каждого сервера пишется в DataStore, откуда его читает tools/roblox.py.
-- Отправить сюда что-либо может только владелец ключа Open Cloud и сам серверный код игры.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent
local Config = require(ReplicatedStorage.Shared.Config)
local Registry = require(Server.Registry)

local Live = {}

-- Доступно живому коду: local api = ...
local api = {
	Abilities = require(Server.Abilities),
	Chat = require(Server.Chat),
	Data = require(Server.Data),
	Map = require(Server.Map),
	ModeService = require(Server.ModeService),
	Perms = require(Server.Perms),
	Registry = Registry,
	Remotes = require(Server.Remotes),
	Text = require(Server.Text),
}

local serverName = if game.JobId ~= "" then game.JobId:sub(1, 8) else "studio"

local function reply(id: string, ok: boolean, text: string)
	local names = {}
	for _, player in Players:GetPlayers() do
		table.insert(names, player.Name)
	end
	local saved, err = pcall(function()
		DataStoreService:GetDataStore("Live_v1"):UpdateAsync("result", function(old)
			local result = if type(old) == "table" and old.id == id then old else { id = id, servers = {} }
			result.servers[serverName] = { ok = ok, text = text:sub(1, 2000), players = names }
			return result
		end)
	end)
	if not saved then
		warn("[Живое] ответ не записан:", err)
	end
end

local function runCode(code: string): (boolean, string)
	local chunk, problem = loadstring(code, "live")
	if not chunk then
		return false, "Код не разобран: " .. tostring(problem)
	end
	local ok, result = pcall(chunk :: any, api)
	return ok, if result == nil then "Выполнено" else tostring(result)
end

-- Сообщение ограничено 1 КБ, поэтому код приходит частями в любом порядке.
local pending: { [string]: { count: number, parts: { [number]: string } } } = {}

local function receive(data: any)
	if type(data) ~= "table" or type(data.id) ~= "string" then
		return
	end
	local id: string = data.id
	if type(data.command) == "string" then
		print("[Живое]", data.command)
		local ok, text = Registry.execute(nil, data.command)
		reply(id, ok, text or "Выполнено")
	elseif type(data.code) == "string" and type(data.part) == "number" and type(data.total) == "number" then
		local entry = pending[id]
		if not entry then
			entry = { count = 0, parts = {} }
			pending[id] = entry
			task.delay(120, function()
				pending[id] = nil
			end)
		end
		if entry.parts[data.part] then
			return -- повторная доставка
		end
		entry.parts[data.part] = data.code
		entry.count += 1
		if entry.count == data.total then
			print("[Живое] код", id)
			local ok, text = runCode(table.concat(entry.parts))
			reply(id, ok, text)
		end
	end
end

function Live.start()
	task.spawn(function()
		for attempt = 1, 5 do
			local ok, err = pcall(function()
				MessagingService:SubscribeAsync(Config.LiveTopic, function(message)
					local decoded, data = pcall(function()
						return HttpService:JSONDecode(message.Data)
					end)
					if decoded then
						receive(data)
					end
				end)
			end)
			if ok then
				return
			end
			warn("[Живое] канал недоступен (в Studio это нормально):", err)
			task.wait(attempt * 10)
		end
	end)
end

return Live
