-- Сохранение прав, тегов, способностей и побед.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

export type Profile = {
	rank: number,
	grants: { [string]: boolean },
	tag: string?,
	tagColor: string?,
	muted: boolean?,
	wins: number,
}

local Data = {}
local profiles: { [Player]: Profile } = {}
local loaded: { [Player]: boolean? } = {}
local approved: { [string]: boolean? } = {}

local function open(name: string): any
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(name)
	end)
	return if ok then store else nil
end

local playerStore = open("Players_v1")
local globalStore = open("Global_v1")

local function blank(): Profile
	return { rank = 0, grants = {}, wins = 0 }
end

function Data.load(player: Player): Profile
	local profile = blank()
	local ok: boolean, saved: any = false, nil
	if playerStore then
		for attempt = 1, 3 do
			ok, saved = pcall(function()
				return playerStore:GetAsync("u" .. player.UserId)
			end)
			if ok then
				break
			end
			task.wait(attempt)
		end
	end
	if ok and type(saved) == "table" then
		for key, value in saved do
			(profile :: any)[key] = value
		end
	end
	-- Если чтение не удалось, не сохраняем: иначе пустой профиль затрёт настоящий.
	loaded[player] = ok
	profiles[player] = profile
	return profile
end

function Data.get(player: Player): Profile
	return profiles[player] or blank()
end

function Data.isReady(player: Player): boolean
	return profiles[player] ~= nil
end

function Data.save(player: Player)
	local profile = profiles[player]
	if not profile or not loaded[player] then
		return
	end
	local ok, err = pcall(function()
		playerStore:SetAsync("u" .. player.UserId, profile)
	end)
	if not ok then
		warn("[Data] не сохранено:", player.Name, err)
	end
end

function Data.release(player: Player)
	Data.save(player)
	profiles[player] = nil
	loaded[player] = nil
end

function Data.isApproved(id: number): boolean
	return approved[tostring(id)] == true
end

function Data.approvedList(): { string }
	local list = {}
	for id in approved do
		table.insert(list, id)
	end
	table.sort(list)
	return list
end

function Data.setApproved(id: number, value: boolean)
	local key = tostring(id)
	approved[key] = value or nil
	if globalStore then
		local ok, err = pcall(function()
			globalStore:UpdateAsync("approvedIds", function(old)
				local ids = if type(old) == "table" then old else {}
				ids[key] = if value then true else nil
				return ids
			end)
		end)
		if not ok then
			warn("[Data] список require не сохранён:", err)
		end
	end
end

function Data.start()
	if globalStore then
		task.spawn(function()
			local ok, ids = pcall(function()
				return globalStore:GetAsync("approvedIds")
			end)
			if ok and type(ids) == "table" then
				for id in ids do
					approved[id] = true
				end
			end
		end)
	end
	game:BindToClose(function()
		local left = 0
		for _, player in Players:GetPlayers() do
			left += 1
			task.spawn(function()
				Data.save(player)
				left -= 1
			end)
		end
		local deadline = os.clock() + 20
		while left > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return Data
