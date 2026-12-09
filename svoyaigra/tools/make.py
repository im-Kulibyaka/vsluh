#!/usr/bin/env python3
"""Полный цикл игры: сборка → озвучка двумя голосами → офлайн-файл → страница скачивания → dist/ → проверки → скриншоты.

  python3 tools/make.py games/<id>              всё, включая проверки и скриншоты
  python3 tools/make.py games/<id> --fast       без озвучки (для быстрой проверки вёрстки)
  python3 tools/make.py games/<id> --no-test    без проверок и скриншотов
  python3 tools/make.py games/<id> --draft      черновик: ошибки check_game.js (системы шаблона, свой вид) не останавливают сборку

Результат: games/<id>/dist/ — содержимое папки <id>/ на сайте (index.html, <file>.html, .zip, skachat.html, pult.html, qr.png, qr.svg, media/).
"""
import os, sys, json, shutil, subprocess, zipfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/"
T = ROOT + "tools/"
G = os.path.abspath(sys.argv[1]) + "/"
args = sys.argv[2:]
C = json.load(open(G + "config.json", encoding="utf-8"))
B, DIST = G + "build/", G + "dist/"
def run(*cmd, **kw):
    print("→", " ".join(str(c) for c in cmd)); r = subprocess.run([str(c) for c in cmd], **kw)
    if r.returncode: sys.exit(f"Ошибка на шаге: {cmd[1] if len(cmd) > 1 else cmd[0]}")
run("python3", T + "build.py", G)
game = B + "game.html"
# все системы шаблона на месте, вид (стиль и иллюстрации) свой, а не эталонный
chk = subprocess.run(["node", T + "check_game.js", G] + (["--allow-reference"] if "--allow-reference" in args else []))
if chk.returncode and "--draft" not in args: sys.exit("Игра не соответствует шаблону — см. ✗ выше (для черновика: --draft)")
if "--fast" not in args:
    pron = ["--pron", G + "pron.json"] if os.path.exists(G + "pron.json") else []
    run("python3", T + "voice.py", game, *pron, "--br", "32k")
    if "dmitri" in C.get("voices", []):
        run("python3", T + "voice.py", game, *pron, "--br", "32k", "--model", "ru_RU-dmitri-medium.onnx", "--var", "VOICE2")
run("python3", T + "mkoffline.py", game, B + C["file"] + ".html")
shutil.rmtree(DIST, ignore_errors=True); os.makedirs(DIST)
shutil.copy(B + C["file"] + ".html", DIST + "index.html"); shutil.copy(B + C["file"] + ".html", DIST + C["file"] + ".html")
shutil.copy(B + "pult.html", DIST + "pult.html")
with zipfile.ZipFile(DIST + C["file"] + ".zip", "w", zipfile.ZIP_DEFLATED) as z: z.write(DIST + C["file"] + ".html", C["file"] + ".html")
sk = open(ROOT + "engine/skachat.template.html", encoding="utf-8").read()
for k, v in {"{{TITLE}}": "Своя игра «" + C["title"] + "»", "{{TITLE_UPPER}}": C["title"].upper(), "{{GRADE}}": C.get("grade", ""), "{{FILE}}": C["file"] + ".html", "{{ZIP}}": C["file"] + ".zip"}.items(): sk = sk.replace(k, v)
open(DIST + "skachat.html", "w", encoding="utf-8").write(sk)
if os.path.isdir(G + "media"): shutil.copytree(G + "media", DIST + "media")
run("node", T + "qr_card.js", G, DIST)  # QR на игру: dist/qr.png (карточка для печати) и qr.svg
size = os.path.getsize(DIST + "index.html") / 1048576
print(f"dist готов: {DIST}  (игра {size:.1f} МБ{' — больше 16 МБ, Artifact не примет' if size > 16 else ''})")
if "--no-test" not in args:
    run("node", T + "smoke.js", DIST + "index.html", B + "smoke")
    run("node", T + "test_game.js", game)
    run("node", T + "test_pult.js", game, B + "pult.html")
    run("node", T + "shots_all.js", game, B + "pult.html", B + "shots")
    print("\nСКРИНШОТЫ:", B + "shots/  — откройте sheet_*.png и каждый снимок, проверьте по чек-листу SKILL.md (раздел «Проверка глазами»).")
