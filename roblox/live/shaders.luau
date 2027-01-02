-- Окно владельца «Шейдеры»: готовые наборы эффектов из Creator Store (бесплатные, владелец взял их себе). Можно включить несколько сразу;
-- видит их только владелец или все. Выбор запоминается. На экран их ставит src/client/Shaders.
local api = ...
local TEXT, DARK, LIGHT = Color3.fromHex("#F0F1F4"), Color3.fromHex("#282A2F"), Color3.fromHex("#DEE0E5")

local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function round(parent, radius)
	make("UICorner", parent, { CornerRadius = UDim.new(0, radius) })
end
local function button(parent, name, properties)
	local item = make("TextButton", nil, { Name = name, Font = Enum.Font.GothamBold, TextColor3 = TEXT, TextSize = 11, BackgroundColor3 = DARK, BackgroundTransparency = 0.5 })
	for key, value in properties do
		item[key] = value
	end
	item:SetAttribute("Live", true)
	round(item, 8)
	item.Parent = parent
	return item
end
-- Серая карточка с заголовком, крестиком и строкой состояния; перетаскивает её src/client/Drag
local function window(name, title, size)
	local gui = make("ScreenGui", nil, { Name = name, ResetOnSpawn = false, DisplayOrder = 5 })
	local card = make("Frame", gui, {
		Name = "Card", Position = UDim2.fromOffset(292, 8), Size = size, BackgroundColor3 = Color3.fromHex("#5E6169"), BackgroundTransparency = 0.25, Active = true, Visible = false,
	})
	card:SetAttribute("Drag", "-")
	round(card, 14)
	make("UIStroke", card, { Color = Color3.fromHex("#D6D8DE"), Transparency = 0.65 })
	make("TextLabel", card, {
		Text = title, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = TEXT, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(12, 4), Size = UDim2.fromOffset(120, 26),
	})
	make("TextLabel", card, {
		Name = "Status", Text = "", Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = LIGHT, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(134, 4), Size = UDim2.new(1, -176, 0, 26),
	})
	button(card, name .. "Close", { Text = "×", TextSize = 18, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), Size = UDim2.fromOffset(30, 26) })
	return gui, card
end
local function panel(owner, card, name, toggle)
	local function show()
		card.Visible = owner:GetAttribute("Panel") == name and owner:GetAttribute("MenuOpen") == true
	end
	api.connect(owner:GetAttributeChangedSignal("Panel"), show)
	api.connect(owner:GetAttributeChangedSignal("MenuOpen"), show)
	api.onInput(function(player, kind, value)
		if player == owner and kind == "button" and (value == toggle or value == card.Parent.Name .. "Close") then
			local open = value == toggle and owner:GetAttribute("Panel") ~= name
			owner:SetAttribute("Panel", if open then name else nil)
			if open then
				owner:SetAttribute("PossessMenu", false)
			end
		end
	end)
	show()
end


-- Из какого набора что взять: path - папка внутри набора (нет - весь набор), only - имя эффекта. see - прозрачность помех, которую в наборе
-- выставлял скрипт
local REAL, RTX, DOORS, TAPE, LERPY = 8464073887, 7631327351, 11821437543, 14223586463, 138551267434837
local PACKS = {
	{ "real", "Реалистичный", REAL }, { "rtx", "RTX", RTX, path = "Lighting" }, { "classic", "Классика", LERPY, path = "Classic" },
	{ "doors", "DOORS", DOORS, only = "MainColorCorrection" }, { "rush", "DOORS: Rush", DOORS, only = "Ambience_Rush" }, { "outside", "DOORS: улица", DOORS, only = "Outside" },
	{ "vhs", "VHS", TAPE, see = { static = 0.77, whitestat = 0.77 } }, { "vcr", "VHS старый", LERPY, path = "VHS/VCR" }, { "crt", "Телевизор", LERPY, path = "CRT" },
	{ "vintage", "Винтаж", LERPY, path = "Vintage" }, { "grain", "Плёнка", LERPY, path = "FilmGrain" }, { "body", "Бодикам", LERPY, path = "AXON BODYCAM" },
	{ "edges", "Тёмные края", LERPY, path = "Vignette (Customisable)" }, { "frost", "Иней", LERPY, path = "Frost" }, { "mould", "Плесень", LERPY, path = "Mould" },
	{ "ink", "Чернила", LERPY, path = "Ink" }, { "dots", "Точки", LERPY, path = "Dithering" },
}
local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local memory = game:GetService("DataStoreService"):GetDataStore("Live_v1")
local home = Instance.new("Folder")
home.Name = "ShaderPacks"
local on, all, unsaved, touched, ready = {}, false, false, false, {}

local function list()
	local names = {}
	for _, info in PACKS do
		if on[info[1]] then
			table.insert(names, info[1])
		end
	end
	return table.concat(names, ",")
end
local function share()
	local names = list()
	local film = workspace:GetAttribute("Map") == "valley" -- в «Мглистом логе» зерно плёнки видят все
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Shaders", if film and not on.grain then (if (all or player.UserId == game.CreatorId) and names ~= "" then names .. ",grain" else "grain") elseif all or player.UserId == game.CreatorId then names else nil)
	end
end
api.connect(workspace:GetAttributeChangedSignal("Map"), share)
local redraw = {}
local function changed()
	share()
	for _, draw in redraw do
		draw()
	end
end
-- Собрать наборы. Чужие скрипты выбрасываются: прочитать их из игры нельзя, поэтому и запускать не стоит
local function gather()
	local raw = {}
	for _, info in PACKS do
		if raw[info[3]] == nil then
			for attempt = 1, 3 do
				local ok, model = pcall(InsertService.LoadAsset, InsertService, info[3])
				raw[info[3]] = ok and model
				if ok then
					break
				end
				warn("[Шейдеры] набор", info[3], model)
				task.wait(attempt)
			end
		end
		local root = raw[info[3]]
		if root and info.path then
			root = root:FindFirstChild(info.path, true)
			if info.path == "Lighting" then
				root = raw[info[3]]:FindFirstChild("Shader System", true):FindFirstChild("Lighting")
			end
		end
		if root then
			local folder = Instance.new("Folder")
			folder.Name = info[1]
			for _, item in root:GetDescendants() do
				local effect = item:IsA("PostEffect") and (not info.only or item.Name == info.only)
				local screen = item:IsA("ScreenGui") and not info.only
				if effect or screen then
					local copy = item:Clone()
					for _, part in copy:GetDescendants() do
						if part:IsA("LuaSourceContainer") or part:IsA("Sound") or part:IsA("BasePart") then
							part:Destroy()
						elseif info.see and part:IsA("ImageLabel") and info.see[part.Name] then
							part.ImageTransparency = info.see[part.Name]
						end
					end
					if effect then
						copy.Enabled = true
					end
					copy.Parent = folder
				end
			end
			folder:SetAttribute("Count", #folder:GetChildren())
			ready[info[1]] = #folder:GetChildren() > 0
			folder.Parent = home
		end
	end
	api.add(home, game:GetService("ReplicatedStorage"))
	workspace:SetAttribute("ShaderPacks", #home:GetChildren())
end

api.eachPlayer(function(owner)
	share()
	if owner.UserId ~= game.CreatorId then
		return
	end
	local gui, card = window("ShaderList", "ШЕЙДЕРЫ", UDim2.fromOffset(330, 34 + 7 * 36 + 4))
	local function cell(name, text, index, count, line)
		return button(card, name, {
			Text = text, Position = UDim2.new(index / count, 8 - index * 8 / count, 0, 34 + line * 36), Size = UDim2.new(1 / count, -8 - 8 / count, 0, 32), TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
	local rows = {}
	for index, info in PACKS do
		rows[info[1]] = cell("Shader_" .. info[1], info[2], (index - 1) % 3, 3, (index - 1) // 3)
	end
	local off, who = cell("ShaderOff", "УБРАТЬ ВСЕ", 2, 3, 5), cell("ShaderAll", "", 0, 1, 6)
	local function draw()
		for name, item in rows do
			local lit = on[name] == true
			item.BackgroundColor3, item.BackgroundTransparency, item.TextColor3 = if lit then LIGHT else DARK, if lit then 0.1 else 0.5, if lit then DARK else TEXT
			item.TextTransparency = if ready[name] then 0 else 0.6
		end
		who.Text = if all then "ВИДЯТ ВСЕ ИГРОКИ" else "ВИЖУ ТОЛЬКО Я"
		off.TextTransparency = if next(on) then 0 else 0.6
		card.Status.Text = "можно вместе"
	end
	redraw[owner] = draw
	draw()
	api.onInput(function(player, kind, value)
		if player ~= owner or kind ~= "button" then
			return
		end
		local name = value:match("^Shader_(%w+)$")
		if name and rows[name] and ready[name] then
			on[name] = if on[name] then nil else true
		elseif value == "ShaderOff" then
			table.clear(on)
		elseif value == "ShaderAll" then
			all = not all
		else
			return
		end
		unsaved, touched = true, true
		changed()
	end)
	panel(owner, card, "shaders", "ShadersToggle")
	api.add(gui, owner:WaitForChild("PlayerGui"))
end)
api.connect(Players.PlayerRemoving, function(player)
	redraw[player] = nil
end)
api.onStop(function()
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Shaders", nil)
	end
end)
api.spawn(function()
	gather()
	local ok, last = pcall(memory.GetAsync, memory, "shaderPacks")
	if ok and type(last) == "table" and not touched then
		all = last.all == true
		for name in tostring(last.list):gmatch("%w+") do
			on[name] = true
		end
	end
	changed()
	while true do
		task.wait(5)
		if unsaved then
			unsaved = false
			unsaved = not pcall(memory.SetAsync, memory, "shaderPacks", { list = list(), all = all }) or unsaved
		end
	end
end)
return "Шейдеры готовы"
