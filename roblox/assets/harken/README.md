# Модель монстра Harken

Кости - `src/shared/Harken.luau`, ход и позы ударов общие с Organator (`src/client/Gait.luau`, `live/monster.luau`), форма, краска и шипы - `build.py`; общие шаги сборки лежит в `assets/spider`.

1. `lune run assets/harken/pose.luau` - позы в `pose.json`;
2. `python assets/harken/run.py make` - кожа поверх формы;
3. `python assets/harken/run.py game` и `game hard` - `skin.glb` и `bones.glb` с рисунком и костями;
4. `python assets/harken/run.py shots idle:face run2:side` - снимки в `shots.png`.
Готовые сетки загружаются в Roblox, номера стоят в `live/harken.luau`.
