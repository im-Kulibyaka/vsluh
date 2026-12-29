-- Права, теги и require.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = script.Parent.Parent
local Abilities = require(Server.Abilities)
local Chat = require(Server.Chat)
local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(Server.Data)
local Perms = require(Server.Perms)
local Registry = require(Server.Registry)
local Remotes = require(Server.Remotes)
local RequireRunner = require(Server.RequireRunner)
local Text = require(Server.Text)

local CATEGORY = "Права и теги"

local function update(player)
	Perms.publish(player)
	Abilities.apply(player)
	Chat.refresh()
	task.spawn(Data.save, player)
end

local function grantTarget(ctx, args)
	if not args[1] or not args[2] then
		ctx.fail("Нужно: игрок и команда, например /grant Вася fly")
	end
	local command = Registry.find(args[2])
	if not command then
		ctx.fail(`Нет команды /{args[2]}`)
	end
	return ctx.targets(args[1], true), command
end

return {
	{
		Name = "rank", Alias = "ранг", Category = CATEGORY, Rank = 3, OwnerOnly = true,
		Args = "игрок player|vip|mod|admin|owner", Help = "Выдать ранг (ниже своего)",
		Run = function(ctx, args)
			local level = args[2] and (Config.RankAliases[Text.lower(args[2])] or tonumber(args[2]))
			if not args[1] or not level or not Config.Ranks[level] then
				ctx.fail("Нужно: /rank игрок player, vip, mod, admin или owner")
			end
			-- Второго владельца может назначить только владелец.
			if level >= ctx.Rank and ctx.Rank < Perms.OWNER then
				ctx.fail("Можно выдать только ранг ниже своего")
			end
			for _, target in ctx.targets(args[1], ctx.Rank < Perms.OWNER) do
				if Perms.isRootOwner(target) then
					ctx.fail("Ранг создателя игры не меняется")
				end
				Data.get(target).rank = level
				update(target)
				Remotes.toast(target, `Ваш ранг: {Config.Ranks[level].Name}`)
			end
			return `Ранг выдан: {Config.Ranks[level].Name}`
		end,
	},
	{
		Name = "grant", Alias = "выдать", Category = CATEGORY, Rank = 4, OwnerOnly = true,
		Args = "игрок команда", Help = "Выдать одну команду или способность навсегда, например fly или require",
		Run = function(ctx, args)
			local targets, command = grantTarget(ctx, args)
			if command.OwnerOnly then
				ctx.fail(`/{command.Name} нельзя выдать отдельно, для неё нужен ранг`)
			end
			for _, target in targets do
				Data.get(target).grants[command.Name] = true
				update(target)
				Remotes.toast(target, `Вам выдана команда /{command.Name} {command.Args}`)
			end
			return `Выдано: /{command.Name}`
		end,
	},
	{
		Name = "revoke", Alias = "забрать", Category = CATEGORY, Rank = 4, OwnerOnly = true,
		Args = "игрок команда", Help = "Забрать выданную команду",
		Run = function(ctx, args)
			local targets, command = grantTarget(ctx, args)
			for _, target in targets do
				Data.get(target).grants[command.Name] = nil
				update(target)
			end
			return `Забрано: /{command.Name}`
		end,
	},
	{
		Name = "tag", Alias = "тег", Category = CATEGORY, Rank = 3,
		Args = "игрок цвет текст", Help = "Свой тег в чате и над головой. Без текста — вернуть обычный",
		Run = function(ctx, args)
			if not args[1] then
				ctx.fail("Пример: /tag Вася красный Босс")
			end
			local color = Text.color(args[2])
			local text = ctx.rest(if color then 3 else 2)
			if text ~= "" then
				if (utf8.len(text) or 99) > 20 then
					ctx.fail("Тег не длиннее 20 символов")
				end
				text = ctx.filter(text)
			end
			for _, target in ctx.targets(args[1]) do
				local profile = Data.get(target)
				profile.tag = if text ~= "" then text else nil
				profile.tagColor = color
				update(target)
			end
			return if text ~= "" then `Тег: {text}` else "Тег сброшен"
		end,
	},
	{
		Name = "require", Alias = "скрипт", Category = "Скрипты", Rank = 4,
		Args = 'require(ID).load("имя")', Help = "Запустить модуль на сервере. Подходит и просто ID",
		Run = function(ctx)
			local id, steps = RequireRunner.parse(ctx.rest(1))
			if not id then
				ctx.fail(steps :: string)
			end
			if Config.RequireOnlyApproved and ctx.Rank < Perms.OWNER and not Data.isApproved(id) then
				ctx.fail(`ID {id} не разрешён. Владелец может разрешить его: /allowid {id}`)
			end
			print("[require]", ctx.Player and ctx.Player.Name or "извне", ctx.Raw)
			local ok, err = RequireRunner.run(id, steps :: any, ctx.Player)
			if not ok then
				ctx.fail(`Модуль {id} не выполнился: {err}`)
			end
			return `Модуль {id} выполнен`
		end,
	},
	{
		Name = "allowid", Alias = "разрешитьид", Category = "Скрипты", Rank = 4, OwnerOnly = true,
		Args = "ID", Help = "Разрешить ID всем, кому выдан /require. Без ID — показать список",
		Run = function(ctx, args)
			if not args[1] then
				local list = Data.approvedList()
				return if #list > 0 then "Разрешены: " .. table.concat(list, ", ") else "Список пуст"
			end
			local id = args[1]:match("^%d+$") and tonumber(args[1])
			if not id then
				ctx.fail("Нужен числовой ID")
			end
			Data.setApproved(id, true)
			return `ID {id} разрешён`
		end,
	},
	{
		Name = "denyid", Alias = "запретитьид", Category = "Скрипты", Rank = 4, OwnerOnly = true,
		Args = "ID", Help = "Убрать ID из разрешённых",
		Run = function(ctx, args)
			local id = tonumber(args[1])
			if not id then
				ctx.fail("Нужен числовой ID")
			end
			Data.setApproved(id, false)
			return `ID {id} запрещён`
		end,
	},
	{
		Name = "cmds", Alias = "команды", Category = "Общее", Rank = 1,
		Args = "", Help = "Показать доступные команды",
		Run = function(ctx)
			local names = {}
			for _, command in Registry.available(ctx.Player) do
				table.insert(names, "/" .. command.Name)
			end
			return table.concat(names, "  ")
		end,
	},
}
