# Admin World — игра для Roblox

Готовый файл: `AdminWorld.rbxl`. Код лежит в `src/`, файл собирается из него.

## Запуск

1. Откройте `AdminWorld.rbxl` в Roblox Studio (Windows или Mac) и нажмите **Play**. В Studio вы всегда владелец.
2. Опубликуйте: **File → Publish to Roblox**. Создатель игры автоматически становится владельцем.
3. Чтобы ранги и победы сохранялись и при проверке в Studio, включите **Game Settings → Security → Enable Studio Access to API Services**. В опубликованной игре это не нужно.

## Управление

Команды пишутся в чат (`/fly Вася`) или выбираются в «Панели» (кнопка справа вверху или F4). Имя можно писать не полностью. Вместо имени: `me`, `all`, `others`, `random`. У каждой команды есть русское имя, например `/полёт`.

| Что | Команды |
|---|---|
| Ранги | `/rank Вася admin` (player, vip, mod, admin, owner) |
| Выдать одну команду навсегда | `/grant Вася fly`, забрать: `/revoke Вася fly` |
| Тег в чате и над головой | `/tag Вася красный Босс` |
| Скрипты | `/require 123456`, `/require require(123456).load("Имя")`, `/allowid 123456`, `/denyid 123456` |
| Способности | `/fly /noclip /god /invisible /speed /jump /size /effect /give /normal` |
| Игроки | `/kick /ban /unban /freeze /kill /heal /respawn /bring /goto /info` |
| Чат | `/silence /unsilence /lockchat /slowmode /announce` |
| Карта | `/map plaza`, `arena`, `tower`, `islands`; `/build шар 10 синий неон`, `/undo`, `/clearbuilds`, `/time /gravity /fog /light /music` |
| Режимы | `/mode lava`, `tag`, `king`, `swords`, `stop`; `/automode on` |

Ранг выше открывает больше команд: модератор — 2, админ — 3, владелец — 4 (число `Rank` у команды в `src/server/Commands`).

## Про require

- Модуль выполняется на сервере и может всё: менять игру, выдавать права, портить сохранения. Выдавайте `/require` только тем, кому доверяете.
- Поэтому игроки с выданным `/require` запускают только ID, разрешённые через `/allowid`. Владелец запускает любые. Отключить: `RequireOnlyApproved = false` в `src/shared/Config.luau`.
- Roblox загружает по ID только ваши модули или те, что автор открыл для всех.
- Это не консоль произвольного кода: принимается только запись `require(ID)` с вызовами после неё.

## Как добавлять новое

- Команда или способность: запись в `src/server/Commands/*.luau`. В чате и панели она появится сама.
- Режим: файл в `src/server/Modes/`.
- Карта: запись в `Map.List` в `src/server/Map.luau`.

Сборка: `rojo build -o AdminWorld.rbxl`. Проверка: `lune run tests/run.luau`.

## Обновление опубликованной игры без Studio

`tools/roblox.py` работает через Open Cloud. Нужен ключ с правами `universe-places:write` и `universe-messaging-service:publish`, ограниченный этой игрой. Не храните ключ в репозитории.

```
python3 tools/roblox.py publish          # новая версия игры
python3 tools/roblox.py cmd "map arena"  # команда на всех работающих серверах
```

Публикация заменяет место целиком: правки, сделанные прямо в Studio, пропадут, если их нет в `src/`. Команда извне выполняется с правами владельца.
