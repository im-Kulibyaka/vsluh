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
    private lateinit var menu: LinearLayout
    private lateinit var menuLp: WindowManager.LayoutParams
    private lateinit var bubble: TextView
    private lateinit var status: TextView
    private lateinit var panel: LinearLayout
    private lateinit var log: TextView
    private lateinit var input: EditText
    private lateinit var liveBtn: TextView
    private lateinit var pauseBtn: TextView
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
        wm.addView(board, fullLp(false))
    }

    @SuppressLint("ClickableViewAccessibility", "SetTextI18n")
    private fun buildMenu() {
        val c = this
        menu = LinearLayout(c).apply { orientation = LinearLayout.VERTICAL; setPadding(dp(6), dp(6), dp(6), dp(6)) }
        val head = LinearLayout(c).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        bubble = TextView(c).apply {
            text = "◎"; textSize = 22f; gravity = Gravity.CENTER; setTextColor(Color.BLACK)
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(ACCENT) }
            elevation = dp(4).toFloat()
        }
        head.addView(bubble, LinearLayout.LayoutParams(dp(48), dp(48)))
        status = TextView(c).apply { setTextColor(Color.WHITE); textSize = 13f; setPadding(dp(10), 0, dp(6), 0) }
        head.addView(status)
        menu.addView(head)

        panel = LinearLayout(c).apply { orientation = LinearLayout.VERTICAL; setPadding(0, dp(6), 0, 0); visibility = View.GONE }
        fun row(vararg v: View) = LinearLayout(c).apply {
            orientation = LinearLayout.HORIZONTAL
            v.forEach { addView(it, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply { setMargins(dp(3), dp(3), dp(3), dp(3)) }) }
        }
        pauseBtn = chip("Пауза") { setPaused(!paused) }
        liveBtn = chip("Эфир: вкл") { setLive(!liveOn) }
        panel.addView(row(chip("Область") { pickArea() }, liveBtn, pauseBtn))
        panel.addView(row(chip("Стереть") { board.clearInk() }, chip("Claude", 0xFF6B4FBB.toInt()) { openClaude() }))
        log = TextView(c).apply {
            setTextColor(0xFFE8E4F5.toInt()); textSize = 13f; maxLines = 7
            setPadding(dp(6), dp(6), dp(6), dp(6))
            text = "Нажмите «Claude»: команда «${Store.command(c)}» скопируется. Вставьте её в чат Claude Code."
        }
        panel.addView(log, LinearLayout.LayoutParams(dp(260), LinearLayout.LayoutParams.WRAP_CONTENT))
        input = EditText(c).apply {
            hint = "Сообщение для Claude"; setHintTextColor(0xFF9A93B5.toInt()); setTextColor(Color.WHITE); textSize = 14f
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
            imeOptions = EditorInfo.IME_ACTION_SEND
            background = GradientDrawable().apply { cornerRadius = dp(8).toFloat(); setColor(0xFF2B2740.toInt()) }
            setPadding(dp(10), dp(8), dp(10), dp(8))
            setOnTouchListener { _, e -> if (e.action == MotionEvent.ACTION_DOWN) setMenuFocusable(true); false }
            setOnEditorActionListener { _, id, _ -> if (id == EditorInfo.IME_ACTION_SEND) { sendChat(); true } else false }
        }
        val inRow = LinearLayout(c).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        inRow.addView(input, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply { setMargins(dp(3), dp(3), dp(3), dp(3)) })
        inRow.addView(chip("➤", ACCENT) { sendChat() })
        panel.addView(inRow, LinearLayout.LayoutParams(dp(260), LinearLayout.LayoutParams.WRAP_CONTENT))
        menu.addView(panel)

        val pos = Store.menuPos(this)
        menuLp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT, WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply { gravity = Gravity.TOP or Gravity.START; x = pos[0]; y = pos[1] }

        // Пузырь: тап — развернуть/свернуть, перетаскивание — переместить меню.
        var dx = 0f; var dy = 0f; var sx = 0; var sy = 0; var moved = false
        bubble.setOnTouchListener { _, e ->
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> { dx = e.rawX; dy = e.rawY; sx = menuLp.x; sy = menuLp.y; moved = false }
                MotionEvent.ACTION_MOVE -> {
                    val mx = e.rawX - dx; val my = e.rawY - dy
                    if (abs(mx) + abs(my) > dp(8)) moved = true
                    if (moved) { menuLp.x = sx + mx.toInt(); menuLp.y = sy + my.toInt(); wm.updateViewLayout(menu, menuLp) }
                }
                MotionEvent.ACTION_UP -> if (moved) Store.setMenuPos(this, menuLp.x, menuLp.y) else toggleMenu()
            }
            true
        }
        wm.addView(menu, menuLp)
        refresh()
    }

    private fun toggleMenu(open: Boolean = panel.visibility != View.VISIBLE) {
        panel.visibility = if (open) View.VISIBLE else View.GONE
        if (!open) setMenuFocusable(false)
        refresh()
    }

    private fun setMenuFocusable(f: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE
        val want = if (f) menuLp.flags and flag.inv() else menuLp.flags or flag
        if (want != menuLp.flags) { menuLp.flags = want; wm.updateViewLayout(menu, menuLp) }
        val imm = getSystemService(INPUT_METHOD_SERVICE) as InputMethodManager
        if (f) { input.requestFocus(); input.post { imm.showSoftInput(input, 0) } }
        else imm.hideSoftInputFromWindow(input.windowToken, 0)
    }

    fun setMenuShown(show: Boolean) = main.post {
        menuShown = show
        menu.visibility = if (show) View.VISIBLE else View.GONE
    }
    fun isMenuShown() = menuShown

    @SuppressLint("SetTextI18n")
    private fun refresh() {
        if (!::bubble.isInitialized) return
        val active = claudeActive()
        val col = when { paused -> 0xFFE05A5A.toInt(); !online -> 0xFF8A8799.toInt(); active -> 0xFF5AD08A.toInt(); else -> ACCENT }
        (bubble.background as GradientDrawable).setColor(col)
        bubble.text = if (active && liveOn && !paused) "●" else "◎"
        val open = panel.visibility == View.VISIBLE
        status.visibility = if (open) View.VISIBLE else View.GONE
        status.text = "Код ${Store.code(this)}\n" + when {
            paused -> "пауза: Claude не видит и не управляет"
            active && liveOn -> "Claude подключён · эфир идёт"
            active -> "Claude подключён · эфир выключен"
            else -> stateText
        }
        pauseBtn.text = if (paused) "Разрешить" else "Пауза"
        liveBtn.text = if (liveOn) "Эфир: вкл" else "Эфир: выкл"
        menu.background = if (open) GradientDrawable().apply { cornerRadius = dp(16).toFloat(); setColor(PANEL) } else null
    }

    private fun addLine(s: String) = main.post {
        lines.addLast(s); while (lines.size > 20) lines.removeFirst()
        log.text = lines.joinToString("\n")
    }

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

    private fun sendChat() {
        val s = input.text.toString().trim()
        if (s.isEmpty()) return
        relay?.send(JSONObject().put("t", "msg").put("s", s))
        addLine("Вы: $s")
        input.setText("")
        setMenuFocusable(false)
    }

    fun openClaude() {
        val cm = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        cm.setPrimaryClip(ClipData.newPlainText("controle", Store.command(this)))
        Toast.makeText(this, "Скопировано: ${Store.command(this)}", Toast.LENGTH_LONG).show()
        val i = packageManager.getLaunchIntentForPackage(CLAUDE_PKG)
            ?: Intent(Intent.ACTION_VIEW, Uri.parse("https://claude.ai/code"))
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try { startActivity(i) } catch (_: Exception) {}
        toggleMenu(false)
    }

    // ---------- выбор области ----------

    private fun closePicker() {
        picker?.let { try { wm.removeView(it) } catch (_: Exception) {} }
        picker = null
        menu.visibility = if (menuShown) View.VISIBLE else View.GONE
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
                    addLine("Claude: " + o.optString("s").ifEmpty { "подключился" })
                    relay?.send(info(id)); prevThumb = null; return
                }
                "ping" -> { return }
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
                    if (a != "shot") runOne(o)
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
        addLine("Claude: $s")
        main.post { if (panel.visibility != View.VISIBLE) toggleMenu(true) }
    }

    private fun info(id: Any?): JSONObject {
        val g = geo(); val s = screen()
        return JSONObject().put("t", "info").put("id", id ?: JSONObject.NULL)
            .put("ver", "2.1")
            .put("screen", JSONArray().put(s.width()).put(s.height()))
            .put("area", JSONArray().put(g.area.left).put(g.area.top).put(g.area.right).put(g.area.bottom))
            .put("areaSet", Store.area(this) != null)
            .put("paused", paused).put("live", liveOn).put("fps", fps).put("max", maxSide)
    }

    // ---------- жесты ----------

    private fun tap(p: PointF, ms: Long) {
        gesture(GestureDescription.Builder().addStroke(GestureDescription.StrokeDescription(pathOf(listOf(p)), 0, ms.coerceIn(1, 10000))).build())
        main.post { board.ink(listOf(listOf(p)), 0xAA5AD08A.toInt(), dp(5).toFloat(), 700) }
    }

    private fun stroke(p: List<PointF>, msGiven: Long) {
        val ms = if (msGiven > 0) msGiven else (lengthOf(p) / 1.2).toLong().coerceIn(80, 8000)
        gesture(GestureDescription.Builder().addStroke(GestureDescription.StrokeDescription(pathOf(p), 0, ms.coerceIn(1, 20000))).build())
        main.post { board.ink(listOf(p), 0x995AD08A.toInt(), dp(3).toFloat(), 1200) }
    }

    private fun drag(p: List<PointF>, hold: Long, ms: Long) {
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
        val img = if (w != a.width()) Bitmap.createScaledBitmap(crop, w, h, true) else crop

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
        fun walk(n: AccessibilityNodeInfo, depth: Int) {
            if (depth > 40 || centers.size >= 80 || !n.isVisibleToUser) return
            n.getBoundsInScreen(r)
            if (n.packageName != packageName && Rect.intersects(r, g.area) && r.width() > 2 && r.height() > 2) {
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
