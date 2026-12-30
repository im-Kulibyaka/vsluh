-- Панель запуска require-модулей. Только для владельца игры.
-- Модуль выполняется на сервере и может всё, поэтому доступ проверяется при каждом нажатии.
local api = ...
local TextChatService = game:GetService("TextChatService")
local Players = game:GetService("Players")

local RequireRunner = {}

type Step = { kind: "index" | "method" | "call", name: string?, args: { any }?, count: number? }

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

function RequireRunner.run(id: number, steps: { Step }, player: Player?): (boolean, string, any)
	local result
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
		result = current
	end)
	return ok, if ok then "" else tostring(err), result
end


local entered, gui = "", nil
local busy = false

local function say(text, color)
	local status = gui and gui:FindFirstChild("Status", true)
	if status then
		status.Text = text
		status.TextColor3 = Color3.fromHex(color or "#D5D7E2")
	end
end
local function refresh()
	local display = gui and gui:FindFirstChild("Display", true)
	if display then
		display.Text = if entered == "" then "ID модуля" else entered
	end
end

local function launch(player, text, withName)
	if busy then
		return
	end
	local id, steps = RequireRunner.parse(text)
	if not id then
		say(steps, "#FF8A8A")
		return
	end
	busy = true
	say(`Запускаю {id}...`)
	task.delay(15, function()
		busy = false -- модуль может ждать бесконечно
	end)
	print("[require]", player.Name, text)
	local ok, err, result = RequireRunner.run(id, steps, player)
	if ok and withName then
		-- Частые виды модулей: функция или таблица с load / Load / Fire
		local call = result
		if type(result) == "table" then
			call = result.load or result.Load or result.Fire or result.fire
		end
		if type(call) == "function" then
			ok, err = pcall(call, player.Name)
			err = tostring(err)
		else
			ok, err = false, "Модуль загружен, но не принимает ник"
		end
	end
	busy = false
	if ok then
		say(`Модуль {id} выполнен`, "#7BE0A6")
	else
		say(`Ошибка: {err:sub(1, 160)}`, "#FF8A8A")
	end
end

local function build(player)
	gui = Instance.new("ScreenGui")
	gui.Name = "RequirePanel"
	gui.ResetOnSpawn = false
	local frame = Instance.new("Frame")
	frame.Name = "Frame"
	frame.AnchorPoint = Vector2.new(1, 0.5)
	frame.Position = UDim2.new(1, -12, 0.42, 0)
	frame.Size = UDim2.fromOffset(280, 246)
	frame.BackgroundColor3 = Color3.fromHex("#1B1C24")
	frame.BackgroundTransparency = 0.1
	Instance.new("UICorner").Parent = frame
	frame.Parent = gui

	local function item(class, name, text, x, y, w, h, color, parent)
		local made = Instance.new(class)
		made.Name = name
		made.Text = text
		made.Font = Enum.Font.GothamBold
		made.TextSize = 15
		made.TextColor3 = Color3.new(1, 1, 1)
		made.Position = UDim2.fromOffset(x, y)
		made.Size = UDim2.fromOffset(w, h)
		if color then
			made.BackgroundColor3 = Color3.fromHex(color)
			Instance.new("UICorner").Parent = made
		else
			made.BackgroundTransparency = 1
		end
		if class == "TextButton" then
			made:SetAttribute("Live", true)
		end
		made.Parent = parent or frame
		return made
	end
	item("TextLabel", "Title", "Запуск require", 10, 6, 200, 26).TextXAlignment = Enum.TextXAlignment.Left
	item("TextButton", "ReqHide", "—", 236, 6, 36, 26, "#3A3D4D")
	item("TextLabel", "Display", "ID модуля", 8, 38, 264, 34, "#2B2E3B").TextSize = 18
	for index, key in { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "<", "C" } do
		local column, row = (index - 1) % 6, (index - 1) // 6
		item("TextButton", "ReqKey" .. key, key, 8 + column * 45, 78 + row * 40, 39, 35, "#3A3D4D")
	end
	item("TextButton", "ReqRun", "Запустить", 8, 160, 129, 38, "#7C5CFF")
	item("TextButton", "ReqRunName", "С моим ником", 143, 160, 129, 38, "#2FA866")
	local status = item("TextLabel", "Status", "Или в чат: /require require(ID).load(\"ник\")", 8, 202, 264, 40)
	status.TextSize = 12
	status.TextWrapped = true
	local show = item("TextButton", "ReqShow", "Require", 0, 0, 100, 40, "#7C5CFF", gui)
	show.AnchorPoint = Vector2.new(1, 0.5)
	show.Position = UDim2.new(1, -12, 0.42, 0)
	show.Visible = false
	refresh()
	api.add(gui, player:WaitForChild("PlayerGui"))
end

api.eachPlayer(function(player)
	if player.UserId == game.CreatorId then
		build(player)
	end
end)

api.onInput(function(player, kind, value)
	if player.UserId ~= game.CreatorId or kind ~= "button" or not gui then
		return
	end
	local key = value:match("^ReqKey(.)$")
	if key == "C" then
		entered = ""
	elseif key == "<" then
		entered = entered:sub(1, -2)
	elseif key and #entered < 18 then
		entered ..= key
	elseif value == "ReqHide" or value == "ReqShow" then
		gui.Frame.Visible = value == "ReqShow"
		gui.ReqShow.Visible = value == "ReqHide"
	elseif value == "ReqRun" or value == "ReqRunName" then
		if entered == "" then
			say("Сначала наберите ID", "#FF8A8A")
		else
			launch(player, entered, value == "ReqRunName")
		end
	end
	refresh()
end)

local command = Instance.new("TextChatCommand")
command.Name = "RequireCommand"
command.PrimaryAlias = "/require"
command.AutocompleteVisible = false
command.Triggered:Connect(function(source, text)
	local player = Players:GetPlayerByUserId(source.UserId)
	if player and player.UserId == game.CreatorId then
		launch(player, (text:gsub("^/require%s*", "", 1)), false)
	end
end)
api.add(command, TextChatService)

local id, steps = RequireRunner.parse('require(123).load("Имя", me)')
return `Панель готова, разбор {id == 123 and #steps == 2}`
