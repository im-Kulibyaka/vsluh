# kulibyaka basplate

Чистый baseplate для Roblox: ни меню, ни команд, ни готовых режимов. Всё остальное Claude пишет кодом во время игры, и изменения сразу срабатывают на работающих серверах.

Файл игры: `kulibyaka-basplate.rbxl`. Откройте его в Roblox Studio и опубликуйте: **File → Publish to Roblox**.

## Живые изменения (`tools/roblox.py`)

Нужны `ROBLOX_UNIVERSE_ID` и ключ Open Cloud, ограниченный этой игрой, с правами `universe-messaging-service:publish`, `universe-datastores.objects:read` и `universe-places:write` (последнее только для `publish`). Не храните ключ в репозитории: его владелец может выполнить в игре любой код.

```
python3 tools/roblox.py run "return #workspace:GetChildren()"   разовый код с ответом
python3 tools/roblox.py code new.luau      внести изменение
python3 tools/roblox.py keep new.luau      внести и сохранить для новых серверов
python3 tools/roblox.py stop new           отменить
python3 tools/roblox.py list               что работает и кто в игре
python3 tools/roblox.py publish            новая версия самой игры
python3 tools/roblox.py publish live/a.luau live/b.luau   то же, и вшить живой код: новые серверы запустят и сохранят его сами
python3 tools/roblox.py journal            ошибки и показания, которые игра записала сама
```

- Каждый сервер отвечает, получилось ли, и присылает список игроков.
- Изменение с тем же именем заменяет прошлое. При ошибке записи прошлая версия продолжает работать; изменение, упавшее при запуске, снимается целиком.

Коду доступен весь серверный API Roblox и `local api = ...`:

| Что | Зачем |
|---|---|
| `api.player("имя")` | игрок по началу имени |
| `api.gear(игрок, ID)` | предмет из каталога (созданный Roblox или владельцем игры) |
| `api.eachPlayer(функция)` | для всех в игре и для тех, кто зайдёт |
| `api.onInput(функция)` | клавиши, касания и кнопки с атрибутом `Live` |
| `api.camera(игрок, {FieldOfView=, MaxZoom=, Shake=})` | камера игрока |
| `api.view(игрок, {FogEnd=, Ambient=, HideParticles=})` | свой туман и свет для одного игрока, `{}` возвращает общие |
| `api.pose(персонаж, {Waist={x,y,z}}, секунды, стиль)` | плавная поза поверх анимаций; атрибут `BodyMotion` включает собственный бег и дыхание вместо обычных анимаций |
| `api.report(игрок)` | экран, кнопки и положение тела глазами игрока |
| `api.add`, `api.connect`, `api.spawn`, `api.onStop` | объекты, события и циклы, которые исчезнут при отмене |

Атрибуты игрока, которые понимает мост: `Fly`, `FlySpeed`, `Noclip`, `Tag`, `TagColor`.

- Изменённое напрямую (например, `workspace.Gravity`) при `stop` само не вернётся: верните это в `api.onStop`.
- Действиям игрока из `api.onInput` верить нельзя: проверяйте расстояния и права в самом изменении.
- Код исполняется на сервере. На устройстве игрока работает только постоянный мост `src/client`; новый клиентский код добавляется через `publish` и появляется на новых серверах.
- `publish` заменяет место целиком: правки, сделанные прямо в Studio, пропадут, если их нет в этой папке.

Сборка: `rojo build -o kulibyaka-basplate.rbxl`. Проверка: `lune run tests/run.luau`. Мглец отдельно: `lune run tests/mglets.luau 5 1` (сцены, смерти и выход игроков без игры; переменные описаны в файле).
