"""Готовит сборник скриптов (src/hub) из скачанных исходников.

python3 tools/hub.py <папка со scan.json>

Исходники - старые скрипты для Script Builder: им нужны LocalPlayer, мышь и клавиши. live/hub.luau даёт всё это
на сервере, а здесь выражения, которые подменить во время работы нельзя, заменяются на имена его окружения.
"""
import json
import pathlib
import re
import sys

# Не переносятся: нельзя по правилам Roblox, текст зашифрован и его не проверить, панели для взлома, пустышки
SKIP = {
    136, 210, 168, 157,  # сексуальное
    15, 25, 152, 153, 192, 221, 191,  # подрыв и выстрел в себя
    14, 46, 133, 145, 148, 150, 155, 158,  # зашифровано
    129, 130, 132, 139, 140, 141, 147, 149,  # панели, которые докачивают чужой код
    114, 122, 184,  # нужная модель удалена или закрыта автором
    95, 102, 137, 138, 146, 163,  # пустые или оборванные
    165, 169, 170, 171, 172, 173, 177,  # инструменты для программ-читов; R6, R15 и возрождение делает сам движок
}
WORDS = {"fuck": "heck", "shit": "dang", "bitch": "brute", "nigger": "dummyy", "nigga": "dummy", "allah": "aaaah"}
FIXES = [  # ошибки отдельных скриптов
    ("game.ReplicatedStorage.meleeEvent:FireServer(plr)", "HUB_HIT(plr)"),
    ('pl["Left Arm"].CFrame + Vector3.new(1,0,0)*CFrame.Angles', 'pl["Left Arm"].CFrame * CFrame.new(1,0,0)*CFrame.Angles'),
    ("local con=game:GetService'RunService'.RenderStepped", "con=game:GetService'RunService'.RenderStepped"),
    ("game.Workspace.CodedOverLordPlush", "owner.Character"),
    ("chatService.OnMessageReceived =", "local _ ="),
    ('loadstring(game:HttpGet("https://raw.githubusercontent.com/alekguzman91-code/scripts/refs/heads/main/kill2"))().Create', 'LoadLibrary("RbxUtility").Create'),
    ("PRESS X TO USING ME BITC", "PRESS X"),
    ("function BAN(CHARACTER)\n", "function BAN(CHARACTER)\n\tHUB_KICK(game.Players:GetPlayerFromCharacter(CHARACTER))\n"),
]
OWN = pathlib.Path(__file__).parent / "hub_own"
RENAME = {49: ("Vehicles", "Самолёт"), 134: ("GUI", "Скримеры у всех")}
KEYS = {49: [["e", "Выше"], ["q", "Ниже"], ["0", "Медленно"], ["z", "Звук"], ["x", "Сесть"]], 17: [["b", "Телепорт"], ["t", "Сброс"]]}
PART = 190_000  # предел одного StringValue - 200 000 символов
CLOSE = {")": "(", "]": "[", "}": "{"}


def start(text, end):
    """Начало цепочки вида game:GetService("Players").LocalPlayer, которая кончается на end."""
    i = end
    while i > 0:
        c = text[i - 1]
        if c in CLOSE:
            depth, j = 0, i
            while j > 0:
                j -= 1
                if text[j] in CLOSE:
                    depth += 1
                elif text[j] in "([{":
                    depth -= 1
                    if depth == 0:
                        break
            i = j
        elif c in "\"'":  # вызов без скобок: game:service'Players'
            j = text.rfind(c, 0, i - 1)
            if j <= 0:
                break
            i = j
        elif c.isalnum() or c in "_.:":
            i -= 1
        else:
            break
    return i


def replace(text, pattern, make):
    """Заменяет цепочку вместе с найденным хвостом."""
    out, last = [], 0
    for m in re.finditer(pattern, text):
        begin = start(text, m.start())
        if begin < last or begin == m.start():
            continue
        out += [text[last:begin], make(text[begin:m.start()], m)]
        last = m.end()
    return "".join(out) + text[last:]


def adapt(text):
    for bad, good in WORDS.items():
        text = re.sub(bad, lambda m: good.upper() if m[0].isupper() else good.capitalize() if m[0][0].isupper() else good, text, flags=re.I)
    text = replace(text, r":[gG]etMouse\(\s*\)", lambda _, m: "HUB_MOUSE")
    text = replace(text, r"\.CurrentCamera\b", lambda _, m: "HUB_CAMERA")
    text = replace(text, r"\.(Selected|Equipped)\s*:\s*[cC]onnect\b", lambda chain, m: f"HUB_TAKE({chain},'{m[1]}')")
    text = re.sub(r"(Parent\s*=\s*)HUB_CAMERA\b(?!\.)", r"\1workspace", text)
    text = re.sub(r"(?i:workspace)\.Base\b", "workspace.Baseplate", text)  # прежнее имя пола
    text = re.sub(r"(?i:\bgame\.)?(?i:workspace)\.YOURNAMEHERE", "owner.Character", text)
    for old, new in FIXES:
        text = text.replace(old, new)
    # служебная библиотека RbxUtility, которую давно убрали из Roblox: её роль играет окружение
    text = re.sub(r"loadstring\(game:GetObjects\(.rbxassetid://(?:5425999987|5209815302).\)\[1\]\.Source\)\(\)", "HUB_LIBRARY()", text)
    return text


SPECIAL = {"48": "0", "50": "2"}  # старые коды: Shift и Ctrl
DIGITS = dict(One="1", Two="2", Three="3", Four="4", Five="5", Six="6", Seven="7", Eight="8", Nine="9", Zero="0")
DULL = {"if", "return", "print", "wait", "swait", "task", "spawn", "for", "local", "pcall", "coroutine", "while", "repeat", "function", "game",
        "chat", "tween", "remove", "script", "math", "table", "instance", "warn", "connect", "new", "destroy", "play", "create", "stop", "delay", "error",
        "subtractstamin", "subtractstamina", "pairs", "ipairs", "notify", "tick", "tonumber", "lerp", "clerp", "newsound", "new_sound", "createsound", "test", "sound", "and", "playsound", "weldbetween",
        "normalmog", "recolortexta", "find_nearest_torso", "raycast", "settween", "strike", "untaghumanoid", "chatfunc", "getrid", "inform", "ctween"}


def keys(text):
    names = set(re.findall(r"KeyDown\s*:\s*[cC]onnect\(\s*function\(\s*(\w+)", text))
    for handler in re.findall(r"KeyDown\s*:\s*[cC]onnect\(\s*(\w+)\s*\)", text):
        names |= set(re.findall(r"function\s+" + handler + r"\s*\(\s*(\w+)", text))
    for a, b in re.findall(r"(\w+)\s*=\s*(\w+):lower\(\)", text):
        if b in names:
            names.add(a)
    names |= {"key", "Key", "k", "KEY"}
    found = {}
    var = "(?:" + "|".join(sorted(map(re.escape, names))) + r")\b"
    for m in re.finditer(var + r"(?::lower\(\)|:upper\(\)|:byte\(\))?\s*==\s*(?:[\"'](.)[\"']|(\d+))|KeyCode\.(\w+)|:byte\(\)\s*==\s*(\d+)", text):
        raw = m[1] or SPECIAL.get(m[2] or m[4] or "") or (m[3] and (DIGITS.get(m[3]) or (m[3] if len(m[3]) == 1 else {"LeftShift": "0", "LeftControl": "2"}.get(m[3]))))
        if not raw or not raw.strip():
            continue
        key = raw.lower()
        label = ""
        after = text[m.end():m.end() + 400]
        then = after.find("then")
        if then >= 0:
            # первое говорящее имя функции сразу после условия, до следующей клавиши
            body = re.split(r"\belseif\b|KeyCode\.|\bend\)", after[then + 4:])[0]
            for name in re.findall(r"(?<![.:\w])([A-Za-z_]\w{2,})\s*\(", body):
                if name.lower() not in DULL and "daddy" not in name.lower():
                    label = re.sub(r"(?<=[a-z])(?=[A-Z])|_", " ", name)[:14].strip()
                    break
        if key not in found or (label and not found[key]):
            found[key] = label
    return [[k, v] for k, v in list(found.items())[:30]]


def main():
    source = pathlib.Path(sys.argv[1])
    target = pathlib.Path("src/hub")
    target.mkdir(exist_ok=True)
    for old in target.iterdir():
        old.unlink()
    items = []
    for x in json.loads((source / "scan.json").read_text()):
        if x["i"] in SKIP:
            continue
        own = OWN / f"{x['i']}.lua"  # наша версия вместо оригинала
        text = adapt((own if own.exists() else pathlib.Path(x["final"])).read_text(encoding="utf8", errors="replace").lstrip("\ufeff"))
        parts = [text[i:i + PART] for i in range(0, len(text), PART)]
        for n, part in enumerate(parts):
            (target / f"s{x['i']}_{n}.txt").write_text(part)
        name = re.sub(r"\s*\((Press|With|Buggy|Broken|No anim|Pass).*?\)", "", x["name"])
        tab, name = RENAME.get(x["i"], (x["tab"], name))
        buttons = KEYS.get(x["i"]) or keys(text)
        items.append({"id": x["i"], "tab": tab, "name": name, "parts": len(parts), "keys": buttons, "models": [int(n) for n in dict.fromkeys(re.findall(r"GetObjects\(.rbxassetid://(\d+)", re.sub(r"--\[\[.*?\]\]", "", text, flags=re.S)))], "from": "" if own.exists() else (x["chain"] or x["urls"] or [""])[-1]})
    (target / "index.json").write_text(json.dumps(items, ensure_ascii=False, indent=1))
    print(len(items), "скриптов,", sum(f.stat().st_size for f in target.iterdir()) // 1024, "КБ")
    for x in items:
        print(x["id"], x["tab"][:4], x["name"], " ".join(k + (":" + v if v else "") for k, v in x["keys"]))


main()
