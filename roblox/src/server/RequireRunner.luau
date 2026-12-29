-- Разбирает и выполняет записи вида:
--   123456789
--   require(123456789)
--   require(123456789).load("Name")
--   require(123456789):Start(me, 5, true)
-- Свой разбор нужен, чтобы не включать loadstring на сервере.
local RequireRunner = {}

export type Step = { kind: "index" | "method" | "call", name: string?, args: { any }?, count: number? }

local ME = {} -- метка: подставить игрока, который запустил команду

function RequireRunner.parse(text: string): (number?, { Step } | string)
	local position = 1
	local function skip()
		position = text:find("%S", position) or #text + 1
	end
	local function take(pattern: string): string?
		skip()
		local first, last, capture = text:find("^" .. pattern, position)
		if first then
			position = last :: number + 1
			return (capture or text:sub(first, last)) :: string
		end
		return nil
	end

	local wrapped = take("require%s*%(") ~= nil
	local digits = take("(%d+)")
	local id = tonumber(digits)
	if not id then
		return nil, "Нужен числовой ID модуля: require(123456789)"
	end
	if wrapped and not take("%)") then
		return nil, "Не закрыта скобка после ID"
	end

	local function value(): (boolean, any)
		skip()
		local quote = text:sub(position, position)
		if quote == '"' or quote == "'" then
			local closing = text:find(quote, position + 1, true)
			if not closing then
				return false, "Не закрыта кавычка"
			end
			local result = text:sub(position + 1, closing - 1)
			position = closing + 1
			return true, result
		end
		local number = take("(%-?%d+%.?%d*)")
		if number then
			return true, tonumber(number)
		end
		local word = take("([%a_][%w_]*)")
		if word == "true" then
			return true, true
		elseif word == "false" then
			return true, false
		elseif word == "nil" then
			return true, nil
		elseif word == "me" then
			return true, ME
		end
		return false, 'Аргументы: "текст", число, true, false, nil или me'
	end

	local steps: { Step } = {}
	while true do
		skip()
		if position > #text or (take(";") and position > #text) then
			return id, steps
		end
		if take("%(") then
			local args, count = {}, 0
			if not take("%)") then
				repeat
					local ok, result = value()
					if not ok then
						return nil, result
					end
					count += 1
					args[count] = result
				until not take(",")
				if not take("%)") then
					return nil, "Не закрыта скобка с аргументами"
				end
			end
			table.insert(steps, { kind = "call", args = args, count = count })
		else
			local dot = take("([%.:])")
			local name = dot and take("([%a_][%w_]*)")
			if not name then
				return nil, `Непонятный текст: {text:sub(position, position + 20)}`
			end
			if dot == ":" and not text:find("^%s*%(", position) then
				return nil, `После :{name} нужны скобки`
			end
			table.insert(steps, { kind = if dot == ":" then "method" else "index", name = name })
		end
	end
end

function RequireRunner.run(id: number, steps: { Step }, player: Player?): (boolean, string)
	local ok, err = pcall(function()
		local current: any = (require :: any)(id)
		local owner: any = nil
		for _, step in steps do
			if step.kind == "call" then
				local args = table.clone(step.args :: { any })
				for index = 1, step.count :: number do
					if args[index] == ME then
						args[index] = player
					end
				end
				if owner ~= nil then
					current = current(owner, table.unpack(args, 1, step.count))
				else
					current = current(table.unpack(args, 1, step.count))
				end
				owner = nil
			else
				owner = if step.kind == "method" then current else nil
				current = current[step.name]
			end
		end
	end)
	return ok, if ok then "" else tostring(err)
end

return RequireRunner
