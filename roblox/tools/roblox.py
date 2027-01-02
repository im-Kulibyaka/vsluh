#!/usr/bin/env python3
"""Живое управление опубликованной игрой через Open Cloud. Серверы не перезапускаются.

  python3 tools/roblox.py run "return 1"       разовый код, печатает ответ
  python3 tools/roblox.py code live/new.luau   внести изменение (имя = имя файла)
  python3 tools/roblox.py keep live/new.luau   то же, и сохранить для новых серверов
  python3 tools/roblox.py stop new             отменить изменение и убрать из сохранённых
  python3 tools/roblox.py list                 какие изменения работают и кто в игре
  python3 tools/roblox.py publish              собрать и опубликовать (для новых серверов)
  python3 tools/roblox.py publish live/a.luau  то же и вшить живой код: новые серверы сами его запустят и сохранят
  python3 tools/roblox.py journal [сколько]    ошибки и показания, которые игра записала сама

Переменные: ROBLOX_UNIVERSE_ID, ROBLOX_PLACE_ID (для publish), ROBLOX_API_KEY.
Права ключа: universe-messaging-service:publish, universe-datastores.objects:read,
universe-places:write.
"""
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
import uuid

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
API = os.environ.get("ROBLOX_API_URL", "https://apis.roblox.com")
LIMIT = 900  # Roblox принимает сообщение до 1 КБ
PIECE = 50000  # знаков живого кода в одной строке: предел Roblox 200 000 байт


def env(name, default=None):
    value = os.environ.get(name, default)
    if not value:
        sys.exit(f"Не задана переменная {name}")
    return value


def call(method, path, body=None, content_type="application/json", missing_ok=False):
    # Если ключ добавляет сетевой прокси среды, подойдёт заглушка.
    headers = {"x-api-key": env("ROBLOX_API_KEY", "set-by-proxy"), "Content-Type": content_type}
    request = urllib.request.Request(API + path, data=body, headers=headers, method=method)
    for attempt in range(1, 9):
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                return response.read().decode()
        except urllib.error.HTTPError as error:
            if missing_ok and error.code == 404:
                return None
            if error.code == 429 and attempt < 8:  # большая правка из многих частей упёрлась в предел сообщений
                time.sleep(attempt + 1)
                continue
            sys.exit(f"Roblox ответил {error.code}: {error.read().decode()[:500]}")


def universe():
    return f"/cloud/v2/universes/{env('ROBLOX_UNIVERSE_ID')}"


def encode(message):
    return json.dumps(message, ensure_ascii=False, separators=(",", ":"))


def send(message):
    body = json.dumps({"topic": "ClaudeLive", "message": encode(message)}).encode()
    call("POST", universe() + ":publishMessage", body)


def slim(code):
    """Без отступов и строк-комментариев: в одно сообщение влезает больше. Номера строк в ошибках не сдвигаются."""
    if "[[" in code or "\\\n" in code:
        return code  # многострочный текст: отступы могут быть его частью
    lines = (line.strip() for line in code.split("\n"))
    return "\n".join("" if line.startswith("--") and not line.startswith("--!") else line for line in lines)


def split(code, base):
    parts, current = [], ""
    for char in code:
        probe = encode({**base, "part": 999, "total": 999, "code": current + char})
        if len(probe.encode()) > LIMIT:
            parts.append(current)
            current = ""
        current += char
    return parts + [current]


def wait_result(ident):
    """Ждём ответы серверов: каждый дописывает свой в одну запись."""
    path = universe() + "/data-stores/Live_v1/entries/result"
    servers, deadline, quiet = {}, time.time() + 25, 0
    while time.time() < deadline and quiet < 3:
        time.sleep(2)
        raw = call("GET", path, missing_ok=True)
        value = json.loads(raw).get("value") if raw else None
        fresh = value["servers"] if value and value.get("id") == ident else {}
        quiet = quiet + 1 if fresh and len(fresh) == len(servers) else 0
        servers = fresh
    if not servers:
        sys.exit("Ни один сервер не ответил: в игре никого нет или версия без живого управления")
    for name, answer in servers.items():
        print(f"[{name}] {'OK' if answer['ok'] else 'ОШИБКА'}: {answer['text']}")
        print("   игроки:", ", ".join(answer["players"]) or "нет")
    # Игрок находится на одном сервере, остальные законно отвечают «не найден».
    sys.exit(0 if any(answer["ok"] for answer in servers.values()) else 1)


def project(files):
    """Проект для сборки; вшитый живой код лежит в ServerStorage.LivePack строками."""
    path = os.path.join(ROOT, "default.project.json")
    if not files:
        return path
    with open(path, encoding="utf-8") as file:
        tree = json.load(file)
    pack = {"$className": "Folder"}
    for order, name in enumerate(files):  # запускаются в том же порядке
        with open(name, encoding="utf-8") as file:
            code = slim(file.read())
        parts = [code[at:at + PIECE] for at in range(0, len(code), PIECE)]
        pack[os.path.splitext(os.path.basename(name))[0]] = {
            "$className": "Folder", "$attributes": {"At": int(time.time()) + order},
            **{f"Part{index}": {"$className": "StringValue", "$properties": {"Value": part}} for index, part in enumerate(parts, 1)}}
    tree["tree"]["ServerStorage"]["LivePack"] = pack
    path = os.path.join(ROOT, "pack.project.json")
    with open(path, "w", encoding="utf-8") as file:
        json.dump(tree, file, ensure_ascii=False)
    return path


def build(files, output):
    path = project(files)
    try:
        subprocess.run(["rojo", "build", path, "-o", output], check=True)
    finally:
        if files:
            os.remove(path)


def journal(count):
    raw = call("GET", universe() + "/data-stores/Live_v1/entries/journal", missing_ok=True)
    value = json.loads(raw).get("value") if raw else {}
    for item in sorted((value.get("errors") or {}).values(), key=lambda item: item["last"])[-count:]:
        print(time.strftime("%d.%m %H:%M", time.gmtime(item["last"])), f"v{item['version']} ×{item['count']} [{item['who']}]", item["text"])
    for item in (value.get("reports") or [])[-count:]:
        print(time.strftime("%d.%m %H:%M", time.gmtime(item["at"])), f"v{item['version']}", item["text"])


def publish(files):
    place = env("ROBLOX_PLACE_ID")
    output = os.path.join(ROOT, "kulibyaka-basplate.rbxl")
    build(files, output)
    with open(output, "rb") as file:
        data = file.read()
    path = f"/universes/v1/{env('ROBLOX_UNIVERSE_ID')}/places/{place}/versions?versionType=Published"
    print("Опубликовано:", call("POST", path, data, "application/octet-stream"))


def main():
    args, ident = sys.argv[1:], uuid.uuid4().hex[:10]
    if args[:1] == ["publish"]:
        publish(args[1:])
    elif args[:1] == ["journal"]:
        journal(int(args[1]) if len(args) > 1 else 40)
    elif len(args) == 2 and args[0] in ("run", "code", "keep"):
        if args[0] == "run":
            name, code = "run", args[1]
        else:
            name = os.path.splitext(os.path.basename(args[1]))[0]
            with open(args[1], encoding="utf-8") as file:
                code = slim(file.read())
        base = {"id": ident, "name": name[:50]}
        if args[0] == "keep":
            base["keep"] = True
        parts = split(code, base)
        if len(parts) > 100:
            sys.exit("Код слишком большой для одного изменения, разделите его на несколько файлов")
        for index, part in enumerate(parts, 1):
            send({**base, "part": index, "total": len(parts), "code": part})
        wait_result(ident)
    elif len(args) == 2 and args[0] == "stop":
        send({"id": ident, "stop": args[1]})
        wait_result(ident)
    elif args == ["list"]:
        send({"id": ident, "list": True})
        wait_result(ident)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
