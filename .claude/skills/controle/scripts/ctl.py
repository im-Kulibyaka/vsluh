#!/usr/bin/env python3
"""Пульт Claude для приложения «Контроль» (kontrol/android): прямой эфир зоны и полное управление.

Связь через piping-server (по умолчанию https://ppng.io):
  <тема>-v  эфир телефон -> Claude: записи "K <len meta> <len jpeg>\\n" + meta + jpeg
  <тема>-c  команды Claude -> телефон (по одному JSON на запрос)

Фоновый приёмник (запускается сам) держит эфир и всегда хранит свежий кадр:
  /tmp/kontrol/<тема>/live.jpg, live-grid.jpg (сетка 100 px), live.json, events.jsonl

  ctl.py КОД connect [текст]         подключиться: запустить приёмник, поздороваться, показать кадр
  ctl.py КОД see                     последний кадр эфира (мгновенно) + элементы
  ctl.py КОД tap X Y | double X Y | long X Y [мс]
  ctl.py КОД swipe X1 Y1 X2 Y2 [мс]  свайп/прокрутка
  ctl.py КОД drag X1 Y1 X2 Y2 [мс]   перетащить (удержание, потом ведение)
  ctl.py КОД pinch CX CY R1 R2 [мс]  щипок двумя пальцами: R1->R2 (R2>R1 — увеличить)
  ctl.py КОД draw '[[[x,y],...],...]'      рисовать пальцем (настоящие касания)
  ctl.py КОД ink  '[[[x,y],...]]' [#цвет]  рисовать на прозрачном слое (только видно); clear — стереть
  ctl.py КОД click I                 нажать элемент [I] из последнего кадра
  ctl.py КОД text "строка" [--append] [--enter]
  ctl.py КОД key back|home|recents|notifications
  ctl.py КОД say "текст"             ответ в чате на телефоне (поддерживает **жирный**)
  ctl.py КОД idle                    убрать «Claude думает…» без ответа
  ctl.py КОД live on|off [fps] [max] эфир и его параметры (fps 0.2–3, max — размер кадра)
  ctl.py КОД do '{"a":"batch","cmds":[...]}'   любая команда JSON
  ctl.py КОД watch [--timeout 3000]  ждать сообщение пользователя из меню
  ctl.py КОД inbox                   новые сообщения без ожидания
  ctl.py КОД stop                    остановить приёмник

Координаты — пиксели кадра. После действия печатается свежий кадр (--noshot — без него).
"""
import json, os, signal, subprocess, sys, threading, time, uuid

SERVER = os.environ.get("KONTROL_SERVER", "https://ppng.io").rstrip("/")
ROOT = os.environ.get("KONTROL_DIR", "/tmp/kontrol")
PING_EVERY = 150          # с: держит эфир на телефоне
IDLE_STOP = 3600          # с без команд — приёмник перестаёт пинговать и выходит


def topic(code):
    return "vsluh-k-" + code.replace("-", "").replace(" ", "").lower()


def ddir(code):
    d = os.path.join(ROOT, topic(code)); os.makedirs(os.path.join(d, "frames"), exist_ok=True)
    return d


def touch(code):
    open(os.path.join(ddir(code), "last_cmd"), "w").write(str(time.time()))


def post_cmd(code, obj, timeout=25):
    """Команда телефону. Piping-server держит запрос, пока телефон её не заберёт."""
    data = json.dumps(obj, ensure_ascii=False).encode()
    for attempt in range(3):
        r = subprocess.run(["curl", "-sS", "-m", str(timeout), "-X", "POST", "--data-binary", "@-",
                            f"{SERVER}/{topic(code)}-c"], input=data, capture_output=True)
        if r.returncode == 0 and b"[ERROR]" not in r.stdout:
            return True
        time.sleep(1.5)
    return False


# ---------------- фоновый приёмник ----------------

def daemon(code):
    d = ddir(code)
    open(os.path.join(d, "live.pid"), "w").write(str(os.getpid()))
    touch(code)
    stop = threading.Event()

    def pinger():
        while not stop.is_set():
            stop.wait(PING_EVERY)
            last = float(open(os.path.join(d, "last_cmd")).read() or 0)
            if time.time() - last > IDLE_STOP:
                stop.set(); os.kill(os.getpid(), signal.SIGTERM); return
            post_cmd(code, {"a": "ping"}, 20)

    threading.Thread(target=pinger, daemon=True).start()
    n = 0
    log = open(os.path.join(d, "live.log"), "a")
    while not stop.is_set():
        p = subprocess.Popen(["curl", "-sSN", "--max-time", "0", f"{SERVER}/{topic(code)}-v"],
                             stdout=subprocess.PIPE, stderr=log)
        f = p.stdout
        try:
            while True:
                head = f.readline()
                if not head:
                    break
                parts = head.split()
                if len(parts) != 3 or parts[0] != b"K":
                    continue  # служебные строки сервера
                ml, jl = int(parts[1]), int(parts[2])
                meta = json.loads(f.read(ml).decode())
                jpg = f.read(jl) if jl else b""
                meta["_recv"] = time.time()
                if meta.get("t") == "frame":
                    n += 1
                    fp = os.path.join(d, "frames", f"{n:06d}.jpg")
                    open(fp, "wb").write(jpg)
                    meta["_file"] = fp
                    tmp = os.path.join(d, "live.tmp"); open(tmp, "wb").write(jpg); os.replace(tmp, os.path.join(d, "live.jpg"))
                    tmp = os.path.join(d, "live.json.tmp"); json.dump(meta, open(tmp, "w"), ensure_ascii=False); os.replace(tmp, os.path.join(d, "live.json"))
                    with open(os.path.join(d, "frames.jsonl"), "a") as fl:
                        fl.write(json.dumps(meta, ensure_ascii=False) + "\n")
                    old = os.path.join(d, "frames", f"{n - 60:06d}.jpg")
                    if os.path.exists(old):
                        os.remove(old)
                elif meta.get("t") not in ("ka", "hi"):
                    with open(os.path.join(d, "events.jsonl"), "a") as fl:
                        fl.write(json.dumps(meta, ensure_ascii=False) + "\n")
                with open(os.path.join(d, "alive"), "w") as fl:
                    fl.write(str(time.time()))
        except Exception as e:
            log.write(f"{time.ctime()} {e}\n"); log.flush()
        p.kill()
        time.sleep(1)


def daemon_alive(code):
    pf = os.path.join(ddir(code), "live.pid")
    try:
        pid = int(open(pf).read())
        os.kill(pid, 0)
        # номер процесса мог достаться другой программе — проверяем, что это наш приёмник
        cmd = open(f"/proc/{pid}/cmdline", "rb").read()
        return b"_daemon" in cmd and code.encode() in cmd
    except Exception:
        return False


def ensure_daemon(code):
    touch(code)
    if daemon_alive(code):
        return
    d = ddir(code)
    subprocess.Popen([sys.executable, os.path.abspath(__file__), code, "_daemon"],
                     stdout=open(os.path.join(d, "live.log"), "a"), stderr=subprocess.STDOUT,
                     stdin=subprocess.DEVNULL, start_new_session=True)
    time.sleep(1.0)


# ---------------- чтение ----------------

def read_jsonl(path, start=0):
    if not os.path.exists(path):
        return [], start
    with open(path, "rb") as f:
        f.seek(start); data = f.read()
    out = []
    end = start
    for line in data.split(b"\n")[:-1]:
        end += len(line) + 1
        try:
            out.append(json.loads(line))
        except ValueError:
            pass
    return out, end


def size(path):
    return os.path.getsize(path) if os.path.exists(path) else 0


def grid(src, dst, w, h):
    try:
        from PIL import Image, ImageDraw, ImageFile
        ImageFile.LOAD_TRUNCATED_IMAGES = True
        im = Image.open(src).convert("RGB"); dr = ImageDraw.Draw(im)
    except Exception:
        return None
    step = 100 if max(w, h) > 400 else 50
    for x in range(0, w, step):
        dr.line([(x, 0), (x, h)], fill=(255, 0, 255), width=1); dr.text((x + 2, 2), str(x), fill=(255, 0, 255))
    for y in range(0, h, step):
        dr.line([(0, y), (w, y)], fill=(255, 0, 255), width=1); dr.text((2, y + 2), str(y), fill=(255, 0, 255))
    im.save(dst, quality=85)
    return dst


def show_frame(code, m):
    d = ddir(code)
    src = m["_file"]
    g = grid(src, os.path.join(d, "live-grid.jpg"), m["w"], m["h"])
    age = time.time() - m["_recv"]
    print(f"КАДР: {src}")
    if g:
        print(f"С СЕТКОЙ: {g}")
    print(f"№{m.get('seq')} получен {age:.1f} с назад · {m['w']}x{m['h']} · масштаб {m['scale']:.3f} · "
          f"область экрана {m['area']} · приложение {m.get('app')} · эфир {'вкл' if m.get('live') else 'выкл'}")
    masks = m.get("masks") or []
    if masks:
        print("СКРЫТЫЕ ЗОНЫ (пользователь закрыл, чёрные «скрыто»; не пытайся их открыть, прочитать или действовать там):",
              " ".join(f"({a},{b},{c},{e})" for a, b, c, e in masks))
    els = m.get("els") or []
    if els:
        print("элементы [i] текст (x1,y1,x2,y2 на кадре):")
        for e in els:
            b = e["b"]
            fl = " ".join(x for x, k in (("нажать", "c"), ("поле", "e"), ("листать", "sc")) if e.get(k))
            print(f"  [{e['i']}] {e.get('s', '')!r} ({b[0]},{b[1]},{b[2]},{b[3]}) {fl}".rstrip())


def print_events(evs):
    for e in evs:
        t = e.get("t")
        if t == "msg":
            print("ПОЛЬЗОВАТЕЛЬ:", e.get("s"))
        elif t == "state":
            print("СОСТОЯНИЕ:", "ПАУЗА" if e.get("paused") else "управление разрешено", "· эфир", "вкл" if e.get("live") else "выкл",
                  f"· скрытых зон {e['masks']}" if e.get("masks") is not None else "")
        elif t == "err":
            print("ТЕЛЕФОН:", e.get("s"))


def last_frame(code):
    p = os.path.join(ddir(code), "live.json")
    return json.load(open(p)) if os.path.exists(p) else None


# ---------------- команды ----------------

def command(code, cmd, want_frame=True, timeout=40):
    ensure_daemon(code)
    d = ddir(code)
    ev_path, fr_path = os.path.join(d, "events.jsonl"), os.path.join(d, "frames.jsonl")
    ev0, fr0 = size(ev_path), size(fr_path)
    cmd["id"] = uuid.uuid4().hex[:8]
    if not want_frame:
        cmd["noshot"] = True
    if not post_cmd(code, cmd):
        print("НЕТ СВЯЗИ: телефон не забрал команду. Откройте «Контроль», проверьте спец. возможности и интернет.")
        sys.exit(2)
    end = time.time() + timeout
    ack = None
    while time.time() < end:
        evs, ev0 = read_jsonl(ev_path, ev0)
        print_events(evs)
        for e in evs:
            if e.get("id") == cmd["id"] and e.get("t") in ("ack", "info"):
                ack = e
        if ack:
            break
        time.sleep(0.3)
    if not ack:
        print("Команда доставлена, но ответа нет: эфир не дошёл (подождите и выполните see).")
        return
    if ack["t"] == "info":
        print("ТЕЛЕФОН НА СВЯЗИ:", json.dumps({k: v for k, v in ack.items() if k not in ("t", "id")}, ensure_ascii=False))
    else:
        print("ответ:", "ok" if ack.get("ok") else "ОШИБКА " + str(ack.get("err")))
    if not want_frame or (ack["t"] == "ack" and not ack.get("ok")):
        return
    end = time.time() + 15
    while time.time() < end:
        frs, fr0 = read_jsonl(fr_path, fr0)
        hit = [f for f in frs if f.get("after") == cmd["id"]]
        if hit:
            show_frame(code, hit[-1]); return
        time.sleep(0.3)
    m = last_frame(code)
    if m:
        print("(кадра после действия нет, показываю последний)"); show_frame(code, m)


def watch(code, wait, timeout):
    ensure_daemon(code)
    d = ddir(code)
    ev_path = os.path.join(d, "events.jsonl")
    of = os.path.join(d, "watch.offset")
    off = int(open(of).read()) if os.path.exists(of) else size(ev_path)
    end = time.time() + timeout
    while True:
        evs, off = read_jsonl(ev_path, off)
        open(of, "w").write(str(off))
        evs = [e for e in evs if e.get("t") in ("msg", "state")]
        if evs:
            print_events(evs)
            if any(e.get("t") == "msg" for e in evs):
                post_cmd(code, {"a": "seen"}, 15)  # на телефоне: ✓✓ прочитано и «Claude думает…»
            return
        if not wait or time.time() > end:
            print("новых сообщений нет"); return
        touch(code)
        time.sleep(2)


def main():
    a = sys.argv[1:]
    if len(a) < 2:
        print(__doc__); sys.exit(1)
    want = "--noshot" not in a
    append, enter = "--append" in a, "--enter" in a
    to = 3000
    if "--timeout" in a:
        i = a.index("--timeout"); to = int(a[i + 1]); del a[i:i + 2]
    a = [x for x in a if x not in ("--noshot", "--append", "--enter")]
    code, op, args = a[0], a[1], a[2:]
    f = lambda i: float(args[i])
    opt = lambda i, dflt: int(args[i]) if len(args) > i else dflt

    if op == "_daemon":
        daemon(code)
    elif op == "connect":
        command(code, {"a": "hello", "s": " ".join(args) or "Claude подключился"}, False, 30)
        command(code, {"a": "shot"})
    elif op == "see":
        ensure_daemon(code)
        m = last_frame(code)
        if not m or time.time() - m["_recv"] > 30:
            command(code, {"a": "shot"})
        else:
            show_frame(code, m)
        evs, _ = read_jsonl(os.path.join(ddir(code), "events.jsonl"), max(0, size(os.path.join(ddir(code), "events.jsonl")) - 2000))
        print_events([e for e in evs if e.get("t") == "state"][-1:])
    elif op == "tap":
        command(code, {"a": "tap", "x": f(0), "y": f(1)}, want)
    elif op == "double":
        command(code, {"a": "double", "x": f(0), "y": f(1)}, want)
    elif op == "long":
        command(code, {"a": "long", "x": f(0), "y": f(1), "ms": opt(2, 700)}, want)
    elif op == "swipe":
        command(code, {"a": "swipe", "x1": f(0), "y1": f(1), "x2": f(2), "y2": f(3), "ms": opt(4, 300)}, want)
    elif op == "drag":
        command(code, {"a": "drag", "x1": f(0), "y1": f(1), "x2": f(2), "y2": f(3), "ms": opt(4, 600)}, want)
    elif op == "pinch":
        cx, cy, r1, r2 = f(0), f(1), f(2), f(3); ms = opt(4, 500)
        fingers = [{"pts": [[cx - r1, cy], [cx - r2, cy]], "ms": ms}, {"pts": [[cx + r1, cy], [cx + r2, cy]], "ms": ms}]
        command(code, {"a": "gesture", "fingers": fingers}, want)
    elif op == "draw":
        command(code, {"a": "draw", "strokes": json.loads(args[0])}, want, 180)
    elif op == "ink":
        command(code, {"a": "ink", "strokes": json.loads(args[0]), "color": args[1] if len(args) > 1 else "#FF3B30"}, False)
    elif op == "clear":
        command(code, {"a": "clear"}, False)
    elif op == "click":
        command(code, {"a": "click", "i": int(args[0])}, want)
    elif op == "text":
        command(code, {"a": "text", "s": args[0], "append": append, "enter": enter}, want)
    elif op == "key":
        command(code, {"a": "key", "k": args[0]}, want)
    elif op == "idle":
        post_cmd(code, {"a": "idle"}, 15); print("ok")
    elif op == "say":
        command(code, {"a": "say", "s": " ".join(args)}, False)
    elif op == "live":
        c = {"a": "live", "on": (args[0] if args else "on") != "off"}
        if len(args) > 1: c["fps"] = float(args[1])
        if len(args) > 2: c["max"] = int(args[2])
        command(code, c, False)
    elif op == "do":
        c = json.loads(args[0])
        command(code, c, want and c.get("a") not in ("say", "hello", "ink", "clear", "live"), 180)
    elif op == "watch":
        watch(code, True, to)
    elif op == "inbox":
        watch(code, False, 0)
    elif op == "stop":
        try:
            if not daemon_alive(code): raise RuntimeError
            os.kill(int(open(os.path.join(ddir(code), "live.pid")).read()), signal.SIGTERM); print("приёмник остановлен")
        except Exception:
            print("приёмник не запущен")
    else:
        print(__doc__); sys.exit(1)


if __name__ == "__main__":
    main()
