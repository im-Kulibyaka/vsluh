# Admin World — игра для Roblox

Готовый файл: `AdminWorld.rbxl`. Код лежит в `src/`, файл собирается из него.

## Как это работает

В опубликованной игре изначально ни у кого нет ни меню, ни команд, ни тегов, даже у создателя. Всё выдаётся вживую через Claude, серверы не перезапускаются:

- «дай X полёт» — `cmd "fly X on"`: игрок сразу летает, меню у него не появляется;
- «пусть X сам включает полёт» — `cmd "grant X fly"`: у него появится панель с одной этой командой;
- «дай Y gear 99119240» — `cmd "give Y 99119240"`, забрать: `cmd "take Y"`;
- «сделай меня владельцем» — `cmd "rank X owner"`;
- всё остальное Claude пишет кодом во время игры: `code файл.luau`. Заготовок для этого не нужно, пример изменения — `live/example.luau`.

Ранги и выданные команды сохраняются, включённые вживую способности и предметы действуют до выхода игрока. Вернуть создателю права сразу: `CreatorIsOwner = true` в `src/shared/Config.luau`.

## Запуск

1. Откройте `AdminWorld.rbxl` в Roblox Studio (Windows или Mac) и нажмите **Play**. Только в Studio вы сразу владелец, чтобы можно было проверить команды.
2. Опубликуйте: **File → Publish to Roblox**.

## Управление

Команды пишутся в чат (`/fly Вася`) или выбираются в «Панели» (кнопка справа вверху или F4). Имя можно писать не полностью. Вместо имени: `me`, `all`, `others`, `random`. У каждой команды есть русское имя, например `/полёт`.

| Что | Команды |
|---|---|
| Ранги | `/rank Вася admin` (player, vip, mod, admin, owner) |
| Выдать одну команду навсегда | `/grant Вася fly`, забрать: `/revoke Вася fly` |
| Тег в чате и над головой | `/tag Вася красный Босс` |
| Скрипты | `/require 123456`, `/require require(123456).load("Имя")`, `/allowid 123456`, `/denyid 123456` |
| Способности | `/fly /noclip /god /invisible /speed /jump /size /effect /normal`, предметы: `/give Вася 99119240`, `/take Вася` |
| Игроки | `/kick /ban /unban /freeze /kill /heal /respawn /bring /goto /info` |
| Чат | `/silence /unsilence /lockchat /slowmode /announce` |
| Карта | `/map baseplate` (стартовая), `plaza`, `arena`, `tower`, `islands`; `/build шар 10 синий неон`, `/undo`, `/clearbuilds`, `/time /gravity /fog /light /music` |
| Режимы | `/mode lava`, `tag`, `king`, `swords`, `stop`; `/automode on` |

Ранг выше открывает больше команд: модератор — 2, админ — 3, владелец — 4 (число `Rank` у команды в `src/server/Commands`).

## Про require

- Модуль выполняется на сервере и может всё: менять игру, выдавать права, портить сохранения. Выдавайте `/require` только тем, кому доверяете.
- Поэтому игроки с выданным `/require` запускают только ID, разрешённые через `/allowid`. Владелец запускает любые. Отключить: `RequireOnlyApproved = false` в `src/shared/Config.luau`.
- Roblox загружает по ID только ваши модули или те, что автор открыл для всех.
- `/require` принимает только запись `require(ID)` с вызовами после неё, не произвольный код.

## Как добавлять новое

- Команда или способность: запись в `src/server/Commands/*.luau`. В чате и панели она появится сама.
- Режим: файл в `src/server/Modes/`.
- Карта: запись в `Map.List` в `src/server/Map.luau`.

Сборка: `rojo build -o AdminWorld.rbxl`. Проверка: `lune run tests/run.luau`.

## Живое управление (`tools/roblox.py`)

Нужен ключ Open Cloud, ограниченный этой игрой, с правами `universe-messaging-service:publish`, `universe-datastores.objects:read` и `universe-places:write`. Не храните ключ в репозитории: его владелец может выполнить в игре любой код.

```
python3 tools/roblox.py cmd "fly Vasya on"      команда
python3 tools/roblox.py run "return #workspace:GetChildren()"   разовый код с ответом
python3 tools/roblox.py code live/new.luau      внести изменение
python3 tools/roblox.py keep live/new.luau      внести и сохранить для новых серверов
python3 tools/roblox.py stop new                отменить
python3 tools/roblox.py list                    что работает и кто в игре
python3 tools/roblox.py publish                 новая версия самой игры
```

- Каждый сервер отвечает, получилось ли, и присылает список игроков.
- Изменение с тем же именем заменяет прошлое. Если в новом коде ошибка записи, прошлая версия продолжает работать; если он упал при запуске, изменение снимается целиком.
- Живому коду доступен весь серверный API Roblox и `local api = ...`:
  `api.add(объект, куда)`, `api.connect(событие, функция)`, `api.spawn(функция)`, `api.onStop(функция)` — исчезают при отмене;
  `api.eachPlayer(функция)`, `api.command(команда)`, `api.onInput(функция)`, `api.camera(игрок, данные)`;
  модули игры: `api.Abilities`, `api.Map`, `api.ModeService`, `api.Data` и другие.
- То, что код поменял напрямую (например, `workspace.Gravity`), при `stop` само не вернётся: верните это в `api.onStop`.
- Код исполняется на сервере. На устройстве игрока работает постоянный мост `src/client/Bridge.client.luau`: клавиши, касания, кнопки с атрибутом `Live` и камера (угол обзора, отдаление, тряска). Другой клиентский код добавляется через `publish` и появляется на новых серверах.
- Действиям игрока из `api.onInput` верить нельзя: проверяйте расстояния и права в самом изменении.
- Gear загружаются, только если их создал Roblox или создатель игры.
- `publish` заменяет место целиком: правки, сделанные прямо в Studio, пропадут, если их нет в `src/`.
