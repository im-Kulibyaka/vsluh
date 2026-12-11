#!/usr/bin/env python3
# Генерация стилизованного QR на krisa touch.
# Источник правды: этот скрипт. Пишет irbis/touch/qr.png и копию в ресурсы приложения.
# Точки-модули, фирменные «глаза»-искатели, скруглённая карточка и мышь-маскот по центру.
# Коррекция ошибок H (30%) — центр с логотипом не ломает читаемость.
import os
import segno
from PIL import Image, ImageDraw

URL = "https://im-kulibyaka.github.io/vsluh/irbis/touch/"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "irbis/touch/qr.png")
OUT_APP = os.path.join(ROOT, "android/app/src/main/res/drawable-nodpi/krisa_touch_qr.png")
RAT = os.path.join(ROOT, "android/app/src/main/res/drawable-nodpi/rat.png")

# палитра krisa37
BG = (255, 255, 255, 255)
DATA = (42, 35, 66, 255)       # #2A2342 глубокий фиолетово-угольный
FINDER = (106, 75, 224, 255)   # #6A4BE0 фирменный фиолетовый
BADGE = (106, 75, 224, 255)

M = 22          # размер модуля, px
BORDER = 4      # «тихая зона» в модулях
RADIUS = 56     # скругление карточки, px

qr = segno.make(URL, error="h")
matrix = [bytearray(row) for row in qr.matrix]
n = len(matrix)
size = (n + 2 * BORDER) * M

img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
# белая скруглённая карточка-подложка
d.rounded_rectangle([0, 0, size - 1, size - 1], radius=RADIUS, fill=BG)


def px(c):  # координата модуля -> пиксель
    return (BORDER + c) * M


def in_finder(r, c):
    # три «искателя» 7x7 в углах
    return ((r < 7 and c < 7) or (r < 7 and c >= n - 7) or (r >= n - 7 and c < 7))


# данные — скруглённые квадраты (надёжно сканируются, но не «голый» QR)
for r in range(n):
    for c in range(n):
        if not matrix[r][c] or in_finder(r, c):
            continue
        x, y = px(c), px(r)
        d.rounded_rectangle([x, y, x + M, y + M], radius=M * 0.3, fill=DATA)


def finder(r0, c0):
    # «искатели» лишь слегка скруглены — сильное скругление ломает распознавание
    x, y = px(c0), px(r0)
    o = M * 7
    rr = M * 0.5
    d.rounded_rectangle([x, y, x + o, y + o], radius=rr, fill=FINDER)
    d.rounded_rectangle([x + M, y + M, x + o - M, y + o - M], radius=rr * 0.6, fill=BG)
    d.rounded_rectangle([x + 2 * M, y + 2 * M, x + 5 * M, y + 5 * M], radius=rr * 0.45, fill=FINDER)


finder(0, 0)
finder(0, n - 7)
finder(n - 7, 0)

# бейдж с маскотом по центру
badge = int(size * 0.26)
bx = (size - badge) // 2
by = (size - badge) // 2
# белый ореол + фиолетовый круг
halo = int(badge * 0.08)
d.ellipse([bx - halo, by - halo, bx + badge + halo, by + badge + halo], fill=BG)
d.ellipse([bx, by, bx + badge, by + badge], fill=BADGE)
# мышь (белая на прозрачном) вписать в круг
rat = Image.open(RAT).convert("RGBA")
rw = int(badge * 0.72)
rh = int(rw * rat.height / rat.width)
rat = rat.resize((rw, rh), Image.LANCZOS)
img.alpha_composite(rat, (bx + (badge - rw) // 2, by + (badge - rh) // 2))

img.save(OUT)
img.save(OUT_APP)
print("OK ->", OUT, img.size)
print("OK ->", OUT_APP)
