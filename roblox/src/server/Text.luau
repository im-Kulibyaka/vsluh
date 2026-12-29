-- Разбор строк и обязательная фильтрация текста, который видят другие игроки.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Config = require(ReplicatedStorage.Shared.Config)

local Text = {}

-- "a "b c" d" -> { "a", "b c", "d" }; второй результат — где в строке начинается каждый аргумент
function Text.split(line: string): ({ string }, { number })
	local words, starts = {}, {}
	local position = 1
	while true do
		local first = line:find("%S", position)
		if not first then
			break
		end
		table.insert(starts, first)
		local closing = if line:sub(first, first) == '"' then line:find('"', first + 1, true) else nil
		if closing then
			table.insert(words, line:sub(first + 1, closing - 1))
			position = closing + 1
		else
			local last = (line:find("%s", first) or #line + 1) - 1
			table.insert(words, line:sub(first, last))
			position = last + 1
		end
	end
	return words, starts
end

-- string.lower не знает кириллицу, поэтому переводим её сами.
function Text.lower(text: string): string
	if not utf8.len(text) then
		return text:lower()
	end
	local out = {}
	for _, code in utf8.codes(text) do
		if code >= 0x410 and code <= 0x42F then
			code += 32
		elseif code == 0x401 then
			code = 0x451
		end
		table.insert(out, utf8.char(code))
	end
	return table.concat(out):lower()
end

function Text.color(name: string?): string?
	if not name then
		return nil
	end
	local known = Config.Colors[Text.lower(name)]
	if known then
		return known
	end
	local hex = name:match("^#?(%x%x%x%x%x%x)$")
	return if hex then "#" .. hex:upper() else nil
end

function Text.filter(text: string, author: Player?): string?
	local userId = if author then author.UserId else game.CreatorId
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, userId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok then result else nil
end

return Text
