-- Пример живого кода: добавляет команду на идущие серверы.
-- python3 tools/roblox.py code live/example.luau
local api = ...

api.Registry.add({
	Name = "launch",
	Alias = "запуск",
	Category = "Способности",
	Rank = 2,
	Args = "[игрок]",
	Help = "Подбросить игрока в небо",
	Run = function(ctx, args)
		for _, target in ctx.targets(args[1]) do
			if target.Character then
				target.Character:PivotTo(target.Character:GetPivot() + Vector3.new(0, 150, 0))
			end
		end
		return "Поехали!"
	end,
})
return "Команда /launch добавлена"
