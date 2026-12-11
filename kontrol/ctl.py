#!/usr/bin/env python3
"""Пульт Claude для приложения «Контроль» (kontrol/android).

Связь через ntfy: команды -> тема vsluh-k-<код>-c, ответы и снимки <- vsluh-k-<код>-u.

  ctl.py КОД hello [текст]           поздороваться, получить сведения об экране
  ctl.py КОД shot [--max 1000]       снимок выбранной области -> путь к JPG + список элементов
  ctl.py КОД tap X Y                 касание (координаты на снимке)
  ctl.py КОД long X Y [мс]           долгое нажатие
  ctl.py КОД swipe X1 Y1 X2 Y2 [мс]  свайп
  ctl.py КОД draw '[[[x,y],...],...]'      нарисовать пальцем (настоящие касания)
  ctl.py КОД ink  '[[[x,y],...]]' [#цвет]  нарисовать на прозрачном слое (только видно)
  ctl.py КОД clear                   стереть рисунки слоя
  ctl.py КОД press N                 нажать отмеченную пользователем кнопку №N
  ctl.py КОД click I                 нажать элемент [I] из последнего снимка
  ctl.py КОД text "строка" [--append]  ввести текст в поле в фокусе
  ctl.py КОД key back|home|recents|notifications
  ctl.py КОД say "текст"             сообщение в меню на телефоне
  ctl.py КОД do '{"a":"batch","cmds":[...]}'   любая команда JSON
  ctl.py КОД watch [--timeout 3000]  ждать сообщение пользователя из меню (для фонового ожидания)
  ctl.py КОД inbox                   новые сообщения пользователя без ожидания

После действий по умолчанию приходит новый снимок (--noshot — без снимка).
Сервер: переменная KONTROL_SERVER (по умолчанию https://ntfy.sh).
"""
import base64, json, os, subprocess, sys, time, uuid, zlib

SERVER = os.environ.get("KONTROL_SERVER", "https://ntfy.sh").rstrip("/")
OUT = os.environ.get("KONTROL_DIR", "/tmp/kontrol")
os.makedirs(OUT, exist_ok=True)


def topic(code):
    return "vsluh-k-" + code.replace("-", "").replace(" ", "").lower()


def curl(args, data=None):
    cmd = ["curl", "-sS", "-m", "40"] + args
    r = subprocess.run(cmd, input=data, capture_output=True)
    if r.returncode != 0:
        raise SystemExit("curl: " + r.stderr.decode(errors="replace"))
    return r.stdout


def publish(code, obj):
    curl(["-X", "POST", "--data-binary", "@-", f"{SERVER}/{topic(code)}-c"], json.dumps(obj, ensure_ascii=False).encode())


def poll(code, since):
    raw = curl([f"{SERVER}/{topic(code)}-u/json?poll=1&since={since}"]).decode()
    out = []
    for line in raw.splitlines():
        try:
            ev = json.loads(line)
        except ValueError:
            continue
        if ev.get("event") != "message":
            continue
        msg = ev.get("message", "")
        if msg.startswith("K1:"):
            try:
                body = json.loads(zlib.decompress(base64.b64decode(msg[3:])).decode())
            except Exception:
                continue
            body["_file"] = (ev.get("attachment") or {}).get("url")
        else:
            try:
                body = json.loads(msg)
            except ValueError:
                continue
        body["_id"] = ev["id"]; body["_time"] = ev["time"]
        out.append(body)
    return out


def wait_for(code, since, pred, timeout):
    end = time.time() + timeout
    seen = set()
    while time.time() < end:
        for m in poll(code, since):
            if m["_id"] in seen:
                continue
            seen.add(m["_id"])
            if m.get("t") == "msg":
                print("ПОЛЬЗОВАТЕЛЬ:", m.get("s"))
            if pred(m):
                return m
        time.sleep(1.2)
    return None


def grid(path, w, h):
    """Копия снимка с сеткой через 100 px: удобно оценивать координаты."""
    try:
        from PIL import Image, ImageDraw
    except ImportError:
        return None
    im = Image.open(path).convert("RGB"); d = ImageDraw.Draw(im)
    step = 100 if max(w, h) > 400 else 50
    for x in range(0, w, step):
        d.line([(x, 0), (x, h)], fill=(255, 0, 255), width=1); d.text((x + 2, 2), str(x), fill=(255, 0, 255))
    for y in range(0, h, step):
        d.line([(0, y), (w, y)], fill=(255, 0, 255), width=1); d.text((2, y + 2), str(y), fill=(255, 0, 255))
    g = path[:-4] + "-grid.jpg"; im.save(g, quality=85)
    return g


def show_shot(code, m):
    ack = m.get("ack")
    if ack:
        print("ответ:", "ok" if ack.get("ok") else "ОШИБКА " + str(ack.get("err")))
    path = os.path.join(OUT, f"{topic(code)}-{m.get('sid')}.jpg")
    if m.get("_file"):
        with open(path, "wb") as f:
            f.write(curl(["-L", m["_file"]]))
    print(f"СНИМОК: {path}")
    g = grid(path, m["w"], m["h"])
    if g:
        print(f"С СЕТКОЙ: {g}")
    print(f"размер {m['w']}x{m['h']}, масштаб {m['scale']:.3f}, область экрана {m['area']}, приложение {m.get('app')}"
          + (", ПАУЗА" if m.get("paused") else ""))
    if m.get("markers"):
        print("отмеченные кнопки:", ", ".join(f"№{n}=({x},{y})" for n, x, y in m["markers"]))
    els = m.get("els") or []
    if els:
        print("элементы (i, текст, рамка x1,y1,x2,y2 на снимке):" + (" [список урезан]" if m.get("cut") else ""))
        for e in els:
            b = e["b"]; flags = ("нажать " if e.get("c") else "") + ("поле" if e.get("e") else "")
            print(f"  [{e['i']}] {e.get('s', '')!r} ({b[0]},{b[1]},{b[2]},{b[3]}) {flags}".rstrip())


def send_and_wait(code, cmd, want_shot, timeout=45):
    cmd["id"] = uuid.uuid4().hex[:8]
    if want_shot:
        cmd["shot"] = True
    since = int(time.time()) - 2
    publish(code, cmd)
    cid = cmd["id"]

    def pred(m):
        if m.get("t") == "shot" and (m.get("ack") or {}).get("id") == cid:
            return True
        return m.get("t") in ("ack", "info") and m.get("id") == cid

    m = wait_for(code, since, pred, timeout)
    if not m:
        print("НЕТ ОТВЕТА: телефон не на связи (приложение закрыто, нет интернета или не включены спец. возможности).")
        sys.exit(2)
    if m.get("t") == "shot":
        show_shot(code, m)
    elif m.get("t") == "info":
        print("ТЕЛЕФОН НА СВЯЗИ:", json.dumps({k: v for k, v in m.items() if not k.startswith("_")}, ensure_ascii=False))
    else:
        print("ответ:", "ok" if m.get("ok") else "ОШИБКА " + str(m.get("err")))
    return m


def state_file(code):
    return os.path.join(OUT, topic(code) + ".since")


def inbox(code, wait, timeout):
    sf = state_file(code)
    since = open(sf).read().strip() if os.path.exists(sf) else str(int(time.time()) - 600)
    end = time.time() + timeout
    while True:
        msgs = [m for m in poll(code, since) if m.get("t") in ("msg", "state")]
        if msgs:
            for m in msgs:
                if m["t"] == "msg":
                    print("ПОЛЬЗОВАТЕЛЬ:", m.get("s"))
                else:
                    print("СОСТОЯНИЕ: пауза" if m.get("paused") else "СОСТОЯНИЕ: управление разрешено")
            open(sf, "w").write(msgs[-1]["_id"])
            return
        if not wait or time.time() > end:
            print("новых сообщений нет")
            return
        time.sleep(3)


def main():
    a = sys.argv[1:]
    if len(a) < 2:
        print(__doc__); sys.exit(1)
    shot_flag = "--noshot" not in a
    append = "--append" in a
    mx = None
    if "--max" in a:
        i = a.index("--max"); mx = int(a[i + 1]); del a[i:i + 2]
    to = 3000
    if "--timeout" in a:
        i = a.index("--timeout"); to = int(a[i + 1]); del a[i:i + 2]
    a = [x for x in a if x not in ("--noshot", "--append")]
    code, op, args = a[0], a[1], a[2:]
    f = lambda i: float(args[i])

    if op == "hello":
        send_and_wait(code, {"a": "hello", "s": " ".join(args) or "Claude подключился"}, False, 30)
    elif op == "shot":
        c = {"a": "shot"}
        if mx: c["max"] = mx
        send_and_wait(code, c, False)
    elif op == "tap":
        send_and_wait(code, {"a": "tap", "x": f(0), "y": f(1)}, shot_flag)
    elif op == "long":
        send_and_wait(code, {"a": "long", "x": f(0), "y": f(1), "ms": int(args[2]) if len(args) > 2 else 700}, shot_flag)
    elif op == "swipe":
        send_and_wait(code, {"a": "swipe", "x1": f(0), "y1": f(1), "x2": f(2), "y2": f(3), "ms": int(args[4]) if len(args) > 4 else 300}, shot_flag)
    elif op == "draw":
        send_and_wait(code, {"a": "draw", "strokes": json.loads(args[0])}, shot_flag, 120)
    elif op == "ink":
        send_and_wait(code, {"a": "ink", "strokes": json.loads(args[0]), "color": args[1] if len(args) > 1 else "#FF3B30"}, False)
    elif op == "clear":
        send_and_wait(code, {"a": "clear"}, False)
    elif op == "press":
        send_and_wait(code, {"a": "press", "n": int(args[0])}, shot_flag)
    elif op == "click":
        send_and_wait(code, {"a": "click", "i": int(args[0])}, shot_flag)
    elif op == "text":
        send_and_wait(code, {"a": "text", "s": args[0], "append": append}, shot_flag)
    elif op == "key":
        send_and_wait(code, {"a": "key", "k": args[0]}, shot_flag)
    elif op == "say":
        send_and_wait(code, {"a": "say", "s": " ".join(args)}, False)
    elif op == "do":
        c = json.loads(args[0]); send_and_wait(code, c, shot_flag and c.get("a") not in ("say", "hello", "ink", "clear"), 120)
    elif op == "watch":
        inbox(code, True, to)
    elif op == "inbox":
        inbox(code, False, 0)
    else:
        print(__doc__); sys.exit(1)


if __name__ == "__main__":
    main()
