#!/usr/bin/env python3
"""Собирает art.js и style.css игры «География» из исходников.

  python3 games/geografiya/src/pack.py        затем: python3 tools/make.py games/geografiya

src/art.src.js   — картинки, волны, глобусы, подключение к шаблону     → art.js
src/style.src.css, fonts.css, paper.jpg — оформление, шрифты, бумага   → style.css
src/img/*.jpg    — пейзажи (нарисованы кодом), t-*.jpg — значки тем; glyphs.json — контуры букв, land.json — очертания материков
"""
import base64, json, os, re
S = os.path.dirname(os.path.abspath(__file__)) + "/"; G = os.path.dirname(S[:-1]) + "/"
rd = lambda p: open(S + p, encoding="utf-8").read()
b64 = lambda p: base64.b64encode(open(S + p, "rb").read()).decode()
img = {f[:-4]: b64("img/" + f) for f in sorted(os.listdir(S + "img")) if f.endswith(".jpg")}
art = rd("art.src.js").replace("{{IMG}}", json.dumps(img, separators=(",", ":"))).replace("{{GLYPHS}}", rd("glyphs.json")).replace("{{LAND}}", rd("land.json")).replace("{{CONTOURS}}", rd("contours.svgfrag"))
assert "{{" not in re.sub(r'"[A-Za-z0-9+/=]{200,}"', "", art)
open(G + "art.js", "w", encoding="utf-8").write("/* СОБРАНО src/pack.py — правьте src/art.src.js */\n" + art)
def touch(m):  # подсветка при наведении — только там, где есть мышь; правила «обычное и :hover одинаково» остаются для всех
    return "@media(hover:hover){" + m[0] + "}" if all(":hover" in p for p in m[1].split(",")) else m[0]
css = re.sub(r"([^{}\n]*:hover[^{}\n]*)\{[^{}]*\}", touch, rd("style.src.css"))
css = rd("fonts.css") + "\n:root{--paper:url(data:image/jpeg;base64," + b64("paper.jpg") + ")}\n" + css
open(G + "style.css", "w", encoding="utf-8").write("/* СОБРАНО src/pack.py — правьте src/style.src.css */\n" + css)
print("art.js", len(art) // 1024, "КБ; style.css", len(css) // 1024, "КБ; картинок", len(img))
