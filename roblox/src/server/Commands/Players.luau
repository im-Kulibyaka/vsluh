-- Способности и контроль игроков.
local PlayersService = game:GetService("Players")
local Server = script.Parent.Parent
local Abilities = require(Server.Abilities)
local Data = require(Server.Data)
local Perms = require(Server.Perms)

local POWER = "Способности"
local CONTROL = "Игроки"

local EFFECTS = {
	fire = "Fire", ["огонь"] = "Fire",
	smoke = "Smoke", ["дым"] = "Smoke",
	sparkles = "Sparkles", ["блёстки"] = "Sparkles", ["блестки"] = "Sparkles",
}
local ITEMS = {
	sword = "sword", ["меч"] = "sword",
	speedcoil = "speedcoil", ["скорость"] = "speedcoil",
	jumpcoil = "jumpcoil", ["прыжок"] = "jumpcoil",
}

local SWITCH = { on = true, off = true, ["вкл"] = true, ["выкл"] = true }

local function names(players)
	local list = {}
	for _, player in players do
		table.insert(list, player.DisplayName)
	end
	return table.concat(list, ", ")
end

local function toggle(name, alias, attribute, title, category, strict)
	return {
		Name = name, Alias = alias, Category = category or POWER, Rank = 2,
		Args = "[игрок] [on|off]", Help = title .. ": включить или выключить",
		Run = function(ctx, args)
			-- "/fly on" без имени действует на себя
			if args[1] and not args[2] and SWITCH[args[1]] then
				args = { "", args[1] }
			end
			local lines = {}
			for _, target in ctx.targets(args[1], strict) do
				local on = Abilities.toggle(target, attribute, args[2])
				table.insert(lines, `{target.DisplayName} — {if on then "вкл" else "выкл"}`)
			end
			return `{title}: {table.concat(lines, ", ")}`
		end,
	}
end

local function level(name, alias, attribute, title, min, max, normal)
	return {
		Name = name, Alias = alias, Category = POWER, Rank = 2,
		Args = `игрок [{min}–{max}]`, Help = `{title}. Без числа — обычное значение ({normal})`,
		Run = function(ctx, args)
			-- "/speed 50" без имени действует на себя
			if args[1] and tonumber(args[1]) and not args[2] then
				args = { "", args[1] }
			end
			local value = ctx.number(args[2], normal, min, max)
			local targets = ctx.targets(args[1])
			for _, target in targets do
				Abilities.set(target, attribute, if value == normal then nil else value)
			end
			return `{title} {value}: {names(targets)}`
		end,
	}
end

local function humanoidOf(player)
	return player.Character and player.Character:FindFirstChildOfClass("Humanoid")
end

local function move(player, destination)
	if player.Character and destination.Character then
		player.Character:PivotTo(destination.Character:GetPivot() * CFrame.new(0, 0, -4))
	end
end

local function requirePlayer(ctx)
	if not ctx.Player then
		ctx.fail("Эта команда работает только из игры")
	end
	return ctx.Player
end

return {
	toggle("fly", "полёт", "Fly", "Полёт"),
	toggle("noclip", "сквозь", "Noclip", "Сквозь стены"),
	toggle("god", "бог", "God", "Бессмертие"),
	toggle("invisible", "невидимка", "Invisible", "Невидимость"),
	toggle("freeze", "заморозить", "Frozen", "Заморозка", CONTROL, true),
	level("speed", "скорость", "Speed", "Скорость", 0, 200, 16),
	level("jump", "прыжок", "Jump", "Сила прыжка", 0, 300, 50),
	level("size", "размер", "Size", "Размер", 0.3, 6, 1),
	{
		Name = "effect", Alias = "эффект", Category = POWER, Rank = 1,
		Args = "[игрок] fire|smoke|sparkles|off", Help = "Огонь, дым или блёстки вокруг игрока",
		Run = function(ctx, args)
			local word = args[2] or args[1]
			local effect = word and EFFECTS[word]
			if not effect and word ~= "off" then
				ctx.fail("Эффекты: fire, smoke, sparkles, off")
			end
			for _, target in ctx.targets(if args[2] then args[1] else nil) do
				Abilities.set(target, "Effect", effect)
			end
			return if effect then "Эффект включён" else "Эффект убран"
		end,
	},
	{
		Name = "give", Alias = "предмет", Category = POWER, Rank = 2,
		Args = "игрок ID|sword|speedcoil|jumpcoil", Help = "Дать предмет. ID — номер gear из каталога Roblox, остаётся после возрождения",
		Run = function(ctx, args)
			local word = args[2]
			local item = word and ITEMS[word]
			local targets = ctx.targets(args[1])
			if item then
				for _, target in targets do
					Abilities.give(target, item)
				end
			elseif word and word:match("^%d+$") then
				local ok, err = Abilities.giveGear(targets, tonumber(word) :: number)
				if not ok then
					ctx.fail(`Предмет {word} не загрузился: {err}`)
				end
			else
				ctx.fail("Нужен ID gear или sword, speedcoil, jumpcoil")
			end
			return `Предмет выдан: {names(targets)}`
		end,
	},
	{
		Name = "take", Alias = "отнять", Category = POWER, Rank = 2,
		Args = "[игрок]", Help = "Забрать все предметы",
		Run = function(ctx, args)
			local targets = ctx.targets(args[1])
			for _, target in targets do
				Abilities.takeItems(target)
			end
			return `Предметы забраны: {names(targets)}`
		end,
	},
	{
		Name = "normal", Alias = "сброс", Category = POWER, Rank = 2,
		Args = "[игрок]", Help = "Снять все способности",
		Run = function(ctx, args)
			local targets = ctx.targets(args[1])
			for _, target in targets do
				Abilities.reset(target)
			end
			return `Способности сняты: {names(targets)}`
		end,
	},
	{
		Name = "heal", Alias = "лечить", Category = CONTROL, Rank = 2,
		Args = "[игрок]", Help = "Восстановить здоровье",
		Run = function(ctx, args)
			local targets = ctx.targets(args[1])
			for _, target in targets do
				local humanoid = humanoidOf(target)
				if humanoid then
					humanoid.Health = humanoid.MaxHealth
				end
			end
			return `Вылечены: {names(targets)}`
		end,
	},
	{
		Name = "kill", Alias = "убить", Category = CONTROL, Rank = 2,
		Args = "игрок", Help = "Обнулить здоровье",
		Run = function(ctx, args)
			local targets = ctx.targets(args[1], true)
			for _, target in targets do
				local humanoid = humanoidOf(target)
				if humanoid then
					humanoid.Health = 0
				end
			end
			return `Готово: {names(targets)}`
		end,
	},
	{
		Name = "respawn", Alias = "возродить", Category = CONTROL, Rank = 2,
		Args = "[игрок]", Help = "Возродить заново",
		Run = function(ctx, args)
			local targets = ctx.targets(args[1])
			for _, target in targets do
				task.spawn(function()
					target:LoadCharacterAsync()
				end)
			end
			return `Возрождены: {names(targets)}`
		end,
	},
	{
		Name = "bring", Alias = "ксебе", Category = CONTROL, Rank = 2,
		Args = "игрок", Help = "Перенести игрока к себе",
		Run = function(ctx, args)
			local me = requirePlayer(ctx)
			local targets = ctx.targets(args[1])
			for _, target in targets do
				if target ~= me then
					move(target, me)
				end
			end
			return `Перенесены: {names(targets)}`
		end,
	},
	{
		Name = "goto", Alias = "кнему", Category = CONTROL, Rank = 2,
		Args = "игрок", Help = "Перенестись к игроку",
		Run = function(ctx, args)
			local me = requirePlayer(ctx)
			local target = ctx.targets(args[1])[1]
			if target ~= me then
				move(me, target)
			end
			return `Вы рядом с {target.DisplayName}`
		end,
	},
	{
		Name = "kick", Alias = "кик", Category = CONTROL, Rank = 2,
		Args = "игрок [причина]", Help = "Выгнать с сервера",
		Run = function(ctx, args)
			if not args[1] then
				ctx.fail("Укажите игрока")
			end
			local reason = ctx.rest(2)
			reason = if reason ~= "" then ctx.filter(reason) else "Вас выгнал администратор"
			local targets = ctx.targets(args[1], true)
			for _, target in targets do
				if target ~= ctx.Player then
					target:Kick(reason)
				end
			end
			return `Выгнаны: {names(targets)}`
		end,
	},
	{
		Name = "ban", Alias = "бан", Category = CONTROL, Rank = 3,
		Args = "игрок часы|0 [причина]", Help = "Бан во всей игре. 0 часов — навсегда",
		Run = function(ctx, args)
			if not args[1] then
				ctx.fail("Пример: /ban Вася 24 мешал играть")
			end
			local hours = ctx.number(args[2], 0, 0, 87600)
			local reason = ctx.rest(3)
			reason = if reason ~= "" then ctx.filter(reason) else "Нарушение правил"
			for _, target in ctx.targets(args[1], true) do
				if target == ctx.Player then
					ctx.fail("Себя забанить нельзя")
				end
				local ok, err = pcall(function()
					PlayersService:BanAsync({
						UserIds = { target.UserId },
						Duration = if hours == 0 then -1 else math.max(1, math.floor(hours * 3600)),
						DisplayReason = reason,
						PrivateReason = "Выдал: " .. (if ctx.Player then ctx.Player.Name else "внешняя команда"),
						ApplyToUniverse = true,
					})
				end)
				if not ok then
					ctx.fail(`Бан не сохранён: {err}`)
				end
			end
			return "Бан выдан"
		end,
	},
	{
		Name = "unban", Alias = "разбан", Category = CONTROL, Rank = 3,
		Args = "имя или UserId", Help = "Снять бан",
		Run = function(ctx, args)
			if not args[1] then
				ctx.fail("Укажите точное имя или UserId")
			end
			local ok, err = pcall(function()
				local id = tonumber(args[1]) or PlayersService:GetUserIdFromNameAsync(args[1])
				PlayersService:UnbanAsync({ UserIds = { id }, ApplyToUniverse = true })
			end)
			if not ok then
				ctx.fail(`Не получилось: {err}`)
			end
			return "Бан снят"
		end,
	},
	{
		Name = "info", Alias = "инфо", Category = CONTROL, Rank = 2,
		Args = "[игрок]", Help = "Ранг, выданные команды и победы игрока",
		Run = function(ctx, args)
			local target = ctx.targets(args[1])[1]
			local profile = Data.get(target)
			local grants = {}
			for name in profile.grants do
				table.insert(grants, "/" .. name)
			end
			return `{target.DisplayName} (@{target.Name}): ранг {Perms.rank(target)}, победы {profile.wins}, выдано: {if #grants > 0 then table.concat(grants, " ") else "ничего"}`
		end,
	},
}
