--!strict
-- Дневник игры: ошибки сервера и устройств и короткие показания (кадры, память, карта) пишутся в DataStore, чтобы их можно было прочитать
-- и тогда, когда в игре уже никого нет (tools/roblox.py journal). Личного здесь нет: ни имён, ни чата.
local DataStoreService = game:GetService("DataStoreService")
local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local KEEP, LONG, REPORTS = 70, 420, 60 -- сколько разных ошибок храним, их длина и число показаний
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Journal") :: RemoteEvent
if RunService:IsStudio() then
	return
end

type Entry = { text: string, who: string, count: number, last: number, version: number }
local errors: { [string]: Entry } = {}
local reports: { { at: number, version: number, text: string } } = {}
local dirty = false

local function clean(text: string): string
	for _, player in Players:GetPlayers() do -- имена в записях не нужны
		for _, name in { player.Name, player.DisplayName } do
			if #name > 2 then
				text = text:gsub((name:gsub("%p", "%%%0")), "игрок")
			end
		end
	end
	text = text:sub(1, LONG)
	while #text > 0 and not utf8.len(text) do -- не рвём букву пополам
		text = text:sub(1, -2)
	end
	return text
end
local function note(who: string, text: string)
	text = clean(text)
	local key = who .. text:gsub("%d+", "#") -- одна и та же ошибка с разными числами - одна запись
	local entry = errors[key]
	if not entry then
		local kinds = 0
		for _ in errors do
			kinds += 1
		end
		if kinds >= KEEP then
			return
		end
		entry = { text = text, who = who, count = 0, last = 0, version = game.PlaceVersion }
		errors[key] = entry
	end
	entry.count += 1
	entry.last, dirty = os.time(), true
end

LogService.MessageOut:Connect(function(text, kind)
	if kind == Enum.MessageType.MessageError or kind == Enum.MessageType.MessageWarning then
		note("сервер", text)
	end
end)
local spent: { [Player]: number } = {}
remote.OnServerEvent:Connect(function(player, kind, text)
	spent[player] = (spent[player] or 0) + 1
	if type(text) ~= "string" or #text > 2000 or not utf8.len(text) or spent[player] > 120 then
		return
	elseif kind == "error" then
		note("устройство", text)
	elseif kind == "report" then
		table.insert(reports, { at = os.time(), version = game.PlaceVersion, text = clean(text) })
		dirty = true
	end
end)
Players.PlayerRemoving:Connect(function(player)
	spent[player] = nil
end)

local function save()
	if not dirty then
		return
	end
	dirty = false
	local found, seen = errors, reports
	errors, reports = {}, {}
	local ok = pcall(function()
		DataStoreService:GetDataStore("Live_v1"):UpdateAsync("journal", function(old: any)
			local all: any = if type(old) == "table" then old else {}
			all.errors, all.reports = all.errors or {}, all.reports or {}
			local order = {}
			for key, entry in found do
				local past = all.errors[key]
				all.errors[key] = { text = entry.text, who = entry.who, count = entry.count + (if past then past.count else 0), last = entry.last, version = entry.version }
			end
			for key in all.errors do
				table.insert(order, key)
			end
			table.sort(order, function(a, b)
				return all.errors[a].last > all.errors[b].last
			end)
			for index = KEEP + 1, #order do -- старое уступает место новому
				all.errors[order[index]] = nil
			end
			for _, item in seen do
				table.insert(all.reports, item)
			end
			while #all.reports > REPORTS do
				table.remove(all.reports, 1)
			end
			return all
		end)
	end)
	if not ok then -- не записалось: сохраним в следующий раз
		for key, entry in found do
			errors[key] = errors[key] or entry
		end
		for index, item in seen do
			table.insert(reports, index, item)
		end
		dirty = true
	end
end
task.spawn(function()
	while true do
		task.wait(40)
		save()
	end
end)
game:BindToClose(save)
