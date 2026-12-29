#!/usr/bin/env python3
"""Связь с опубликованной игрой через Open Cloud.

  python3 tools/roblox.py publish            собрать и опубликовать игру
  python3 tools/roblox.py cmd "map arena"    выполнить команду на всех серверах

Переменные: ROBLOX_UNIVERSE_ID, ROBLOX_PLACE_ID (для publish), ROBLOX_API_KEY.
Права ключа: universe-places:write и universe-messaging-service:publish.
"""
import json
import os
import subprocess
import sys
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
API = "https://apis.roblox.com"


def env(name, default=None):
    value = os.environ.get(name, default)
    if not value:
        sys.exit(f"Не задана переменная {name}")
    return value


def post(path, body, content_type):
    # Если ключ добавляет сетевой прокси среды, подойдёт заглушка.
    headers = {"x-api-key": env("ROBLOX_API_KEY", "set-by-proxy"), "Content-Type": content_type}
    request = urllib.request.Request(API + path, data=body, headers=headers, method="POST")
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return response.read().decode()
    except urllib.error.HTTPError as error:
        sys.exit(f"Roblox ответил {error.code}: {error.read().decode()[:500]}")


def main():
    if sys.argv[1:] == ["publish"]:
        universe, place = env("ROBLOX_UNIVERSE_ID"), env("ROBLOX_PLACE_ID")
        output = os.path.join(ROOT, "AdminWorld.rbxl")
        subprocess.run(["rojo", "build", os.path.join(ROOT, "default.project.json"), "-o", output], check=True)
        with open(output, "rb") as file:
            data = file.read()
        path = f"/universes/v1/{universe}/places/{place}/versions?versionType=Published"
        print("Опубликовано:", post(path, data, "application/octet-stream"))
    elif len(sys.argv) == 3 and sys.argv[1] == "cmd":
        message = json.dumps({"command": sys.argv[2]}, ensure_ascii=False)
        body = json.dumps({"topic": "ClaudeLive", "message": message}).encode()
        post(f"/cloud/v2/universes/{env('ROBLOX_UNIVERSE_ID')}:publishMessage", body, "application/json")
        print("Отправлено на все серверы")
    else:
        sys.exit(__doc__)


main()
