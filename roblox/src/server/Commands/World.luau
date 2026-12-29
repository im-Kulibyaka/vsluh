-- Чат, пространство, карта и режимы.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Server = script.Parent.Parent
local Chat = require(Server.Chat)
local Config = require(ReplicatedStorage.Shared.Config)
local Map = require(Server.Map)
local ModeService = require(Server.ModeService)
local Remotes = require(Server.Remotes)
local Text = require(Server.Text)

local CHAT, SPACE, MODES = "Чат", "Карта и пространство", "Режимы"

local SHAPES = {
	block = Enum.PartType.Block, ["блок"] = Enum.PartType.Block,
	ball = Enum.PartType.Ball, ["шар"] = Enum.PartType.Ball,
	cylinder = Enum.PartType.Cylinder, ["цилиндр"] = Enum.PartType.Cylinder,
	wedge = Enum.PartType.Wedge, ["клин"] = Enum.PartType.Wedge,
}
local MATERIALS = {
	neon = Enum.Material.Neon, ["неон"] = Enum.Material.Neon,
	wood = Enum.Material.WoodPlanks, ["дерево"] = Enum.Material.WoodPlanks,
	brick = Enum.Material.Brick, ["кирпич"] = Enum.Material.Brick,
	glass = Enum.Material.Glass, ["стекло"] = Enum.Material.Glass,
	metal = Enum.Material.Metal, ["металл"] = Enum.Material.Metal,
	grass = Enum.Material.Grass, ["трава"] = Enum.Material.Grass,
	ice = Enum.Material.Ice, ["лёд"] = Enum.Material.Ice,
}

local function listOf(items)
	local list = {}
	for name, item in items do
		table.insert(list, `{name} ({item.Title})`)
	end
	table.sort(list)
	return table.concat(list, ", ")
end

local function setMuted(name, alias, value, help)
	return {
		Name = name, Alias = alias, Category = CHAT, Rank = 2, Args = "игрок", Help = help,
		Run = function(ctx, args)
			if not args[1] then
				ctx.fail("Укажите игрока")
			end
			for _, target in ctx.targets(args[1], true) do
				if target ~= ctx.Player then
					Chat.setMuted(target, value)
					Remotes.toast(target, if value then "Вам запретили писать в чат" else "Вам снова можно писать в чат")
				end
			end
			return "Готово"
		end,
	}
end

return {
	-- /mute занята встроенной командой Roblox, поэтому /silence
	setMuted("silence", "мут", true, "Запретить писать в чат"),
	setMuted("unsilence", "размут", false, "Разрешить писать в чат"),
	{
		Name = "lockchat", Alias = "закрытьчат", Category = CHAT, Rank = 2,
		Args = "on|off", Help = "Писать могут только модераторы и выше",
		Run = function(_, args)
			local on = args[1] ~= "off" and args[1] ~= "выкл"
			Chat.setLocked(on)
			Remotes.announce(if on then "Чат закрыт" else "Чат открыт")
			return nil
		end,
	},
	{
		Name = "slowmode", Alias = "медленно", Category = CHAT, Rank = 2,
		Args = "секунды", Help = "Пауза между сообщениями одного игрока. 0 — выключить",
		Run = function(ctx, args)
			local seconds = ctx.number(args[1], 0, 0, 300)
			Chat.setSlow(seconds)
			return `Медленный режим: {seconds} с`
		end,
	},
	{
		Name = "announce", Alias = "объявление", Category = CHAT, Rank = 2,
		Args = "текст", Help = "Крупное объявление всем",
		Run = function(ctx)
			local text = ctx.rest(1)
			if text == "" or #text > 400 then
				ctx.fail("Нужен текст до 200 букв")
			end
			Remotes.announce(ctx.filter(text))
			return nil
		end,
	},
	{
		Name = "map", Alias = "карта", Category = SPACE, Rank = 3,
		Args = "baseplate|plaza|arena|tower|islands", Help = "Сменить карту и перенести всех",
		Run = function(ctx, args)
			if not args[1] or not Map.List[args[1]] then
				ctx.fail("Карты: " .. listOf(Map.List))
			end
			ModeService.stop()
			Map.load(args[1])
			return `Карта: {Map.List[args[1]].Title}`
		end,
	},
	{
		Name = "build", Alias = "строить", Category = SPACE, Rank = 2,
		Args = "[block|ball|cylinder|wedge] [размер] [цвет] [материал]",
		Help = "Поставить деталь перед собой. Размер: 8 или 10x1x10",
		Run = function(ctx, args)
			local player = ctx.Player
			local character = player and player.Character
			if not player or not character then
				ctx.fail("Сначала появитесь на карте")
			end
			if #Map.Builds:GetChildren() >= Config.MaxBuiltParts then
				ctx.fail(`Лимит построек: {Config.MaxBuiltParts}`)
			end
			local item = Instance.new("Part")
			local size = Vector3.new(6, 6, 6)
			for _, word in args do
				local key = (Text.lower(word):gsub("х", "x")) -- русская «х» в размерах
				local x, y, z = key:match("^([%d%.]+)x([%d%.]+)x([%d%.]+)$")
				local color = Text.color(key)
				if tonumber(key) and #key < 6 then
					size = Vector3.one * ctx.number(key, nil, 0.5, 100)
				elseif x then
					size = Vector3.new(ctx.number(x, nil, 0.5, 200), ctx.number(y, nil, 0.5, 200), ctx.number(z, nil, 0.5, 200))
				elseif SHAPES[key] then
					item.Shape = SHAPES[key]
				elseif MATERIALS[key] then
					item.Material = MATERIALS[key]
				elseif color then
					item.Color = Color3.fromHex(color)
				else
					ctx.fail(`Непонятно: {word}`)
				end
			end
			item.Anchored = true
			item.Size = size
			local _, turn = character:GetPivot():ToOrientation()
			local ground = character:GetPivot().Position - Vector3.new(0, 3, 0)
			item.CFrame = CFrame.new(ground) * CFrame.Angles(0, turn, 0) * CFrame.new(0, size.Y / 2, -size.Z / 2 - 5)
			item:SetAttribute("Builder", player.UserId)
			item.Parent = Map.Builds
			return nil
		end,
	},
	{
		Name = "undo", Alias = "отменить", Category = SPACE, Rank = 2,
		Args = "", Help = "Убрать свою последнюю деталь",
		Run = function(ctx)
			local items = Map.Builds:GetChildren()
			for index = #items, 1, -1 do
				if ctx.Player and items[index]:GetAttribute("Builder") == ctx.Player.UserId then
					items[index]:Destroy()
					return "Убрано"
				end
			end
			return "Ваших построек нет"
		end,
	},
	{
		Name = "clearbuilds", Alias = "очистить", Category = SPACE, Rank = 3,
		Args = "", Help = "Убрать все постройки",
		Run = function()
			Map.Builds:ClearAllChildren()
			return "Постройки убраны"
		end,
	},
	{
		Name = "time", Alias = "время", Category = SPACE, Rank = 2,
		Args = "0–24", Help = "Время суток: 14 — день, 0 — ночь",
		Run = function(ctx, args)
			Lighting.ClockTime = ctx.number(args[1], 14, 0, 24) % 24
			return nil
		end,
	},
	{
		Name = "gravity", Alias = "гравитация", Category = SPACE, Rank = 3,
		Args = "0–1000", Help = "Сила тяжести, обычная 196",
		Run = function(ctx, args)
			workspace.Gravity = ctx.number(args[1], 196.2, 0, 1000)
			return `Гравитация: {math.round(workspace.Gravity)}`
		end,
	},
	{
		Name = "fog", Alias = "туман", Category = SPACE, Rank = 2,
		Args = "дальность|0 [цвет]", Help = "Туман. 0 — убрать",
		Run = function(ctx, args)
			local distance = ctx.number(args[1], 0, 0, 5000)
			local color = Text.color(args[2])
			Lighting.FogStart = 0
			Lighting.FogEnd = if distance == 0 then 100000 else distance
			if color then
				Lighting.FogColor = Color3.fromHex(color)
			end
			return if distance == 0 then "Туман убран" else `Туман: {distance}`
		end,
	},
	{
		Name = "light", Alias = "свет", Category = SPACE, Rank = 2,
		Args = "цвет|off", Help = "Окрасить всю карту светом",
		Run = function(ctx, args)
			local color = Text.color(args[1])
			local effect = Lighting:FindFirstChild("AdminTint") :: ColorCorrectionEffect?
			if effect then
				effect:Destroy()
			end
			if color then
				local tint = Instance.new("ColorCorrectionEffect")
				tint.Name = "AdminTint"
				tint.TintColor = Color3.fromHex(color):Lerp(Color3.new(1, 1, 1), 0.35)
				tint.Parent = Lighting
			elseif args[1] and args[1] ~= "off" and args[1] ~= "выкл" then
				ctx.fail("Такого цвета нет. Можно код, например #FF8800")
			end
			return nil
		end,
	},
	{
		Name = "music", Alias = "музыка", Category = SPACE, Rank = 2,
		Args = "ID|off", Help = "Музыка для всех по ID аудио",
		Run = function(ctx, args)
			local old = SoundService:FindFirstChild("AdminMusic")
			if old then
				old:Destroy()
			end
			if not args[1] or args[1] == "off" or args[1] == "выкл" then
				return "Музыка выключена"
			end
			if not args[1]:match("^%d+$") then
				ctx.fail("Нужен числовой ID аудио")
			end
			local sound = Instance.new("Sound")
			sound.Name = "AdminMusic"
			sound.SoundId = "rbxassetid://" .. args[1]
			sound.Looped = true
			sound.Volume = 0.5
			sound.Parent = SoundService
			sound:Play()
			return "Музыка включена"
		end,
	},
	{
		Name = "mode", Alias = "режим", Category = MODES, Rank = 2,
		Args = "lava|tag|king|swords|stop", Help = "Запустить или остановить режим",
		Run = function(ctx, args)
			if args[1] == "stop" or args[1] == "стоп" then
				ModeService.stop()
				return "Режим остановлен"
			end
			if not args[1] or not ModeService.List[args[1]] then
				ctx.fail("Режимы: " .. listOf(ModeService.List))
			end
			local problem = ModeService.start(args[1])
			if problem then
				ctx.fail(problem)
			end
			return nil
		end,
	},
	{
		Name = "automode", Alias = "авторежим", Category = MODES, Rank = 3,
		Args = "on|off", Help = "Запускать случайные режимы по кругу",
		Run = function(_, args)
			ModeService.Auto = args[1] ~= "off" and args[1] ~= "выкл"
			return if ModeService.Auto then "Авторежим включён" else "Авторежим выключен"
		end,
	},
}
