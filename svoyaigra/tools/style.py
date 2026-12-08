#!/usr/bin/env python3
"""Смена стиля игры одной командой (пишет поле "style" в games/<id>/config.json).

  python3 tools/style.py --list                                   все готовые стили и параметры
  python3 tools/style.py games/<id>                               текущий стиль игры
  python3 tools/style.py games/<id> --preset forest               взять готовый стиль (правки сбрасываются)
  python3 tools/style.py games/<id> --set palette.primary=#7a3cff particles=stars background=custom fonts.display="Russo One"
  python3 tools/style.py games/<id> --unset palette.primary       убрать правку
  python3 tools/style.py games/<id> --from-image ref.png          палитра по картинке-референсу (основные цвета)

Ключи --set: palette.{bg,paper,ink,text,muted,primary,gold}, fonts.{display,body,ui},
transition (clouds|curtain|fade), particles (snow|leaves|stars|dust|none),
background (fortress|sky|forest|city|custom|none), titleBig, css (файл в папке игры), backgroundFile.
После смены: python3 tools/make.py games/<id> --fast и просмотр скриншотов.
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import style_lib as SL

args = sys.argv[1:]
if not args or args[0] in ("-h", "--help"): sys.exit(__doc__)
if args[0] == "--list":
    for n in SL.list_styles():
        st = json.load(open(SL.STY + n + ".json", encoding="utf-8"))
        f = dict(SL.DEFAULT_FONTS); f.update(st.get("fonts", {}))
        print(f"{n:10} {st.get('title','')}: {st.get('about','')}\n{'':10} переход {st.get('transition')}, частицы {st.get('particles')}, фон {st.get('background')}, шрифты {', '.join(dict.fromkeys(f.values()))}")
    print("\nШрифты с кириллицей, которые знает сборка:", ", ".join(SL.FONT_DB))
    sys.exit()

G = os.path.abspath(args.pop(0)) + "/"; CP = G + "config.json"
C = json.load(open(CP, encoding="utf-8"))
s = C.get("style", "ink-sky"); s = {"preset": s} if isinstance(s, str) else dict(s)

def setk(d, key, val):
    ks = key.split(".");
    for k in ks[:-1]: d = d.setdefault(k, {})
    if val is None: d.pop(ks[-1], None)
    else: d[ks[-1]] = val

def dominant(path, n=14):
    """Цвета картинки с долями: квантование (нужен Pillow)."""
    from PIL import Image
    im = Image.open(path).convert("RGB"); im.thumbnail((240, 240))
    q = im.quantize(colors=n, method=Image.Quantize.MEDIANCUT); pal = q.getpalette()[:n * 3]; tot = im.size[0] * im.size[1]
    return [(SL.to_hex(tuple(pal[i * 3 + k] / 255 for k in range(3))), c / tot) for c, i in sorted(q.getcolors(), reverse=True)]

def palette_from_image(path):
    cols = dominant(path); L = lambda c: SL.hls(c)[1]; S = lambda c: SL.hls(c)[2]
    darks = [c for c, f in cols if L(c) < .3]; lights = [c for c, f in cols if L(c) > .75]
    dark = max(darks, key=lambda c: dict(cols)[c]) if darks else SL.mix(cols[0][0], "#000000", .7)
    light = max(lights, key=lambda c: dict(cols)[c]) if lights else "#f2efe6"
    # акценты: насыщенные цвета средней светлоты; доля в картинке учитывается слабо, чтобы мелкий яркий акцент не терялся
    acc = sorted([(c, S(c) * (1 - abs(L(c) - .55) * 1.6) * (f ** .25)) for c, f in cols if .3 <= L(c) <= .8 and S(c) > .25], key=lambda x: -x[1])
    picked = []
    for c, _ in acc:
        if all(abs(SL.hls(c)[0] - SL.hls(p)[0]) > .06 for p in picked): picked.append(c)
    pal = {"bg": SL.mix(dark, "#000000", .45), "text": SL.mix(light, "#ffffff", .6), "paper": SL.mix(light, "#ffffff", .25),
           "muted": SL.mix(light, dark, .32), "ink": SL.mix(dark, "#000000", .3)}
    if picked: pal["primary"] = picked[0]
    if len(picked) > 1: pal["gold"] = picked[1]
    print("цвета картинки:", " ".join(f"{c}({f:.0%})" for c, f in cols[:10]))
    print("акценты:", " ".join(picked[:4]) or "—")
    return pal

changed = False
while args:
    a = args.pop(0)
    if a == "--preset":
        name = args.pop(0)
        if name not in SL.list_styles(): sys.exit("Нет стиля «" + name + "». Есть: " + ", ".join(SL.list_styles()))
        s = {"preset": name}; changed = True
    elif a == "--set":
        while args and not args[0].startswith("--"):
            k, v = args.pop(0).split("=", 1); setk(s, k, v); changed = True
    elif a == "--unset":
        while args and not args[0].startswith("--"):
            setk(s, args.pop(0), None); changed = True
    elif a == "--from-image":
        s.setdefault("palette", {}).update(palette_from_image(args.pop(0))); changed = True
    else:
        sys.exit("Непонятный параметр: " + a + "\n" + __doc__)

if changed:
    C["style"] = s["preset"] if list(s) == ["preset"] else s
    json.dump(C, open(CP, "w", encoding="utf-8"), ensure_ascii=False, indent=2); open(CP, "a").write("\n")
st = SL.load_style(G, C); T = SL.tokens(st)
print("стиль:", json.dumps(C.get("style", "ink-sky"), ensure_ascii=False))
print(f"  переход {st.get('transition')}, частицы {st.get('particles')}, фон {st.get('background')}, шрифты {', '.join(dict.fromkeys(st['fonts'].values()))}")
print("  цвета:", ", ".join(f"{k} {v}" for k, v in T.items()))
print("  CSS:", ", ".join(os.path.relpath(f, SL.ROOT) for f in st["css_files"]) or "—")
