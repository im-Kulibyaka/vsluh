-- Главные настройки игры. Здесь можно менять всё без знания остального кода.
return {
	-- false = на старте прав нет ни у кого, даже у создателя: всё выдаётся вживую через Claude.
	-- В Studio вы всё равно владелец, иначе там нечем проверять команды.
	CreatorIsOwner = false,

	-- Постоянные владельцы по UserId.
	-- Пример: Owners = { 123456789 }
	Owners = {} :: { number },

	-- Уровни прав
	Ranks = {
		[0] = { Name = "Игрок", Tag = nil, Color = "#FFFFFF" },
		[1] = { Name = "VIP", Tag = "VIP", Color = "#FFD166" },
		[2] = { Name = "Модератор", Tag = "МОДЕР", Color = "#4CC9F0" },
		[3] = { Name = "Админ", Tag = "АДМИН", Color = "#FF5D5D" },
		[4] = { Name = "Владелец", Tag = "ВЛАДЕЛЕЦ", Color = "#C77DFF" },
	} :: { [number]: { Name: string, Tag: string?, Color: string } },

	RankAliases = {
		player = 0, ["игрок"] = 0,
		vip = 1, ["вип"] = 1,
		mod = 2, moder = 2, ["модер"] = 2, ["модератор"] = 2,
		admin = 3, ["админ"] = 3,
		owner = 4, ["владелец"] = 4,
	} :: { [string]: number },

	Colors = {
		red = "#FF5D5D", ["красный"] = "#FF5D5D",
		orange = "#FF9F1C", ["оранжевый"] = "#FF9F1C",
		yellow = "#FFD166", ["жёлтый"] = "#FFD166", ["желтый"] = "#FFD166",
		green = "#5DD39E", ["зелёный"] = "#5DD39E", ["зеленый"] = "#5DD39E",
		cyan = "#4CC9F0", ["голубой"] = "#4CC9F0",
		blue = "#4D7CFE", ["синий"] = "#4D7CFE",
		purple = "#C77DFF", ["фиолетовый"] = "#C77DFF",
		pink = "#FF8FCF", ["розовый"] = "#FF8FCF",
		white = "#FFFFFF", ["белый"] = "#FFFFFF",
		black = "#22222A", ["чёрный"] = "#22222A", ["черный"] = "#22222A",
	} :: { [string]: string },

	StartMap = "baseplate",
	MaxBuiltParts = 500,

	-- Игроки, которым выдали /require, могут запускать только ID из списка /allowid.
	-- На владельца это не распространяется. false = любой ID.
	RequireOnlyApproved = true,

	-- Тема MessagingService для команд извне (tools/roblox.py).
	LiveTopic = "ClaudeLive",
}
