#!/usr/bin/env python3
"""Сборка игры «Своя игра» из шаблона svoyaigra.

  python3 tools/build.py games/<id>        → games/<id>/build/game.html и pult.html

Берёт: engine/ (общий движок) + games/<id>/config.json, content.js, art.js, pron.json, sig.png.
Озвучка, офлайн-файл и проверки — tools/make.py.
"""
import sys, re, os, json, base64
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/"
E = ROOT + "engine/"
G = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ROOT + "games/kapitanskaya") + "/"
OUT = G + "build/"; os.makedirs(OUT, exist_ok=True)
C = json.load(open(G + "config.json", encoding="utf-8"))
t = open(E + "template.html", encoding="utf-8").read()
content = open(G + "content.js", encoding="utf-8").read()
art = open(G + "art.js", encoding="utf-8").read()
extra = open(E + "extra.css", encoding="utf-8").read()
PRONF = G + "pron.json"

def rep(old, new, count=1):
    global t
    n = t.count(old)
    if n != count:
        sys.exit(f"ERROR: expected {count} occurrence(s), found {n}: {old[:80]!r}")
    t = t.replace(old, new)

# 1. подпись автора в итогах (своя картинка, прозрачный фон)
lines = t.split("\n")
SIGF = G + C.get("signature", "sig.png")
if os.path.exists(SIGF):
    SIG = base64.b64encode(open(SIGF, "rb").read()).decode()
    sig_html = '        <div class="sig"><img src="data:image/png;base64,' + SIG + '" alt="' + C.get("signatureAlt", "Подпись автора") + '"></div>'
else:
    sig_html = ""
keep = [sig_html if '<div class="sig">' in l else l for l in lines]
assert sum('<div class="sig">' in l for l in lines) == 1, "sig line"
t = "\n".join(keep)

# 2. стиль: палитра, шрифты, фон, переход, частицы (engine/styles/<стиль>.json + правки из config.json)
import style_lib as SL
ST = SL.load_style(G, C); T = SL.tokens(ST); CMAP = SL.color_map(ST)
for a, b in CMAP.items():
    t = t.replace(a, b)
F = ST["fonts"]
if F != SL.DEFAULT_FONTS:
    old = re.search(r'<link rel="stylesheet" href="https://fonts.googleapis.com/css2\?[^"]+">', t).group(0)
    rep(old, '<link rel="stylesheet" href="' + SL.google_fonts_url(list(dict.fromkeys(F.values()))) + '">')
    rep('--f-display:"Prata",', '--f-display:"' + F["display"] + '","Prata",')
    rep('--f-body:"Cormorant Garamond",', '--f-body:"' + F["body"] + '","Cormorant Garamond",')
    rep('--f-ui:"Montserrat",', '--f-ui:"' + F["ui"] + '","Montserrat",')
json.dump([SL.font_info(f) for f in dict.fromkeys(F.values())], open(OUT + "fonts.json", "w"), ensure_ascii=False)
print("стиль:", ST["name"], "| переход:", ST.get("transition"), "| частицы:", ST.get("particles"), "| фон:", ST.get("background"), "| шрифты:", ", ".join(dict.fromkeys(F.values())))

# 3. тексты игры
TL = C["titleLines"]; letters = "|".join(TL); big_from = len(TL[0]) if len(TL) > 1 else (-1 if len(TL[0]) <= 7 else 999)  # короткое однострочное название — крупно
rep("<title>Своя игра «Недоросль»</title>", "<title>Своя игра «" + C["title"] + "»</title>")
rep('aria-label="Недоросль"></h1>', 'aria-label="' + C["title"] + '"></h1>')
rep('[..."НЕДОРОСЛЬ"].map((c,i)=>`<span style=', '[...' + json.dumps(letters, ensure_ascii=False) + '].map((c,i)=>c==="|"?"<br>":`<span${i>' + str(big_from) + '?\' class="big"\':""} style=')
rep("Своя игра · 8 класс", "Своя игра · " + C.get("grade", ""))
rep("по комедии Д. И. Фонвизина (1781) и одноимённому спектаклю", C["subtitle"])
rep("РОССИЯ · XVIII ВЕК · КЛАССИЦИЗМ", C["foot"])
rep("<b>НЕДОРОСЛЬ</b>", "<b>" + C["brand"] + "</b>")
rep('KEY="nedorosl-svoya-igra-v1"', 'KEY="' + C["storageKey"] + '"')
rep('<div class="sign" aria-label="Автор: K.M.">K.M.</div>', '<div class="sign" aria-label="Автор: ' + C.get("initials", "") + '">' + C.get("initials", "") + '</div>')

# 4. данные: темы, коты, финал, задания на «+»
s = t.index("const THEMES = [")
e = t.index("const VALUES=")
t = t[:s] + content + t[e:]

# 5. кот в мешке: текстовые вопросы (без уравнений)
rep('theme:"Алгебра: квадратное уравнение"', 'theme:' + json.dumps(C.get("catTheme", "Кот в мешке"), ensure_ascii=False))
rep('q:`${CATS[k].q}<span class="eq">${CATS[k].eq}</span>`', 'q:CATS[k].q')

# 6. иллюстрации: новые сцены по референсам; cat/gold/curtain — из шаблона
s = t.index("const ART={")
cat_start = t.index(" cat(){", s)
cur_end = t.index("curtain(){return ART.stage()}", s) + len("curtain(){return ART.stage()}")
cat_gold = t[cat_start:cur_end]
g0=cat_gold.index(" gold(){"); g1=cat_gold.index(" curtain(){")
cat_gold = cat_gold[:g0] + cat_gold[g1:]   # значок 1000 — свой (art.js)
cat_gold = cat_gold.replace("+catSVG(50,40,1)+aged()", "+'<g filter=\"url(#inkOutline)\">'+catSVG(50,40,1)+'</g>'+sparkK(90,200,.9,0)+sparkK(330,230,.7,1)+sparkK(320,430,.6,1.7)+aged()")
art_body = art.split("const ART={", 1)[1]           # методы портрет..words + запятая
helpers = open(E + "art_kit.js", encoding="utf-8").read() + "\n" + art.split("const ART={", 1)[0]  # общие инструменты + палитра/помощники игры
new_block = helpers + "const ART={" + art_body.rstrip() + "\n" + cat_gold + "\n};"
end = t.index("\n};", cur_end) + len("\n};")
t = t[:s] + new_block + t[end:]

# 6b. финал — иллюстрация-ротонда в стиле фото-референса 2
rep('art:"gold",q:FINAL.q', 'art:"' + C.get("finalArt", "gold") + '",q:FINAL.q')

# 6c. переход между экранами: clouds | curtain (шторы шаблона) | fade
if ST.get("transition") == "clouds":
    rep('<div id="curtain" class="closed"><div class="half l"></div><div class="half r"></div><div class="valance"></div></div>',
        '<div id="curtain" class="closed"><div class="half l">' + SL.cloud_bank(3) + '</div><div class="half r">' + SL.cloud_bank(8) + '</div><div class="valance"></div></div>')

# 6d. фон-сцена: fortress | sky | forest | city | custom (games/<id>/background.svg) | none
bg = SL.background_html(ST, T)
if bg: rep('<div id="spot"></div>', '<div id="spot"></div>\n  ' + bg)

# 6e. частицы: snow | leaves | stars | none | dust (как в шаблоне)
pj = SL.particles_js(ST.get("particles", "dust"), T)
if pj:
    a = t.index("const motes=Array.from("); b = t.index("\n", a) if t.find(";", a) > t.find("\n", a) else t.index(";", a) + 1
    t = t[:a] + pj[0] + t[b:]
    a = t.index("for(const m of motes){"); b = t.index("cx.fill()}", a) + len("cx.fill()}")
    t = t[:a] + pj[1] + t[b:]
rep('rgba(255,200,110,${s.life})', SL.rgb_str(T["goldHi"]) + ',${s.life})')

# 6f. контур для кота (светлая обводка + тушь) — общий фильтр
OUTL = ('<filter id="inkOutline" x="-20%" y="-20%" width="140%" height="140%"><feMorphology in="SourceAlpha" operator="dilate" radius="2.5" result="d1"/><feFlood flood-color="' + SL.mix(T["paper"], "#ffffff", .7) + '"/>'
        '<feComposite in2="d1" operator="in" result="light"/><feMorphology in="SourceAlpha" operator="dilate" radius="5" result="d2"/><feFlood flood-color="' + SL.mix(T["bg"], "#000000", .1) + '"/><feComposite in2="d2" operator="in" result="ink"/>'
        '<feMerge><feMergeNode in="ink"/><feMergeNode in="light"/><feMergeNode in="SourceGraphic"/></feMerge></filter>')
i=t.index("</defs>"); t=t[:i]+OUTL+t[i:]
rep('$("catScene").innerHTML=`<svg viewBox="0 0 300 420">${catSVG(0,0,1)}</svg>`;', '$("catScene").innerHTML=`<svg viewBox="0 0 300 420" style="overflow:visible"><g filter="url(#inkOutline)">${catSVG(0,0,1)}</g></svg>`;')

# 6g. правила, панель ходов, модуль ходов
RULES = "<ol>\n" + "".join("        <li>" + r + "</li>\n" for r in C["rules"]) + "      </ol>"
a=t.index('<div class="paper" id="rulesBox"'); s=t.index("<ol>",a); e=t.index("</ol>",s)+5
t=t[:s]+RULES+t[e:]
rep('<div class="label">ФИНАЛЬНЫЙ ВОПРОС</div>', '<div class="label turnbox" id="turnBox"></div>')
rep('Два вопроса в одном. Оценку получает только команда, ответившая на вопрос.', 'Два вопроса в одном. Оценку получает только команда, ответившая на вопрос. Затем — задания на «+» для остальных команд.')
TURNS = open(E + "turns.js", encoding="utf-8").read()
if not ST.get("colors"):  # не эталонная палитра: перекрасить диаграмму и оверлеи движка
    TURNS = SL.recolor_engine(TURNS, T); extra = SL.recolor_engine(extra, T)
FEAT = open(E + "features.js", encoding="utf-8").read()
PRON = json.load(open(PRONF, encoding="utf-8")).get("replace", {}) if os.path.exists(PRONF) else {}
REMOTE = "const PRON=" + json.dumps(PRON, ensure_ascii=False) + ";\n" + open(E + "remote.js", encoding="utf-8").read()
PERFJS = open(E + "perf.js", encoding="utf-8").read()
i = t.rindex("</script>"); t = t[:i] + TURNS + FEAT + REMOTE + PERFJS + t[i:]
VEN = ROOT + "tools/node_modules/"
if not os.path.isdir(VEN): sys.exit("Нет библиотек: выполните  cd svoyaigra/tools && npm install")
def lib(p): return open(p, encoding="utf-8").read().replace("</script", "<\\/script")
GAME = {k: C[k] for k in ("id", "title", "file", "site", "repo", "adminPub", "adminSalt")}
GAMEJS = "const GAME=" + json.dumps(GAME, ensure_ascii=False) + ";\n"
LIBS = {"MQTT": lib(VEN + "mqtt/dist/mqtt.min.js"), "NACL": lib(VEN + "tweetnacl/nacl-fast.min.js"), "QR": lib(VEN + "qrcode-generator/qrcode.js"), "KDNET": GAMEJS + lib(E + "kdnet.js")}
rep("const VOICE={};\n</script>", "const VOICE={};\n</script>\n<script>\n/* второй голос (Дмитрий) */\nconst VOICE2={};\n</script>")
rep("const VOICE2={};\n</script>", "const VOICE2={};\n</script>\n" + "".join("<script>\n" + LIBS[k] + "\n</script>\n" for k in ("MQTT", "NACL", "QR", "KDNET")))
PULT = open(E + "pult_src.html", encoding="utf-8").read().replace("{{TITLE}}", C["title"])
if ST["name"] != "ink-sky" or ST["palette"] != json.load(open(SL.STY + "ink-sky.json", encoding="utf-8"))["palette"]:
    PULT = PULT.replace("</style>", SL.pult_vars(T) + "\nhtml,body{background:radial-gradient(ellipse 120% 60% at 50% -10%," + SL.mix(T["bg"], T["primaryHi"], .3) + ",var(--ink) 60%) fixed,var(--ink)}\n</style>", 1)
if F != SL.DEFAULT_FONTS:
    PULT = PULT.replace("font-family:Montserrat,", 'font-family:"' + F["ui"] + '",Montserrat,').replace("font-family:Prata,", 'font-family:"' + F["display"] + '",Prata,')
    PULT = re.sub(r'<link rel="stylesheet" href="https://fonts.googleapis.com/css2\?[^"]+">', lambda m: '<link rel="stylesheet" href="' + SL.google_fonts_url(list(dict.fromkeys([F["display"], F["ui"]]))) + '">', PULT, count=1)
for k in ("MQTT", "NACL", "KDNET"): PULT = PULT.replace("{{" + k + "}}", LIBS[k])
PULT = PULT.replace("{{PULT}}", lib(E + "pult.js"))
open(OUT + "pult.html", "w", encoding="utf-8").write(PULT)

# 7. CSS-анимации
STYLE_CSS = ("" if ST["own_stage"] else SL.stage_css(ST, T)) + "".join(open(f, encoding="utf-8").read() + "\n" for f in ST["css_files"])
rep("</style>", extra + STYLE_CSS + "</style>")

if not t.lstrip().startswith("<meta charset"): t = '<meta charset="utf-8">\n' + t
open(OUT + "game.html", "w", encoding="utf-8").write(t)
print("ok", OUT + "game.html", len(t))
