#!/usr/bin/env python3
"""Развернуть шаблон svoyaigra и создать заготовку новой игры.

  python3 new_game.py <id> "<Название>" [--dir ПАПКА] [--grade "8 класс"] [--style forest]

  <id>    латиницей, имя папки игры на сайте (например  revizor)
  стиль   готовый стиль из engine/styles (ink-sky, theatre, forest, cosmos, city); дальше — tools/style.py
  ПАПКА   куда развернуть шаблон (по умолчанию ./svoyaigra; если там уже есть engine/, шаблон не трогается)

Создаёт ПАПКА/games/<id>/ из эталона «Капитанская дочка» и подставляет в config.json id, название,
заголовок, имя файла и ключ сохранения. Вопросы (content.js), иллюстрации (art.js), правила и ключ
ведущего меняются дальше по SKILL.md.
"""
import json, os, re, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
TPL = os.path.join(os.path.dirname(HERE), "assets", "template")
if not os.path.isdir(TPL):  # копия навыка в репозитории (.claude/skills/svoyaigra): шаблон — папка svoyaigra/ репозитория
    TPL = os.path.abspath(os.path.join(HERE, "..", "..", "..", "..", "svoyaigra"))
args = sys.argv[1:]


def opt(name, default):
    if name in args:
        i = args.index(name)
        value = args[i + 1]
        del args[i:i + 2]
        return value
    return default


DIR = os.path.abspath(opt("--dir", "svoyaigra"))
GRADE = opt("--grade", None)
STYLE = opt("--style", None)
if len(args) < 2:
    sys.exit(__doc__)
gid, title = args[0], args[1].strip()
if not re.fullmatch(r"[a-z][a-z0-9-]{1,40}", gid):
    sys.exit("id — латинские строчные буквы, цифры и дефис, например  revizor")

if not os.path.isdir(os.path.join(DIR, "engine")):
    shutil.copytree(TPL, DIR, dirs_exist_ok=True)
    print("шаблон развёрнут:", DIR)
else:
    print("шаблон уже есть, не трогаю:", DIR)

src, dst = os.path.join(DIR, "games", "kapitanskaya"), os.path.join(DIR, "games", gid)
if os.path.exists(dst):
    sys.exit("игра уже существует: " + dst)
shutil.copytree(src, dst, ignore=shutil.ignore_patterns("build", "dist", "media", "style.css", "background.svg"))

cfg_path = os.path.join(dst, "config.json")
C = json.load(open(cfg_path, encoding="utf-8"))
up = title.upper()
words = up.split()
if len(up) > 12 and len(words) > 1:  # две строки заголовка, вторая рисуется крупнее
    k = min(range(1, len(words)), key=lambda n: abs(len(" ".join(words[:n])) - len(" ".join(words[n:]))))
    lines = [" ".join(words[:k]), " ".join(words[k:])]
else:
    lines = [up]
camel = "".join(p.capitalize() for p in gid.split("-"))
C.update({
    "id": gid, "title": title, "file": camel + "_Svoya_igra", "titleLines": lines, "brand": up,
    "storageKey": gid + "-svoya-igra-v1", "catTheme": "«" + title + "»",
    "subtitle": "ЗАМЕНИТЬ: подзаголовок (автор, год, жанр)",
    "foot": "ЗАМЕНИТЬ: строка внизу заставки",
})
if GRADE:
    C["grade"] = GRADE
if STYLE:
    if not os.path.exists(os.path.join(DIR, "engine", "styles", STYLE + ".json")):
        sys.exit("нет стиля " + STYLE + ": " + ", ".join(sorted(f[:-5] for f in os.listdir(os.path.join(DIR, "engine", "styles")) if f.endswith(".json"))))
    C["style"] = STYLE
json.dump(C, open(cfg_path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)

print("игра создана:", dst)
print(f"""
Дальше:
  1. cd {DIR}/tools && npm install                  библиотеки для сборки и проверок
  2. node tools/mkadmin.js "пароль ведущего"        → adminPub и adminSalt в games/{gid}/config.json
  3. заменить в games/{gid}/: config.json (subtitle, foot, rules), content.js (вопросы),
     art.js (иллюстрации), pron.json (ударения), sig.png (подпись автора или удалить)
  3a. стиль и фон: python3 tools/style.py --list  /  --preset …  /  --from-image референс.png
  4. python3 tools/make.py games/{gid} --fast       вёрстка, тесты, скриншоты — смотреть глазами
  5. python3 tools/make.py games/{gid}              полный цикл с озвучкой → games/{gid}/dist/
""")
