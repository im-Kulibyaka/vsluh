"""Стили шаблона svoyaigra: палитра, шрифты, фон-сцена, переход, частицы, пульт.

Стиль игры задаётся в config.json:
  "style": "ink-sky"                                   — готовый стиль из engine/styles/
  "style": {"preset": "forest", "palette": {"primary": "#7a3cff"}, "particles": "stars",
            "background": "custom", "css": "style.css"} — готовый стиль с правками
Свои файлы ищутся в папке игры: style.css (доп. CSS), background.svg (фон 1600×900 для "background": "custom").
"""
import colorsys, json, math, os, random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/"
STY = ROOT + "engine/styles/"

# --- шрифты: какие начертания есть у семейств с кириллицей (Google Fonts и @fontsource) ---
FONT_DB = {
    "Prata": ([400], []), "Cormorant Garamond": ([400, 500, 600, 700], [400, 500]), "Montserrat": ([400, 500, 600, 700], []),
    "Playfair Display": ([400, 500, 600, 700], [400, 500]), "Lora": ([400, 500, 600, 700], [400, 500]), "PT Serif": ([400, 700], [400]),
    "PT Sans": ([400, 700], [400]), "Unbounded": ([400, 500, 600, 700], []), "Oswald": ([400, 500, 600, 700], []),
    "Comfortaa": ([400, 500, 600, 700], []), "Exo 2": ([400, 500, 600, 700], [400]), "Rubik": ([400, 500, 600, 700], [400]),
    "Russo One": ([400], []), "Philosopher": ([400, 700], [400]), "Old Standard TT": ([400, 700], [400]), "Ruslan Display": ([400], []),
    "Neucha": ([400], []), "Marck Script": ([400], []), "Nunito": ([400, 500, 600, 700], [400]), "Literata": ([400, 500, 600, 700], [400, 500]),
}
DEFAULT_FONTS = {"display": "Prata", "body": "Cormorant Garamond", "ui": "Montserrat"}

def font_info(fam):
    w, i = FONT_DB.get(fam, ([400], []))
    return {"family": fam, "slug": fam.lower().replace(" ", "-"), "w": w, "i": i, "known": fam in FONT_DB}

def google_fonts_url(fams):
    parts = []
    for f in fams:
        w, i = font_info(f)["w"], font_info(f)["i"]
        name = f.replace(" ", "+")
        if i:
            axis = ";".join([f"0,{x}" for x in w] + [f"1,{x}" for x in i]); parts.append(f"family={name}:ital,wght@{axis}")
        elif len(w) > 1:
            parts.append(f"family={name}:wght@{';'.join(map(str, w))}")
        else:
            parts.append(f"family={name}")
    return "https://fonts.googleapis.com/css2?" + "&".join(parts) + "&display=swap&subset=cyrillic"

# --- цвета ---
def hx(c): c = c.lstrip("#"); return tuple(int(c[i:i + 2], 16) / 255 for i in (0, 2, 4))
def to_hex(rgb): return "#" + "".join(f"{max(0, min(255, round(x * 255))):02x}" for x in rgb)
def hls(c): r, g, b = hx(c); return colorsys.rgb_to_hls(r, g, b)
def shift(base_orig, orig, token):
    """Перенести оттенок orig из семейства base_orig на цвет token, сохранив относительную светлоту и насыщенность."""
    hb, lb, sb = hls(base_orig); ho, lo, so = hls(orig); ht, lt, st = hls(token)
    s = st * (so / sb if sb > .02 else 1); l = lt + (lo - lb)
    return to_hex(colorsys.hls_to_rgb(ht, max(.02, min(.97, l)), max(0, min(1, s))))
def mix(a, b, t): A, B = hx(a), hx(b); return to_hex(tuple(x + (y - x) * t for x, y in zip(A, B)))
def rgb_str(c): r, g, b = hx(c); return f"rgba({round(r * 255)},{round(g * 255)},{round(b * 255)}"

# семейства исходной палитры шаблона (театр: бордо и охра) → токены палитры
FAMILIES = {
    "bg": ("#14110e", ["#14110e", "#1d1915", "#2a221c", "#3a2e26", "#2c241e", "#1b1713", "#2a1a14", "#1e1713", "#4d3e32"]),
    "paper": ("#dccbad", ["#dccbad", "#c9b593", "#e6d7bb", "#efe3cb"]),
    "ink": ("#2b211a", ["#2b211a", "#17120f", "#5d4b3b", "#5a3a1a"]),
    "text": ("#ebdfc8", ["#ebdfc8"]), "muted": ("#a8987d", ["#a8987d"]),
    "primary": ("#a3281e", ["#a3281e", "#c63a2b", "#7b1d16", "#6e1912", "#4d0f0b", "#8e2219", "#5e140e", "#b8321f", "#f08a72", "#e8a090"]),
    "gold": ("#c18b37", ["#c18b37", "#e3b35e", "#f3d18b", "#8a5d1e", "#6b4716", "#d9a24a", "#fbe7b0", "#3b2a14", "#6a4a1c"]),
}
def palette_map(P):
    m = {}
    for tok, (base, members) in FAMILIES.items():
        if tok in P:
            for o in members: m[o] = shift(base, o, P[tok])
    g = lambda k, d: m.get(k, d)
    m.update({"rgba(193,139,55": rgb_str(g("#c18b37", "#c18b37")), "rgba(227,179,94": rgb_str(g("#e3b35e", "#e3b35e")),
              "rgba(198,58,43": rgb_str(g("#c63a2b", "#c63a2b")), "rgba(58,46,38": rgb_str(g("#3a2e26", "#3a2e26")),
              "rgba(29,25,21": rgb_str(g("#1d1915", "#1d1915"))})
    if "gold" in P:
        m["rgba(255,214,150"] = rgb_str(mix(P["gold"], "#ffffff", .65)); m["rgba(255,240,210"] = rgb_str(mix(P["gold"], "#ffffff", .85))
    return m

# слои движка (extra.css, turns.js) нарисованы в цветах эталона «Тушь и небо» — перекрашиваем их в палитру стиля
INK_FAMILIES = {
    "bg": ("#0e1418", ["#0b1218", "#0c141a", "#132430", "#1d3a50", "#0e1418", "#3b4a57", "#17222c", "#0e1418", "#05090c", "#141c22"]),
    "primary": ("#2f6f98", ["#2f6f98", "#1d4a68", "#5a86a6", "#9fc3dc", "#6fb4e6", "#9fd0ef", "#d6e8f4"]),
    "gold": ("#9cc04a", ["#c9e47c", "#c9e27a", "#9cc04a", "#8db63e"]),
    "text": ("#e6eef3", ["#e6eef3", "#eef3f5"]), "muted": ("#9fb1bd", ["#9fb1bd"]),
}
def recolor_engine(text, T):
    import re as _re
    m = {}
    for tok, (base, members) in INK_FAMILIES.items():
        for o in members: m[o] = shift(base, o, T[tok])
    def hexrep(x):
        c = x.group(0).lower(); return m.get(c, x.group(0))
    def rgbarep(x):
        c = "#%02x%02x%02x" % tuple(int(v) for v in x.group(1, 2, 3))
        if c not in m: return x.group(0)
        r, g, b = (round(v * 255) for v in hx(m[c])); return f"rgba({r},{g},{b}"
    text = _re.sub(r"#[0-9a-fA-F]{6}\b", hexrep, text)
    return _re.sub(r"rgba\((\d+),(\d+),(\d+)", rgbarep, text)

# --- загрузка стиля ---
def load_style(G, C):
    s = C.get("style", "ink-sky")
    over = {} if isinstance(s, str) else dict(s)
    name = s if isinstance(s, str) else over.pop("preset", "ink-sky")
    p = STY + name + ".json"
    if not os.path.exists(p): raise SystemExit(f"Нет стиля «{name}». Есть: " + ", ".join(list_styles()))
    st = json.load(open(p, encoding="utf-8"))
    pal_over = over.pop("palette", {})
    if pal_over:  # палитру поменяли — точная таблица цветов эталона и его цвет заголовка больше не подходят
        st.pop("colors", None); st.pop("titleBig", None)
    pal = dict(st.get("palette", {})); pal.update(pal_over)
    fonts = dict(DEFAULT_FONTS); fonts.update(st.get("fonts", {})); fonts.update(over.pop("fonts", {}))
    own_css = over.pop("css", None)
    st.update(over); st["palette"] = pal; st["fonts"] = fonts; st["name"] = name
    files = []
    if st.get("css") and not pal_over and os.path.exists(STY + st["css"]): files.append(STY + st["css"])
    if st.get("transition") in ("clouds", "fade"): files.append(STY + "transition-" + st["transition"] + ".css")
    own_css = own_css or ("style.css" if os.path.exists(G + "style.css") else None)
    if own_css:
        if not os.path.exists(G + own_css): raise SystemExit("Нет файла стиля " + G + own_css)
        files.append(G + own_css)
    st["css_files"] = files; st["own_stage"] = bool(files and files[0].startswith(STY) and st.get("css") and not pal_over)
    st["bgfile"] = G + st.get("backgroundFile", "background.svg")
    return st

def stage_css(st, T):
    """Свечение сцены и цвет крупной строки заголовка из палитры (если у стиля нет своего CSS)."""
    if not st["palette"]: return ""  # театр: сцена как в шаблоне
    p, g = rgb_str(T["primaryHi"]), rgb_str(T["gold"])
    top, bot = mix(T["bg"], T["primaryHi"], .12), mix(T["bg"], "#000000", .25)
    big = st.get("titleBig") or mix(T["primaryHi"], "#ffffff", .25)
    return (f"#stage{{background:radial-gradient(ellipse 70% 55% at 50% -5%,{p},.28),transparent 70%),"
            f"radial-gradient(ellipse 45% 35% at 90% 105%,{g},.12),transparent 70%),radial-gradient(ellipse 45% 35% at 8% 105%,{p},.12),transparent 70%),"
            f"radial-gradient(ellipse 120% 100% at 50% 50%,transparent 55%,rgba(0,0,0,.6) 100%),var(--noise),linear-gradient(180deg,{top} 0%,{T['bg']} 60%,{bot} 100%);"
            f"background-size:auto,auto,auto,auto,260px,auto}}\n#stage::before{{background:radial-gradient(ellipse 40% 35% at 50% 0%,{rgb_str(mix(T['primaryHi'], '#ffffff', .6))},.15),transparent 70%)}}\n"
            f"#intro h1 span.big{{--title-big:{big}}}\n:root{{--title-glow:{rgb_str(big)},.45)}}\n")

def list_styles():
    return sorted(f[:-5] for f in os.listdir(STY) if f.endswith(".json"))

def color_map(st):
    return st["colors"] if st.get("colors") else (palette_map(st["palette"]) if st["palette"] else {})

def tokens(st):
    """Итоговые цвета для фона, частиц и пульта (из палитры или из таблицы эталона)."""
    P = st["palette"]; m = color_map(st)
    t = {"bg": P.get("bg", m.get("#14110e", "#14110e")), "text": P.get("text", m.get("#ebdfc8", "#ebdfc8")), "muted": P.get("muted", m.get("#a8987d", "#a8987d")),
         "primary": m.get("#a3281e", P.get("primary", "#a3281e")), "primaryHi": m.get("#c63a2b", "#c63a2b"),
         "gold": m.get("#c18b37", P.get("gold", "#c18b37")), "goldHi": m.get("#e3b35e", "#e3b35e"), "paper": m.get("#dccbad", P.get("paper", "#dccbad"))}
    t["panel"] = mix(t["bg"], "#ffffff", .06)
    return t

# --- фон-сцены 1600×900 ---
def _stars(n, T, top=330, seed=11):
    random.seed(seed); return "".join(f'<circle class="bgt" style="animation-delay:{random.uniform(-3, 0):.1f}s" cx="{random.randint(0, 1600)}" cy="{random.randint(0, top)}" r="{random.choice([.7, .9, 1.2, 1.6])}" fill="{mix(T["text"], "#ffffff", .4)}" opacity=".6"/>' for _ in range(n))
def _cloud(x, y, s, col, op): return f'<path transform="translate({x},{y}) scale({s})" d="M0 22 C-6 4 14 -2 22 8 C28 -6 52 -4 54 12 C68 8 76 22 66 30 H4 C-4 30 -8 26 0 22Z" fill="{col}" opacity="{op}"/>'
def _clouds(T):
    c = mix(T["primaryHi"], "#ffffff", .5)
    return ('<g class="bgc">' + _cloud(120, 110, 4.2, c, .07) + _cloud(980, 60, 3.4, c, .06) + _cloud(560, 250, 2.6, c, .05) + '</g>'
            '<g class="bgc2">' + _cloud(1250, 180, 3.8, c, .06) + _cloud(300, 300, 2.2, c, .05) + '</g>')
def _birds(T):
    c = mix(T["primaryHi"], "#ffffff", .4)
    return "".join(f'<g class="bgf" style="animation-delay:{d}s"><path transform="translate(0,{y})" d="M-14 0Q-7 -10 0 0Q7 -10 14 0" fill="none" stroke="{c}" stroke-opacity=".35" stroke-width="2"/></g>' for y, d in ((150, 0), (190, -15), (120, -30)))
def _hill(T, y=800): return f'<path d="M0,{y + 20} C200,{y - 20} 380,{y} 560,{y - 10} C760,{y - 22} 960,{y + 5} 1160,{y - 8} C1340,{y - 20} 1480,{y} 1600,{y - 10} V900 H0Z" fill="{mix(T["bg"], "#000000", .15)}"/>'
def _foliage(T, spots):
    random.seed(5); s = ""
    for x, y, r in spots:
        for _ in range(18):
            a = random.uniform(0, 6.28); d = r * random.random() ** .5
            s += f'<ellipse cx="{x + d * math.cos(a):.0f}" cy="{y + d * .7 * math.sin(a):.0f}" rx="{random.randint(6, 12)}" ry="{random.randint(3, 6)}" fill="{T["gold"]}" opacity=".16"/>'
    return s
def bg_fortress(T):
    st = f'fill="{mix(T["bg"], "#ffffff", .04)}" stroke="{mix(T["primaryHi"], T["bg"], .25)}" stroke-opacity=".35" stroke-width="1.3"'
    s = [_stars(70, T), _clouds(T), _hill(T), f'<rect x="230" y="812" width="1140" height="90" {st}/>']
    s += [f'<rect x="{x}" y="800" width="14" height="13" {st}/>' for x in range(230, 1370, 26)]
    for tx in (230, 560, 1040, 1340):
        s.append(f'<rect x="{tx - 24}" y="760" width="52" height="140" {st}/><path d="M{tx - 30},760 L{tx + 2},728 L{tx + 34},760Z" {st}/>')
        s.append(f'<rect class="bgl" style="animation-delay:-{tx % 7}s" x="{tx - 4}" y="784" width="10" height="14" fill="#f2df86" opacity=".45"/>')
    s.append(f'<rect x="760" y="700" width="90" height="200" {st}/><path d="M760,700 Q805,640 850,700Z" {st}/><path d="M805,600 V650 M790,616 H820" stroke="{mix(T["primaryHi"], T["bg"], .25)}" stroke-opacity=".5" stroke-width="3"/>')
    s += [f'<path class="bgl" style="animation-delay:-{i}s" d="M{776 + i * 24},760 v-18 q6,-9 12,0 v18z" fill="#f2df86" opacity=".4"/>' for i in range(3)]
    s += [_foliage(T, ((70, 760, 70), (150, 800, 50), (1520, 750, 80), (1440, 800, 50))), _birds(T)]
    return "".join(s)
def bg_sky(T):
    neb = f'<ellipse cx="1100" cy="220" rx="520" ry="160" fill="{T["primaryHi"]}" opacity=".07"/><ellipse cx="380" cy="160" rx="420" ry="120" fill="{T["gold"]}" opacity=".05"/>'
    return neb + _stars(180, T, top=900, seed=3) + _clouds(T) + _hill(T, 840)
def bg_forest(T):
    random.seed(7); s = [_stars(50, T, top=260), _clouds(T)]
    for layer, (y0, h0, op) in enumerate(((800, 150, .55), (830, 105, .8))):
        col = mix(T["bg"], "#000000", .1 + .1 * layer)
        for x in range(-40, 1680, 46 if layer else 64):
            h = h0 + random.randint(-30, 40); w = h * .32
            s.append(f'<path d="M{x},{y0 - h} L{x + w:.0f},{y0} L{x - w:.0f},{y0}Z" fill="{col}" opacity="{op}"/>')
        s.append(f'<rect x="0" y="{y0 - 2}" width="1600" height="{902 - y0}" fill="{col}" opacity="{op}"/>')
    s.append(_foliage(T, ((120, 800, 60), (1480, 790, 70))))
    s.append(_birds(T))
    return "".join(s)
def bg_city(T):
    random.seed(9); s = [_stars(60, T, top=300), _clouds(T)]; x = -20
    for layer, (hmin, hmax, op) in enumerate(((80, 170, .45), (40, 110, .75))):
        col = mix(T["bg"], "#000000", .05 + .12 * layer); x = -20 - layer * 40
        while x < 1640:
            w = random.randint(50, 110); h = random.randint(hmin, hmax)
            s.append(f'<rect x="{x}" y="{900 - h}" width="{w}" height="{h}" fill="{col}" opacity="{op}"/>')
            if layer == 0 and random.random() < .3: s.append(f'<path d="M{x + w / 2:.0f},{900 - h - 26} V{900 - h}" stroke="{col}" stroke-width="3" opacity="{op}"/>')
            for wy in range(900 - h + 12, 890, 22):
                for wx in range(x + 8, x + w - 12, 18):
                    if random.random() < (.12 if layer else .18):
                        s.append(f'<rect class="bgl" style="animation-delay:-{random.randint(0, 6)}s" x="{wx}" y="{wy}" width="6" height="9" fill="#f2df86" opacity="{.22 if layer else .3}"/>')
            x += w + random.randint(2, 12)
    return "".join(s)
BACKGROUNDS = {"fortress": bg_fortress, "sky": bg_sky, "forest": bg_forest, "city": bg_city}
def background_html(st, T):
    kind = st.get("background", "none")
    if kind == "none": return ""
    if kind == "custom":
        if not os.path.exists(st["bgfile"]): raise SystemExit("background: custom — нет файла " + st["bgfile"])
        svg = open(st["bgfile"], encoding="utf-8").read()
        return '<div id="bgArt" aria-hidden="true">' + svg + '</div>'
    if kind not in BACKGROUNDS: raise SystemExit("Неизвестный фон: " + kind + ". Есть: none, custom, " + ", ".join(BACKGROUNDS))
    return '<div id="bgArt" aria-hidden="true"><svg viewBox="0 0 1600 900" preserveAspectRatio="xMidYMid slice">' + BACKGROUNDS[kind](T) + '</svg></div>'

# --- переход «облака» ---
def cloud_bank(seed):
    random.seed(seed); s = []
    CP = "M0 22 C-6 4 14 -2 22 8 C28 -6 52 -4 54 12 C68 8 76 22 66 30 H4 C-4 30 -8 26 0 22Z"
    def cu(x, y, sc, front="#f3f8fb", back="#b9cfde", ol=".35"):
        return (f'<path transform="translate({x + sc * 3:.0f},{y + sc * 3:.0f}) scale({sc:.2f})" d="{CP}" fill="{back}"/>'
                f'<path transform="translate({x:.0f},{y:.0f}) scale({sc:.2f})" d="{CP}" fill="{front}" stroke="#17222c" stroke-opacity="{ol}" stroke-width="{2 / sc:.2f}"/>'
                f'<path transform="translate({x + sc * 10:.0f},{y + sc * 2:.0f}) scale({sc * .45:.2f})" d="{CP}" fill="#ffffff" opacity=".7"/>')
    for gi, cls in enumerate(["cd2", "cd"]):
        s.append(f'<g class="{cls}">')
        for y in range(-60 + gi * 55, 930, 110):
            for x in range(-120 + gi * 130, 860, 260):
                sc = random.uniform(3.2, 5.2)
                tone = random.choice([("#e9f1f6", "#aec6d7"), ("#f3f8fb", "#b9cfde"), ("#dde9f1", "#a3bccf")])
                s.append(cu(x + random.randint(-40, 40), y + random.randint(-20, 20), sc, *tone))
        s.append('</g>')
    s.append('<g class="cd">')
    for y in range(-80, 960, 95):
        s.append(cu(700 + random.randint(-20, 50), y, random.uniform(4.2, 5.6), "#f7fbfd", "#a9c2d4", ".5"))
    s.append('</g>')
    for _ in range(5):
        bx = random.randint(120, 700); by = random.randint(60, 460)
        s.append(f'<path d="M{bx - 12},{by} q6,-8 12,0 q6,-8 12,0" fill="none" stroke="#17222c" stroke-width="2" opacity=".55"/>')
    return '<svg viewBox="0 0 1006 900" preserveAspectRatio="none" aria-hidden="true">' + "".join(s) + '</svg>'

# --- частицы на холсте (заменяют «пыль» шаблона) ---
def particles_js(kind, T):
    r, g, b = (round(x * 255) for x in hx(mix(T["text"], "#ffffff", .5)))
    G = tuple(round(x * 255) for x in hx(T["gold"]))
    if kind == "snow":
        init = "const motes=Array.from({length:130},()=>({x:Math.random()*1600,y:Math.random()*900,r:.5+Math.random()*2.6,vy:.25+Math.random()*.8,vx:.15+Math.random()*.35,p:Math.random()*6.28}));"
        draw = (f"for(const m of motes){{m.y+=m.vy;m.x+=m.vx+Math.sin(m.p)*.35;m.p+=.015;if(m.y>910){{m.y=-10;m.x=Math.random()*1700-100}}if(m.x>1610)m.x=-10;const a=.22+.18*Math.sin(m.p*1.3);"
                f"cx.fillStyle=`rgba({r},{g},{b},${{a}})`;cx.beginPath();cx.arc(m.x,m.y,m.r,0,6.28);cx.fill();if(m.r>2.5){{cx.strokeStyle=`rgba({r},{g},{b},${{a*.8}})`;cx.lineWidth=.8;cx.beginPath();"
                "for(let k=0;k<3;k++){const an=m.p+k*1.047,L=m.r*2.3;cx.moveTo(m.x-Math.cos(an)*L,m.y-Math.sin(an)*L);cx.lineTo(m.x+Math.cos(an)*L,m.y+Math.sin(an)*L)}cx.stroke()}}")
    elif kind == "leaves":
        init = "const motes=Array.from({length:38},()=>({x:Math.random()*1600,y:Math.random()*900,r:5+Math.random()*6,vy:.35+Math.random()*.6,vx:.2+Math.random()*.5,p:Math.random()*6.28,s:Math.random()*.04+.01}));"
        draw = (f"for(const m of motes){{m.y+=m.vy;m.x+=m.vx+Math.sin(m.p)*.9;m.p+=m.s;if(m.y>920){{m.y=-20;m.x=Math.random()*1700-100}}if(m.x>1620)m.x=-20;"
                f"cx.save();cx.translate(m.x,m.y);cx.rotate(m.p*2);cx.fillStyle=`rgba({G[0]},{G[1]},{G[2]},.45)`;cx.beginPath();cx.ellipse(0,0,m.r,m.r*.45,0,0,6.28);cx.fill();cx.restore()}}")
    elif kind == "stars":
        init = "const motes=Array.from({length:120},()=>({x:Math.random()*1600,y:Math.random()*900,r:.4+Math.random()*1.8,vy:-.03-Math.random()*.08,vx:.05,p:Math.random()*6.28}));"
        draw = (f"for(const m of motes){{m.y+=m.vy;m.x+=m.vx;m.p+=.03;if(m.y<-5){{m.y=905;m.x=Math.random()*1600}}if(m.x>1605)m.x=-5;const a=.15+.45*Math.abs(Math.sin(m.p));"
                f"cx.fillStyle=`rgba({r},{g},{b},${{a}})`;cx.beginPath();cx.arc(m.x,m.y,m.r,0,6.28);cx.fill()}}")
    elif kind == "none":
        init = "const motes=[];"; draw = "for(const m of motes){}"
    else:
        return None  # dust — как в шаблоне
    return init, draw

def pult_vars(T):
    return (f":root{{--ink:{T['bg']};--panel:{T['panel']};--line:{rgb_str(T['gold'])},.35);--lime:{T['goldHi']};--lime2:{T['gold']};"
            f"--sky:{mix(T['primaryHi'], '#ffffff', .3)};--sky2:{T['primary']};--text:{T['text']};--muted:{T['muted']}}}")
