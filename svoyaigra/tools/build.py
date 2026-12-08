#!/usr/bin/env python3
"""Сборка игры «Своя игра» из шаблона svoyaigra.

  python3 tools/build.py games/<id>        → games/<id>/build/game.html и pult.html

Берёт: engine/ (общий движок) + games/<id>/config.json, content.js, art.js, pron.json, sig.png.
Озвучка, офлайн-файл и проверки — tools/make.py.
"""
import sys, re, os, json, base64, random, math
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

# 2. палитра «по референсам»: тушь, небесная лазурь, листва (вместо бордо и охры)
COLORS = {
 "#14110e":"#0e1418", "#1d1915":"#141c22", "#3a2e26":"#27323b", "#2a221c":"#1d262e",
 "#dccbad":"#d6e3eb", "#c9b593":"#b7c9d5", "#ebdfc8":"#e6eef3", "#a8987d":"#9fb1bd",
 "#2b211a":"#17222c", "#17120f":"#0f161b", "#efe3cb":"#eef3f5", "#5d4b3b":"#3b4a57",
 "#e6d7bb":"#f1f6f9", "#a3281e":"#2f6f98", "#c63a2b":"#5a9ccb", "#7b1d16":"#1d4a68",
 "#6e1912":"#173b54", "#4d0f0b":"#173b54", "#8e2219":"#2a6088", "#5e140e":"#1d4a68",
 "#b8321f":"#3f7fae", "#f08a72":"#9fd0ef", "#e8a090":"#bfe0f2", "#c18b37":"#9cc04a",
 "#e3b35e":"#c9e27a", "#f3d18b":"#e6f2b0", "#8a5d1e":"#4f6a22", "#6b4716":"#3a4d18",
 "#d9a24a":"#b9d15a", "#fbe7b0":"#f5fbd8", "#4d3e32":"#2d3a46", "#1e1713":"#101820",
 "#5a3a1a":"#2a3a46", "#2a1a14":"#16242f", "#3b2a14":"#1d2c38", "#6a4a1c":"#2f5570",
 "#2c241e":"#222d36", "#1b1713":"#151d24", "#e6e6e6":"#e6e6e6",
 "rgba(193,139,55":"rgba(156,192,74", "rgba(227,179,94":"rgba(201,226,122",
 "rgba(198,58,43":"rgba(90,156,203", "rgba(255,214,150":"rgba(200,230,255",
 "rgba(255,240,210":"rgba(230,245,255", "rgba(58,46,38":"rgba(39,50,59",
 "rgba(29,25,21":"rgba(20,28,34",
}
head_end = t.index("<script>")  # цвета меняем только в оформлении и SVG-шаблонах (не трогаем JS-логику)
head, body = t[:head_end], t[head_end:]
for a, b in COLORS.items():
    head = head.replace(a, b)
t = head + body
# цвета внутри SVG-определений (до скриптов) уже заменены; внутри скрипта — только явные строки ниже
for a, b in COLORS.items():
    t = t.replace(a, b)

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
helpers = art.split("const ART={", 1)[0]            # AK, sv, skyG, stoneP, cloud, bird, leafC
new_block = helpers + "const ART={" + art_body.rstrip() + "\n" + cat_gold + "\n};"
end = t.index("\n};", cur_end) + len("\n};")
t = t[:s] + new_block + t[end:]

# 6b. финал — иллюстрация-ротонда в стиле фото-референса 2
rep('art:"gold",q:FINAL.q', 'art:"' + C.get("finalArt", "gold") + '",q:FINAL.q')

# 6c. переход «облака» вместо штор
def cloud_bank(seed):
    random.seed(seed); s=[]
    CP="M0 22 C-6 4 14 -2 22 8 C28 -6 52 -4 54 12 C68 8 76 22 66 30 H4 C-4 30 -8 26 0 22Z"
    def cu(x,y,sc,front="#f3f8fb",back="#b9cfde",ol=".35"):
        return (f'<path transform="translate({x+sc*3:.0f},{y+sc*3:.0f}) scale({sc:.2f})" d="{CP}" fill="{back}"/>'
                f'<path transform="translate({x:.0f},{y:.0f}) scale({sc:.2f})" d="{CP}" fill="{front}" stroke="#17222c" stroke-opacity="{ol}" stroke-width="{2/sc:.2f}"/>'
                f'<path transform="translate({x+sc*10:.0f},{y+sc*2:.0f}) scale({sc*.45:.2f})" d="{CP}" fill="#ffffff" opacity=".7"/>')
    rows=[]
    for gi,cls in enumerate(["cd2","cd"]):
        s.append(f'<g class="{cls}">')
        for y in range(-60+gi*55,930,110):
            for x in range(-120+gi*130,860,260):
                sc=random.uniform(3.2,5.2)
                tone=random.choice([("#e9f1f6","#aec6d7"),("#f3f8fb","#b9cfde"),("#dde9f1","#a3bccf")])
                s.append(cu(x+random.randint(-40,40),y+random.randint(-20,20),sc,*tone))
        s.append('</g>')
    s.append('<g class="cd">')
    for y in range(-80,960,95):
        sc=random.uniform(4.2,5.6)
        s.append(cu(700+random.randint(-20,50),y,sc,"#f7fbfd","#a9c2d4",".5"))
    s.append('</g>')
    for k in range(5):
        bx=random.randint(120,700); by=random.randint(60,460)
        s.append(f'<path d="M{bx-12},{by} q6,-8 12,0 q6,-8 12,0" fill="none" stroke="#17222c" stroke-width="2" opacity=".55"/>')
    return '<svg viewBox="0 0 1006 900" preserveAspectRatio="none" aria-hidden="true">'+"".join(s)+'</svg>'
rep('<div id="curtain" class="closed"><div class="half l"></div><div class="half r"></div><div class="valance"></div></div>',
    '<div id="curtain" class="closed"><div class="half l">'+cloud_bank(3)+'</div><div class="half r">'+cloud_bank(8)+'</div><div class="valance"></div></div>')

# 6d. фоновый слой: звёзды, облака, силуэт крепости, деревья, птицы
def bg_art():
    random.seed(11); s=[]
    for k in range(70):
        s.append(f'<circle class="bgt" style="animation-delay:{random.uniform(-3,0):.1f}s" cx="{random.randint(0,1600)}" cy="{random.randint(0,330)}" r="{random.choice([.7,.9,1.2,1.6])}" fill="#d6e8f4" opacity=".6"/>')
    def cl(x,y,s_,op): return f'<path transform="translate({x},{y}) scale({s_})" d="M0 22 C-6 4 14 -2 22 8 C28 -6 52 -4 54 12 C68 8 76 22 66 30 H4 C-4 30 -8 26 0 22Z" fill="#a9cbe2" opacity="{op}"/>'
    s.append('<g class="bgc">'+cl(120,110,4.2,.07)+cl(980,60,3.4,.06)+cl(560,250,2.6,.05)+'</g>')
    s.append('<g class="bgc2">'+cl(1250,180,3.8,.06)+cl(300,300,2.2,.05)+'</g>')
    s.append('<path d="M0,820 C200,780 380,800 560,790 C760,778 960,805 1160,792 C1340,780 1480,800 1600,790 V900 H0Z" fill="#111b22"/>')
    st='fill="#15212a" stroke="#5a86a6" stroke-opacity=".35" stroke-width="1.3"'
    s.append(f'<rect x="230" y="812" width="1140" height="90" {st}/>')
    for x in range(230,1370,26): s.append(f'<rect x="{x}" y="800" width="14" height="13" {st}/>')
    for tx in (230,560,1040,1340):
        s.append(f'<rect x="{tx-24}" y="760" width="52" height="140" {st}/><path d="M{tx-30},760 L{tx+2},728 L{tx+34},760Z" {st}/>')
        s.append(f'<rect class="bgl" style="animation-delay:-{tx%7}s" x="{tx-4}" y="784" width="10" height="14" fill="#f2df86" opacity=".45"/>')
    s.append(f'<rect x="760" y="700" width="90" height="200" {st}/><path d="M760,700 Q805,640 850,700Z" {st}/><path d="M805,600 V650 M790,616 H820" stroke="#5a86a6" stroke-opacity=".5" stroke-width="3"/>')
    for i in range(3): s.append(f'<path class="bgl" style="animation-delay:-{i}s" d="M{776+i*24},760 v-18 q6,-9 12,0 v18z" fill="#f2df86" opacity=".4"/>')
    for (x,y,r) in ((70,760,70),(150,800,50),(1520,750,80),(1440,800,50)):
        for k in range(18):
            a=random.uniform(0,6.28); d=r*random.random()**.5
            s.append(f'<ellipse cx="{x+d*math.cos(a):.0f}" cy="{y+d*.7*math.sin(a):.0f}" rx="{random.randint(6,12)}" ry="{random.randint(3,6)}" fill="#8db63e" opacity=".16"/>')
    for k,(y,d) in enumerate(((150,0),(190,-15),(120,-30))):
        s.append(f'<g class="bgf" style="animation-delay:{d}s"><path transform="translate(0,{y})" d="M-14 0Q-7 -10 0 0Q7 -10 14 0" fill="none" stroke="#9fc3dc" stroke-opacity=".35" stroke-width="2"/></g>')
    return '<div id="bgArt" aria-hidden="true"><svg viewBox="0 0 1600 900" preserveAspectRatio="xMidYMid slice">'+"".join(s)+'</svg></div>'
rep('<div id="spot"></div>', '<div id="spot"></div>\n  '+bg_art())

# 6e. метель вместо золотой пыли
rep('const motes=Array.from({length:70},()=>({x:Math.random()*1600,y:Math.random()*900,r:.6+Math.random()*2.2,vy:-(.08+Math.random()*.3),vx:(Math.random()-.5)*.15,p:Math.random()*6.28}));',
    'const motes=Array.from({length:130},()=>({x:Math.random()*1600,y:Math.random()*900,r:.5+Math.random()*2.6,vy:.25+Math.random()*.8,vx:.15+Math.random()*.35,p:Math.random()*6.28}));')
a=t.index("for(const m of motes){"); b=t.index("cx.fill()}",a)+len("cx.fill()}")
t=t[:a]+'for(const m of motes){m.y+=m.vy;m.x+=m.vx+Math.sin(m.p)*.35;m.p+=.015;if(m.y>910){m.y=-10;m.x=Math.random()*1700-100}if(m.x>1610)m.x=-10;const a=.22+.18*Math.sin(m.p*1.3);cx.fillStyle=`rgba(235,245,255,${a})`;cx.beginPath();cx.arc(m.x,m.y,m.r,0,6.28);cx.fill();if(m.r>2.5){cx.strokeStyle=`rgba(235,245,255,${a*.8})`;cx.lineWidth=.8;cx.beginPath();for(let k=0;k<3;k++){const an=m.p+k*1.047,L=m.r*2.3;cx.moveTo(m.x-Math.cos(an)*L,m.y-Math.sin(an)*L);cx.lineTo(m.x+Math.cos(an)*L,m.y+Math.sin(an)*L)}cx.stroke()}}'+t[b:]
rep('rgba(255,200,110,${s.life})', 'rgba(201,226,122,${s.life})')

# 6f. контур для кота (светлая обводка + тушь) — общий фильтр
OUTL='<filter id="inkOutline" x="-20%" y="-20%" width="140%" height="140%"><feMorphology in="SourceAlpha" operator="dilate" radius="2.5" result="d1"/><feFlood flood-color="#f6fafc"/><feComposite in2="d1" operator="in" result="light"/><feMorphology in="SourceAlpha" operator="dilate" radius="5" result="d2"/><feFlood flood-color="#17222c"/><feComposite in2="d2" operator="in" result="ink"/><feMerge><feMergeNode in="ink"/><feMergeNode in="light"/><feMergeNode in="SourceGraphic"/></feMerge></filter>'
i=t.index("</defs>"); t=t[:i]+OUTL+t[i:]
rep('$("catScene").innerHTML=`<svg viewBox="0 0 300 420">${catSVG(0,0,1)}</svg>`;', '$("catScene").innerHTML=`<svg viewBox="0 0 300 420" style="overflow:visible"><g filter="url(#inkOutline)">${catSVG(0,0,1)}</g></svg>`;')

# 6g. правила, панель ходов, модуль ходов
RULES = "<ol>\n" + "".join("        <li>" + r + "</li>\n" for r in C["rules"]) + "      </ol>"
a=t.index('<div class="paper" id="rulesBox"'); s=t.index("<ol>",a); e=t.index("</ol>",s)+5
t=t[:s]+RULES+t[e:]
rep('<div class="label">ФИНАЛЬНЫЙ ВОПРОС</div>', '<div class="label turnbox" id="turnBox"></div>')
rep('Два вопроса в одном. Оценку получает только команда, ответившая на вопрос.', 'Два вопроса в одном. Оценку получает только команда, ответившая на вопрос. Затем — задания на «+» для остальных команд.')
TURNS = open(E + "turns.js", encoding="utf-8").read()
FEAT = open(E + "features.js", encoding="utf-8").read()
PRON = json.load(open(PRONF, encoding="utf-8")).get("replace", {}) if os.path.exists(PRONF) else {}
REMOTE = "const PRON=" + json.dumps(PRON, ensure_ascii=False) + ";\n" + open(E + "remote.js", encoding="utf-8").read()
i = t.rindex("</script>"); t = t[:i] + TURNS + FEAT + REMOTE + t[i:]
VEN = ROOT + "tools/node_modules/"
if not os.path.isdir(VEN): sys.exit("Нет библиотек: выполните  cd svoyaigra/tools && npm install")
def lib(p): return open(p, encoding="utf-8").read().replace("</script", "<\\/script")
GAME = {k: C[k] for k in ("id", "title", "file", "site", "repo", "adminPub", "adminSalt")}
GAMEJS = "const GAME=" + json.dumps(GAME, ensure_ascii=False) + ";\n"
LIBS = {"MQTT": lib(VEN + "mqtt/dist/mqtt.min.js"), "NACL": lib(VEN + "tweetnacl/nacl-fast.min.js"), "QR": lib(VEN + "qrcode-generator/qrcode.js"), "KDNET": GAMEJS + lib(E + "kdnet.js")}
rep("const VOICE={};\n</script>", "const VOICE={};\n</script>\n<script>\n/* второй голос (Дмитрий) */\nconst VOICE2={};\n</script>")
rep("const VOICE2={};\n</script>", "const VOICE2={};\n</script>\n" + "".join("<script>\n" + LIBS[k] + "\n</script>\n" for k in ("MQTT", "NACL", "QR", "KDNET")))
PULT = open(E + "pult_src.html", encoding="utf-8").read().replace("{{TITLE}}", C["title"])
for k in ("MQTT", "NACL", "KDNET"): PULT = PULT.replace("{{" + k + "}}", LIBS[k])
PULT = PULT.replace("{{PULT}}", lib(E + "pult.js"))
open(OUT + "pult.html", "w", encoding="utf-8").write(PULT)

# 7. CSS-анимации
rep("</style>", extra + "</style>")

if not t.lstrip().startswith("<meta charset"): t = '<meta charset="utf-8">\n' + t
open(OUT + "game.html", "w", encoding="utf-8").write(t)
print("ok", OUT + "game.html", len(t))
