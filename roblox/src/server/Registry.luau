-- Реестр команд. Каждый модуль в папке Commands возвращает список команд,
-- и они сами появляются в чате и в панели.
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local Perms = require(script.Parent.Perms)
local Remotes = require(script.Parent.Remotes)
local Text = require(script.Parent.Text)

export type Context = {
	Player: Player?,
	Rank: number,
	Raw: string,
	fail: (message: string) -> never,
	targets: (text: string?, strict: boolean?) -> { Player },
	rest: (index: number) -> string,
	number: (text: string?, default: number?, min: number, max: number) -> number,
	filter: (text: string) -> string,
}

export type Command = {
	Name: string,
	Alias: string?,
	Category: string,
	Rank: number, -- минимальный ранг
	Args: string,
	Help: string,
	OwnerOnly: boolean?, -- нельзя выдать через /grant
	Run: (ctx: Context, args: { string }) -> string?,
}

local Registry = {}
local commands: { Command } = {}
local lookup: { [string]: Command } = {}
local chatCommands: { [string]: TextChatCommand } = {}
local started = false

function Registry.find(name: string): Command?
	return lookup[Text.lower((name:gsub("^/", "")))]
end

function Registry.available(player: Player?): { Command }
	local list = {}
	for _, command in commands do
		if Perms.can(player, command) then
			table.insert(list, command)
		end
	end
	return list
end

local function matches(player: Player, query: string): boolean
	return Text.lower(player.Name):sub(1, #query) == query or Text.lower(player.DisplayName):sub(1, #query) == query
end

local function findPlayers(source: Player?, text: string, fail: (string) -> never): { Player }
	local everyone = Players:GetPlayers()
	local found, seen = {}, {}
	local function add(player: Player)
		if not seen[player] then
			seen[player] = true
			table.insert(found, player)
		end
	end
	for query in Text.lower(text):gmatch("[^,]+") do
		query = query:gsub("^@", "")
		if query == "me" or query == "я" then
			if source then
				add(source)
			end
		elseif query == "all" or query == "все" then
			for _, player in everyone do
				add(player)
			end
		elseif query == "others" or query == "другие" then
			for _, player in everyone do
				if player ~= source then
					add(player)
				end
			end
		elseif query == "random" or query == "случайный" then
			if #everyone > 0 then
				add(everyone[math.random(#everyone)])
			end
		else
			local hits = {}
			for _, player in everyone do
				if player.Name:lower() == query then
					hits = { player }
					break
				elseif matches(player, query) then
					table.insert(hits, player)
				end
			end
			if #hits > 1 then
				fail(`«{query}» подходит нескольким игрокам, напишите имя полнее`)
			end
			if hits[1] then
				add(hits[1])
			end
		end
	end
	if #found == 0 then
		fail(`Игрок «{text}» не найден`)
	end
	return found
end

local function context(player: Player?, line: string, starts: { number }): Context
	local ctx = {} :: any
	ctx.Player = player
	ctx.Rank = Perms.rank(player)
	ctx.Raw = line

	function ctx.fail(message: string): never
		error({ message = message })
	end

	-- Без имени цель — сам игрок. Недоступные цели отсекаются.
	function ctx.targets(text: string?, strict: boolean?): { Player }
		if not text or text == "" then
			if not player then
				ctx.fail("Укажите игрока")
			end
			return { player :: Player }
		end
		local allowed = {}
		for _, target in findPlayers(player, text, ctx.fail) do
			if Perms.canTarget(player, target, strict) then
				table.insert(allowed, target)
			end
		end
		if #allowed == 0 then
			ctx.fail("Недостаточно прав для этого игрока")
		end
		return allowed
	end

	-- Весь текст, начиная с аргумента index (кавычки и пробелы сохраняются).
	function ctx.rest(index: number): string
		local from = starts[index + 1]
		return if from then (line:sub(from):gsub("%s+$", "")) else ""
	end

	function ctx.number(text: string?, default: number?, min: number, max: number): number
		if text == nil and default then
			return default
		end
		local value = tonumber(text)
		if not value or value ~= value then
			ctx.fail(`Нужно число от {min} до {max}`)
		end
		return math.clamp(value :: number, min, max)
	end

	function ctx.filter(text: string): string
		local safe = Text.filter(text, player)
		if not safe then
			ctx.fail("Фильтр текста Roblox сейчас недоступен, попробуйте ещё раз")
		end
		return safe :: string
	end

	return ctx
end

-- Единственная точка запуска: чат, панель и внешние команды идут через неё.
function Registry.execute(player: Player?, line: string): (boolean, string?)
	line = line:gsub("^%s*/?", "")
	-- Привычная запись require(123).load("x") работает и без имени команды.
	if line:find("^require%s*%(") then
		line = "require " .. line
	end
	local words, starts = Text.split(line)
	local name = table.remove(words, 1)
	if not name then
		return false, nil
	end
	local command = Registry.find(name)
	-- Игрок, которому ничего не выдано, не должен узнать, что команды вообще есть.
	if player and #Registry.available(player) == 0 then
		return false, "denied"
	end
	if not command then
		Remotes.toast(player, `Нет команды /{name}. Список: /cmds`, true)
		return false, `Нет команды /{name}`
	end
	if not Perms.can(player, command) then
		Remotes.toast(player, `Команда /{command.Name} вам не выдана`, true)
		return false, "denied"
	end
	local ok, result = pcall(command.Run, context(player, line, starts), words)
	if ok then
		if result then
			Remotes.toast(player, result)
		end
		return true, result
	end
	local message
	if type(result) == "table" and (result :: any).message then
		message = (result :: any).message
	else
		warn(`[Команда /{command.Name}]`, result)
		message = `Ошибка в /{command.Name}: {result}`
	end
	Remotes.toast(player, message, true)
	return false, message
end

-- Убирает команду. Можно вызывать на работающем сервере.
function Registry.remove(name: string)
	local command = lookup[name]
	if not command then
		return
	end
	table.remove(commands, table.find(commands, command))
	for key, value in lookup do
		if value == command then
			lookup[key] = nil
		end
	end
	local chatCommand = chatCommands[command.Name]
	if chatCommand then
		chatCommand:Destroy()
		chatCommands[command.Name] = nil
	end
end

-- Добавляет команду или заменяет команду с тем же именем. Работает и на идущем сервере.
function Registry.add(command: Command)
	local old = lookup[command.Name]
	assert(not old or old.Name == command.Name, "Имя занято: " .. command.Name)
	local sameAlias = if command.Alias then lookup[command.Alias] else nil
	assert(not sameAlias or sameAlias.Name == command.Name, "Имя занято: " .. (command.Alias or ""))
	Registry.remove(command.Name)

	table.insert(commands, command)
	lookup[command.Name] = command
	if command.Alias then
		lookup[command.Alias] = command
	end
	table.sort(commands, function(a, b)
		if a.Category ~= b.Category then
			return a.Category < b.Category
		end
		return a.Name < b.Name
	end)

	local chatCommand = Instance.new("TextChatCommand")
	chatCommand.Name = "Cmd_" .. command.Name
	chatCommand.PrimaryAlias = "/" .. command.Name
	if command.Alias then
		chatCommand.SecondaryAlias = "/" .. command.Alias
	end
	chatCommand.AutocompleteVisible = false
	chatCommand.Triggered:Connect(function(source: TextSource, text: string)
		local player = Players:GetPlayerByUserId(source.UserId)
		if player then
			Registry.execute(player, text)
		end
	end)
	chatCommand.Parent = TextChatService
	chatCommands[command.Name] = chatCommand

	if started then
		for _, player in Players:GetPlayers() do
			Perms.publish(player) -- панели перечитают список команд
		end
	end
end

function Registry.start(folder: Instance)
	for _, module in folder:GetChildren() do
		if module:IsA("ModuleScript") then
			for _, command: Command in (require :: any)(module) do
				assert(not lookup[command.Name], "Повтор команды " .. command.Name)
				Registry.add(command)
			end
		end
	end
	started = true
end

return Registry
