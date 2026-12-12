package ru.vsluh.kontrol

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.annotation.SuppressLint
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.graphics.*
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.InputType
import android.view.*
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.*
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import kotlin.math.abs
import kotlin.math.hypot

class CtlService : AccessibilityService() {

    companion object {
        @Volatile var inst: CtlService? = null
        const val CLAUDE_PKG = "com.anthropic.claude"
        const val ACTIVE_MS = 10 * 60_000L // столько трансляция идёт после последней команды Claude
    }

    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private lateinit var wm: WindowManager
    private var relay: Relay? = null

    private lateinit var board: Board
    private lateinit var menu: FrameLayout
    private lateinit var menuLp: WindowManager.LayoutParams
    private lateinit var bubble: Bubble
    private lateinit var chat: ChatPanel
    private var chatOpen = false
    private var savedY = -1
    @Volatile private var thinking = false
    @Volatile private var actAt = 0L
    private var picker: View? = null
    private var menuShown = true

    @Volatile var online = false; private set
    @Volatile var stateText = "подключение…"; private set
    @Volatile private var claudeAt = 0L
    @Volatile var paused = false; private set
    @Volatile var liveOn = true; private set
    private val lines = ArrayDeque<String>()

    // Трансляция
    @Volatile private var alive = false
    @Volatile private var fps = 2.0
    @Volatile private var maxSide = 900
    @Volatile private var quality = 60
    private val shotLock = Object()
    private var prevThumb: IntArray? = null
    private var lastSent = 0L
    private var seq = 0
    private var lastEls: List<Point> = emptyList()

    // ---------- жизненный цикл ----------

    override fun onServiceConnected() {
        inst = this
        wm = getSystemService(WINDOW_SERVICE) as WindowManager
        buildBoard()
        buildMenu()
        restartRelay()
        alive = true
        Thread({ liveLoop() }, "live").apply { isDaemon = true }.start()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {}
    override fun onInterrupt() {}

    override fun onDestroy() {
        alive = false
        relay?.stop(); relay = null
        inst = null
        try { wm.removeView(board) } catch (_: Exception) {}
        try { wm.removeView(menu) } catch (_: Exception) {}
        picker?.let { try { wm.removeView(it) } catch (_: Exception) {} }
        super.onDestroy()
    }

    override fun onUnbind(intent: Intent?): Boolean { alive = false; inst = null; relay?.stop(); return super.onUnbind(intent) }

    fun restartRelay() {
        relay?.stop()
        online = false; claudeAt = 0
        relay = Relay(Store.server(this), Store.code(this), ::onCommand) { ok, text ->
            online = ok; stateText = text; main.post { refresh() }
        }.also { it.start() }
        main.post { refresh() }
    }

    private fun claudeActive() = System.currentTimeMillis() - claudeAt < ACTIVE_MS

    // ---------- окна поверх приложений ----------

    private fun fullLp(touchable: Boolean) = WindowManager.LayoutParams(
        WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT,
        WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
        WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            (if (touchable) 0 else WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE),
        PixelFormat.TRANSLUCENT
    ).apply {
        if (Build.VERSION.SDK_INT >= 30) layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        else if (Build.VERSION.SDK_INT >= 28) layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        gravity = Gravity.TOP or Gravity.START
    }

    private fun buildBoard() {
        board = Board(this)
        board.area = Store.area(this)
        board.masks = Store.masks(this)
        wm.addView(board, fullLp(false))
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun buildMenu() {
        menu = FrameLayout(this)
        bubble = Bubble(this)
        chat = ChatPanel(this,
            onSend = { sendChat(it) },
            onDrag = { dx, dy, end ->
                if (end) Store.setMenuPos(this, menuLp.x, menuLp.y)
                else { menuLp.x += dx; menuLp.y += dy; wm.updateViewLayout(menu, menuLp) }
            },
            onInputFocus = { setMenuFocusable(it) },
            onArea = { pickArea() },
            onMask = { pickMasks() },
            onLive = { setLive(!liveOn) },
            onPause = { setPaused(!paused) },
            onClear = { board.clearInk() },
            onOpenClaude = { openClaude() },
            onClose = { toggleMenu(false) })
        chat.visibility = View.GONE
        menu.addView(bubble, FrameLayout.LayoutParams(dp(62), dp(62)))
        menu.addView(chat, FrameLayout.LayoutParams(dp(330), FrameLayout.LayoutParams.WRAP_CONTENT))

        val pos = Store.menuPos(this)
        menuLp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT, WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply { gravity = Gravity.TOP or Gravity.START; x = pos[0]; y = pos[1] }

        // Кнопка: тап — открыть чат, перетаскивание — переместить.
        var dx = 0f; var dy = 0f; var sx = 0; var sy = 0; var moved = false
        bubble.setOnTouchListener { _, e ->
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> { dx = e.rawX; dy = e.rawY; sx = menuLp.x; sy = menuLp.y; moved = false }
                MotionEvent.ACTION_MOVE -> {
                    val mx = e.rawX - dx; val my = e.rawY - dy
                    if (abs(mx) + abs(my) > dp(8)) moved = true
                    if (moved) { menuLp.x = sx + mx.toInt(); menuLp.y = sy + my.toInt(); wm.updateViewLayout(menu, menuLp) }
                }
                MotionEvent.ACTION_UP -> if (moved) Store.setMenuPos(this, menuLp.x, menuLp.y) else toggleMenu(true)
            }
            true
        }
        wm.addView(menu, menuLp)
        main.post(object : Runnable { override fun run() { refresh(); main.postDelayed(this, 2000) } })
    }

    private fun toggleMenu(open: Boolean = !chatOpen) {
        chatOpen = open
        bubble.visibility = if (open) View.GONE else View.VISIBLE
        chat.visibility = if (open) View.VISIBLE else View.GONE
        if (open) {
            bubble.unread = 0
            // окно чата целиком на экране
            val s = screen()
            menuLp.x = menuLp.x.coerceIn(0, maxOf(0, s.width() - dp(330)))
            menuLp.y = menuLp.y.coerceIn(0, maxOf(0, s.height() - dp(520)))
            wm.updateViewLayout(menu, menuLp)
        } else setMenuFocusable(false)
        refresh()
    }

    private fun setMenuFocusable(f: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE
        val want = if (f) menuLp.flags and flag.inv() else menuLp.flags or flag
        if (want != menuLp.flags) menuLp.flags = want
        // Клавиатура занимает низ экрана: поднимаем чат, пока идёт ввод.
        val limit = (screen().height() * 0.42).toInt() - dp(500)
        if (f && menuLp.y > limit) { savedY = menuLp.y; menuLp.y = maxOf(0, limit) }
        else if (!f && savedY >= 0) { menuLp.y = savedY; savedY = -1 }
        try { wm.updateViewLayout(menu, menuLp) } catch (_: Exception) {}
        val imm = getSystemService(INPUT_METHOD_SERVICE) as InputMethodManager
        if (f) { chat.input.requestFocus(); chat.input.post { imm.showSoftInput(chat.input, 0) } }
        else imm.hideSoftInputFromWindow(chat.input.windowToken, 0)
    }

    fun setMenuShown(show: Boolean) = main.post {
        menuShown = show
        menu.visibility = if (show) View.VISIBLE else View.GONE
    }
    fun isMenuShown() = menuShown

    private fun refresh() {
        if (!::chat.isInitialized) return
        val now = System.currentTimeMillis()
        val active = claudeActive()
        val (text, col) = when {
            paused -> "пауза: эфир и управление остановлены" to Pal.RED
            !online -> stateText to Pal.GREY
            now - actAt < 4000 -> "работает с экраном…" to Pal.ACCENT
            thinking -> "думает…" to Pal.ACCENT
            active && liveOn -> "в сети · видит область" to Pal.GREEN
            active -> "в сети · эфир выключен" to Pal.GREEN
            else -> "не подключён · код ${Store.code(this)}" to Pal.GREY
        }
        chat.setStatus(text, col, liveOn, paused)
        bubble.setState(if (paused) Pal.RED else if (active && online) Pal.ACCENT else Pal.GREY, active && liveOn && !paused)
    }

    /** Служебная строка в ленте чата. */
    private fun addLine(s: String) = main.post { chat.add("system", s) }

    private fun setPaused(p: Boolean) {
        paused = p; main.post { refresh() }
        relay?.send(JSONObject().put("t", "state").put("paused", p).put("live", liveOn))
        addLine(if (p) "Пауза: эфир и управление остановлены" else "Управление разрешено")
    }

    private fun setLive(on: Boolean) {
        liveOn = on; prevThumb = null; main.post { refresh() }
        relay?.send(JSONObject().put("t", "state").put("paused", paused).put("live", on))
        addLine(if (on) "Эфир включён" else "Эфир выключен")
    }

    private fun sendChat(s: String) {
        relay?.send(JSONObject().put("t", "msg").put("s", s))
    }

    fun openClaude() {
        val cm = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        cm.setPrimaryClip(ClipData.newPlainText("controle", Store.command(this)))
        Toast.makeText(this, "Скопировано: ${Store.command(this)}", Toast.LENGTH_LONG).show()
        val i = packageManager.getLaunchIntentForPackage(CLAUDE_PKG)
            ?: Intent(Intent.ACTION_VIEW, Uri.parse("https://claude.ai/code"))
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try { startActivity(i) } catch (_: Exception) {}
        main.post { toggleMenu(false) }
    }

    // ---------- выбор области ----------

    private fun closePicker() {
        picker?.let { try { wm.removeView(it) } catch (_: Exception) {} }
        picker = null
        menu.visibility = if (menuShown) View.VISIBLE else View.GONE
    }

    fun pickMasks() = main.post {
        closePicker()
        val v = MaskPicker(this, Store.masks(this), { m ->
            Store.setMasks(this, m); board.masks = m; board.invalidate(); closePicker()
            prevThumb = null
            addLine(if (m.isEmpty()) "Скрытых зон нет" else "Скрытых зон: ${m.size} — Claude их не видит")
            relay?.send(JSONObject().put("t", "state").put("paused", paused).put("live", liveOn).put("masks", m.size))
        }, { closePicker() })
        picker = v
        menu.visibility = View.GONE
        wm.addView(v, fullLp(true))
    }

    /** Точки в скрытой зоне Claude трогать нельзя: он их не видит. */
    private fun guard(pts: List<PointF>) {
        val m = Store.masks(this)
        if (pts.any { p -> m.any { it.contains(p.x.toInt(), p.y.toInt()) } })
            throw IllegalStateException("скрытая зона: пользователь закрыл это место, действовать там нельзя")
    }

    fun pickArea() = main.post {
        closePicker()
        val v = AreaPicker(this, Store.area(this), { r ->
            Store.setArea(this, r); board.area = r; board.invalidate(); closePicker()
            prevThumb = null
            addLine(if (r == null) "Область: весь экран" else "Область: ${r.width()}×${r.height()}")
            r?.let { moveMenuOutside(it) }
            relay?.send(info(null))
        }, { closePicker() })
        picker = v
        menu.visibility = View.GONE
        wm.addView(v, fullLp(true))
    }

    /** Убрать кнопку меню из области, чтобы она не попадала в эфир и не мешала касаниям. */
    private fun moveMenuOutside(a: Rect) {
        val s = screen(); val size = dp(60)
        val cur = Rect(menuLp.x, menuLp.y, menuLp.x + size, menuLp.y + size)
        if (!Rect.intersects(cur, a)) return
        when {
            a.top - size >= 0 -> { menuLp.y = a.top - size }
            a.bottom + size <= s.bottom -> { menuLp.y = a.bottom + dp(4) }
            a.left - size >= 0 -> { menuLp.x = a.left - size }
            a.right + size <= s.right -> { menuLp.x = a.right + dp(4) }
            else -> return
        }
        wm.updateViewLayout(menu, menuLp); Store.setMenuPos(this, menuLp.x, menuLp.y)
    }

    // ---------- геометрия ----------

    private fun screen(): Rect {
        if (Build.VERSION.SDK_INT >= 30) return wm.currentWindowMetrics.bounds
        val m = android.util.DisplayMetrics()
        @Suppress("DEPRECATION") wm.defaultDisplay.getRealMetrics(m)
        return Rect(0, 0, m.widthPixels, m.heightPixels)
    }

    private class Geo(val area: Rect, val scale: Float)

    private fun geo(): Geo {
        val s = screen()
        val a = Store.area(this)?.let { Rect(it) }?.takeIf { it.intersect(s) && it.width() > 4 && it.height() > 4 } ?: Rect(s)
        val scale = minOf(1f, maxSide.toFloat() / maxOf(a.width(), a.height()))
        return Geo(a, scale)
    }

    /** Координаты кадра → точка экрана (всегда внутри выбранной области). */
    private fun toScreen(g: Geo, x: Double, y: Double): PointF {
        val px = (g.area.left + x / g.scale).toFloat().coerceIn(g.area.left.toFloat(), g.area.right - 1f)
        val py = (g.area.top + y / g.scale).toFloat().coerceIn(g.area.top.toFloat(), g.area.bottom - 1f)
        return PointF(px, py)
    }

    private fun toImg(g: Geo, x: Int, y: Int) = intArrayOf(((x - g.area.left) * g.scale).toInt(), ((y - g.area.top) * g.scale).toInt())

    private fun pts(g: Geo, s: JSONArray): List<PointF> =
        (0 until s.length()).map { j -> val p = s.getJSONArray(j); toScreen(g, p.getDouble(0), p.getDouble(1)) }

    private fun pathOf(p: List<PointF>) = Path().apply { moveTo(p[0].x, p[0].y); for (i in 1 until p.size) lineTo(p[i].x, p[i].y) }

    private fun lengthOf(p: List<PointF>): Double {
        var len = 0.0
        for (i in 1 until p.size) len += hypot((p[i].x - p[i - 1].x).toDouble(), (p[i].y - p[i - 1].y).toDouble())
        return len
    }

    // ---------- команды от Claude ----------

    private fun onCommand(o: JSONObject) {
        claudeAt = System.currentTimeMillis()
        main.post { refresh() }
        worker.execute { handle(o) }
    }

    private fun handle(o: JSONObject) {
        val a = o.optString("a")
        val id = o.opt("id") ?: JSONObject.NULL
        val ack = JSONObject().put("t", "ack").put("id", id).put("a", a)
        try {
            when (a) {
                "hello" -> {
                    addLine("Claude подключился")
                    o.optString("s").takeIf { it.isNotBlank() && it != "Claude подключился" }?.let { say(it) }
                    relay?.send(info(id)); prevThumb = null; return
                }
                "ping" -> { return }
                "seen" -> { thinking = true; main.post { chat.markRead(); refresh() }; return }
                "idle" -> { thinking = false; main.post { chat.setTyping(false); refresh() }; return }
                "say" -> say(o.optString("s"))
                "live" -> {
                    if (o.has("on")) setLive(o.getBoolean("on"))
                    if (o.has("fps")) fps = o.getDouble("fps").coerceIn(0.2, 3.0)
                    if (o.has("max")) maxSide = o.getInt("max").coerceIn(200, 2400)
                    if (o.has("q")) quality = o.getInt("q").coerceIn(20, 95)
                    prevThumb = null
                }
                else -> {
                    if (paused) throw IllegalStateException("paused: пользователь поставил паузу")
                    if (a != "shot") { actAt = System.currentTimeMillis(); main.post { refresh() }; runOne(o) }
                }
            }
            ack.put("ok", true)
        } catch (e: Exception) {
            ack.put("ok", false).put("err", e.message ?: e.javaClass.simpleName)
        }
        relay?.send(ack)
        // Свежий кадр после действия (даже если эфир выключен — Claude должен видеть результат).
        if (!paused && ack.optBoolean("ok") && !o.optBoolean("noshot") && a !in setOf("say", "live")) {
            if (a != "shot") Thread.sleep(o.optLong("delay", 450).coerceIn(0, 10000))
            try { frame(true, o.opt("id")) } catch (e: Exception) {
                relay?.send(JSONObject().put("t", "err").put("s", "кадр: " + (e.message ?: "")))
            }
        }
    }

    private fun runOne(o: JSONObject) {
        val g = geo()
        when (val a = o.optString("a")) {
            "tap" -> tap(toScreen(g, o.getDouble("x"), o.getDouble("y")), 60)
            "double" -> { val p = toScreen(g, o.getDouble("x"), o.getDouble("y")); tap(p, 40); Thread.sleep(90); tap(p, 40) }
            "long" -> tap(toScreen(g, o.getDouble("x"), o.getDouble("y")), o.optLong("ms", 700))
            "swipe" -> {
                val p = listOf(toScreen(g, o.getDouble("x1"), o.getDouble("y1")), toScreen(g, o.getDouble("x2"), o.getDouble("y2")))
                stroke(p, o.optLong("ms", 300))
            }
            "drag" -> { // перетаскивание: удержать, затем вести
                val p = listOf(toScreen(g, o.getDouble("x1"), o.getDouble("y1")), toScreen(g, o.getDouble("x2"), o.getDouble("y2")))
                drag(p, o.optLong("hold", 600), o.optLong("ms", 600))
            }
            "draw" -> {
                val arr = o.getJSONArray("strokes")
                for (i in 0 until arr.length()) {
                    val s = pts(g, arr.getJSONArray(i))
                    if (s.isEmpty()) continue
                    if (s.size == 1) tap(s[0], 50) else stroke(s, o.optLong("ms", 0))
                    Thread.sleep(40)
                }
            }
            "gesture" -> { // мультитач: до 10 пальцев одновременно, например щипок для масштаба
                val arr = o.getJSONArray("fingers")
                val b = GestureDescription.Builder()
                val traces = mutableListOf<List<PointF>>()
                for (i in 0 until minOf(arr.length(), GestureDescription.getMaxStrokeCount())) {
                    val f = arr.getJSONObject(i)
                    val s = pts(g, f.getJSONArray("pts"))
                    if (s.isEmpty()) continue
                    guard(s)
                    b.addStroke(GestureDescription.StrokeDescription(pathOf(s), f.optLong("start", 0), f.optLong("ms", 400).coerceIn(1, 20000)))
                    traces.add(s)
                }
                gesture(b.build())
                main.post { board.ink(traces, 0x995AD08A.toInt(), dp(3).toFloat(), 1200) }
            }
            "ink" -> {
                val arr = o.getJSONArray("strokes")
                val list = (0 until arr.length()).map { pts(g, arr.getJSONArray(it)) }
                val col = try { Color.parseColor(o.optString("color", "#FF3B30")) } catch (_: Exception) { Color.RED }
                val w = dp(o.optInt("w", 4)).toFloat()
                main.post { board.ink(list, col, w) }
            }
            "clear" -> main.post { board.clearInk() }
            "click" -> {
                val i = o.getInt("i")
                val p = lastEls.getOrNull(i) ?: throw IllegalArgumentException("нет элемента $i в последнем кадре")
                tap(PointF(p.x.toFloat(), p.y.toFloat()), 60)
            }
            "text" -> setText(o.getString("s"), o.optBoolean("append"), o.optBoolean("enter"))
            "key" -> {
                val act = when (o.getString("k")) {
                    "back" -> GLOBAL_ACTION_BACK; "home" -> GLOBAL_ACTION_HOME; "recents" -> GLOBAL_ACTION_RECENTS
                    "notifications" -> GLOBAL_ACTION_NOTIFICATIONS
                    else -> throw IllegalArgumentException("клавиши: back, home, recents, notifications")
                }
                main.post { performGlobalAction(act) }
            }
            "wait" -> Thread.sleep(o.optLong("ms", 500).coerceIn(0, 10000))
            "batch" -> {
                val cmds = o.getJSONArray("cmds")
                for (i in 0 until cmds.length()) {
                    val c = cmds.getJSONObject(i)
                    if (c.optString("a") == "say") say(c.optString("s")) else runOne(c)
                    Thread.sleep(c.optLong("pause", 120))
                }
            }
            else -> throw IllegalArgumentException("неизвестная команда: $a")
        }
    }

    private fun say(s: String) {
        if (s.isBlank()) return
        thinking = false
        main.post {
            chat.add("claude", s)
            if (!chatOpen) bubble.unread += 1
            refresh()
        }
    }

    private fun info(id: Any?): JSONObject {
        val g = geo(); val s = screen()
        return JSONObject().put("t", "info").put("id", id ?: JSONObject.NULL)
            .put("ver", "3.1")
            .put("screen", JSONArray().put(s.width()).put(s.height()))
            .put("area", JSONArray().put(g.area.left).put(g.area.top).put(g.area.right).put(g.area.bottom))
            .put("areaSet", Store.area(this) != null)
            .put("paused", paused).put("live", liveOn).put("fps", fps).put("max", maxSide)
    }

    // ---------- жесты ----------

    private fun tap(p: PointF, ms: Long) {
        guard(listOf(p))
        gesture(GestureDescription.Builder().addStroke(GestureDescription.StrokeDescription(pathOf(listOf(p)), 0, ms.coerceIn(1, 10000))).build())
        main.post { board.ink(listOf(listOf(p)), 0xAA5AD08A.toInt(), dp(5).toFloat(), 700) }
    }

    private fun stroke(p: List<PointF>, msGiven: Long) {
        guard(p)
        val ms = if (msGiven > 0) msGiven else (lengthOf(p) / 1.2).toLong().coerceIn(80, 8000)
        gesture(GestureDescription.Builder().addStroke(GestureDescription.StrokeDescription(pathOf(p), 0, ms.coerceIn(1, 20000))).build())
        main.post { board.ink(listOf(p), 0x995AD08A.toInt(), dp(3).toFloat(), 1200) }
    }

    private fun drag(p: List<PointF>, hold: Long, ms: Long) {
        guard(p)
        val first = GestureDescription.StrokeDescription(pathOf(listOf(p[0])), 0, hold.coerceIn(50, 5000), true)
        gesture(GestureDescription.Builder().addStroke(first).build())
        val move = first.continueStroke(pathOf(p), 0, ms.coerceIn(50, 10000), false)
        gesture(GestureDescription.Builder().addStroke(move).build())
        main.post { board.ink(listOf(p), 0x995AD08A.toInt(), dp(3).toFloat(), 1200) }
    }

    /** Выполнить жест и дождаться окончания. Меню на это время пропускает касания насквозь. */
    private fun gesture(g: GestureDescription) {
        val latch = CountDownLatch(1)
        var ok = false
        main.post {
            setPassThrough(true)
            val sent = dispatchGesture(g, object : GestureResultCallback() {
                override fun onCompleted(d: GestureDescription?) { ok = true; latch.countDown() }
                override fun onCancelled(d: GestureDescription?) { latch.countDown() }
            }, null)
            if (!sent) latch.countDown()
        }
        latch.await(30, TimeUnit.SECONDS)
        main.post { setPassThrough(false) }
        if (!ok) throw IllegalStateException("жест отменён системой")
    }

    private fun setPassThrough(on: Boolean) {
        val f = WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
        menuLp.flags = if (on) menuLp.flags or f else menuLp.flags and f.inv()
        try { wm.updateViewLayout(menu, menuLp) } catch (_: Exception) {}
    }

    private fun setText(s: String, append: Boolean, enter: Boolean) {
        var node: AccessibilityNodeInfo? = null
        for (w in windows) { node = w.root?.findFocus(AccessibilityNodeInfo.FOCUS_INPUT); if (node != null && node.packageName != packageName) break; node = null }
        node ?: throw IllegalStateException("нет поля ввода в фокусе — сначала нажмите на поле")
        val nb = Rect().also { node.getBoundsInScreen(it) }
        if (Store.masks(this).any { Rect.intersects(it, nb) }) throw IllegalStateException("поле в скрытой зоне")
        val text = if (append) (node.text?.toString() ?: "") + s else s
        val b = Bundle().apply { putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, text) }
        if (!node.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, b)) throw IllegalStateException("поле не принимает текст")
        if (enter && Build.VERSION.SDK_INT >= 30) node.performAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_IME_ENTER.id)
    }

    // ---------- трансляция ----------

    private fun liveLoop() {
        while (alive) {
            val period = (1000 / fps).toLong()
            try { Thread.sleep(period) } catch (_: InterruptedException) {}
            if (!liveOn || paused || !claudeActive() || picker != null) continue
            try { frame(false, null) } catch (_: Exception) { try { Thread.sleep(1000) } catch (_: InterruptedException) {} }
        }
    }

    /** Снять область и отправить кадр: если картинка изменилась, раз в 10 с или принудительно. */
    private fun frame(force: Boolean, after: Any?) = synchronized(shotLock) {
        val full = capture() ?: throw IllegalStateException("система не дала снимок экрана")
        val g = geo()
        val a = Rect(g.area); a.intersect(0, 0, full.width, full.height)
        val w = maxOf(1, (a.width() * g.scale).toInt()); val h = maxOf(1, (a.height() * g.scale).toInt())
        val crop = Bitmap.createBitmap(full, a.left, a.top, a.width(), a.height())
        var img = if (w != a.width()) Bitmap.createScaledBitmap(crop, w, h, true) else crop
        // Скрытые зоны закрашиваются ещё на телефоне: в кадр они не попадают.
        val masks = Store.masks(this).mapNotNull { m ->
            val r = Rect(m); if (!r.intersect(g.area)) null
            else { val p1 = toImg(g, r.left, r.top); val p2 = toImg(g, r.right, r.bottom); Rect(p1[0], p1[1], p2[0], p2[1]) }
        }
        if (masks.isNotEmpty()) {
            img = img.copy(Bitmap.Config.ARGB_8888, true)
            val cv = Canvas(img)
            val black = Paint().apply { color = Color.BLACK }
            val tp = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = 0xFF888888.toInt(); textSize = 13f }
            masks.forEach { cv.drawRect(it, black); cv.drawText("скрыто", it.left + 4f, it.top + 16f, tp) }
        }

        val thumb = thumb(img)
        val now = System.currentTimeMillis()
        val changed = prevThumb?.let { diff(it, thumb) > 1.5 } ?: true
        if (!force && !changed && now - lastSent < 10_000) return@synchronized
        prevThumb = thumb; lastSent = now

        val out = ByteArrayOutputStream(); img.compress(Bitmap.CompressFormat.JPEG, quality, out)
        val meta = JSONObject().put("t", "frame").put("seq", ++seq)
            .put("w", w).put("h", h).put("scale", g.scale.toDouble())
            .put("area", JSONArray().put(g.area.left).put(g.area.top).put(g.area.right).put(g.area.bottom))
            .put("app", rootInActiveWindow?.packageName?.toString() ?: "")
            .put("live", liveOn).put("changed", changed)
        if (after != null) meta.put("after", after)
        meta.put("els", elements(g))
        if (masks.isNotEmpty()) meta.put("masks", JSONArray().apply { masks.forEach { put(JSONArray().put(it.left).put(it.top).put(it.right).put(it.bottom)) } })
        relay?.sendFrame(meta, out.toByteArray())
    }

    private fun thumb(b: Bitmap): IntArray {
        val t = Bitmap.createScaledBitmap(b, 24, 24, true)
        val px = IntArray(24 * 24); t.getPixels(px, 0, 24, 0, 0, 24, 24)
        return IntArray(px.size) { val c = px[it]; (Color.red(c) * 3 + Color.green(c) * 6 + Color.blue(c)) / 10 }
    }

    private fun diff(a: IntArray, b: IntArray): Double { var s = 0L; for (i in a.indices) s += abs(a[i] - b[i]); return s.toDouble() / a.size }

    /** Снимок всего экрана через спец. возможности (не чаще ~3 раз в секунду). */
    private fun capture(): Bitmap? {
        if (Build.VERSION.SDK_INT < 30) return captureOld()
        repeat(3) {
            var bmp: Bitmap? = null
            val latch = CountDownLatch(1)
            main.post {
                takeScreenshot(Display.DEFAULT_DISPLAY, mainExecutor, object : TakeScreenshotCallback {
                    override fun onSuccess(r: ScreenshotResult) {
                        try {
                            val hb = r.hardwareBuffer
                            bmp = Bitmap.wrapHardwareBuffer(hb, r.colorSpace)?.copy(Bitmap.Config.ARGB_8888, false)
                            hb.close()
                        } catch (_: Exception) {}
                        latch.countDown()
                    }
                    override fun onFailure(code: Int) { latch.countDown() }
                })
            }
            latch.await(6, TimeUnit.SECONDS)
            bmp?.let { return it }
            Thread.sleep(400)
        }
        return null
    }

    /** Android 8–10: кадр из системной записи экрана (разрешение спрашивается один раз). */
    private var askedAt = 0L
    private fun captureOld(): Bitmap? {
        CapService.inst?.grab()?.let { return it }
        if (CapService.inst == null && System.currentTimeMillis() - askedAt > 60_000) {
            askedAt = System.currentTimeMillis()
            main.post { CapService.request(this); addLine("Разрешите запись экрана, чтобы Claude видел область") }
        }
        // ждём первый кадр после разрешения
        repeat(20) { Thread.sleep(250); CapService.inst?.grab()?.let { return it } }
        return null
    }

    /** Элементы интерфейса внутри области: текст, рамка на кадре, можно ли нажать. */
    private fun elements(g: Geo): JSONArray {
        val arr = JSONArray(); val centers = mutableListOf<Point>()
        val r = Rect()
        val masks = Store.masks(this)
        fun walk(n: AccessibilityNodeInfo, depth: Int) {
            if (depth > 40 || centers.size >= 80 || !n.isVisibleToUser) return
            n.getBoundsInScreen(r)
            if (n.packageName != packageName && Rect.intersects(r, g.area) && r.width() > 2 && r.height() > 2 &&
                masks.none { Rect.intersects(it, r) }) {
                val label = (n.text ?: n.contentDescription ?: n.hintText)?.toString()?.trim()?.replace('\n', ' ')
                if (!label.isNullOrEmpty() || n.isClickable || n.isEditable) {
                    val c = Rect(r); c.intersect(g.area)
                    val p1 = toImg(g, c.left, c.top); val p2 = toImg(g, c.right, c.bottom)
                    val e = JSONObject().put("i", centers.size).put("b", JSONArray().put(p1[0]).put(p1[1]).put(p2[0]).put(p2[1]))
                    if (!label.isNullOrEmpty()) e.put("s", label.take(40))
                    if (n.isClickable) e.put("c", 1)
                    if (n.isEditable) e.put("e", 1)
                    if (n.isScrollable) e.put("sc", 1)
                    arr.put(e); centers.add(Point(c.centerX(), c.centerY()))
                }
            }
            for (i in 0 until n.childCount) n.getChild(i)?.let { walk(it, depth + 1) }
        }
        try { for (w in windows) w.root?.let { walk(it, 0) } } catch (_: Exception) {}
        lastEls = centers
        return arr
    }
}
