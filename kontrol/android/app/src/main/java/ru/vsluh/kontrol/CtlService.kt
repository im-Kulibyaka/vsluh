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
    private var picker: View? = null
    private var menuShown = true

    @Volatile var online = false; private set
    @Volatile var stateText = "подключение…"; private set
    @Volatile private var claudeAt = 0L
    @Volatile var paused = false; private set
    private val lines = ArrayDeque<String>()

    // Последний снимок: элементы интерфейса (центры в координатах экрана).
    private var lastEls: List<Point> = emptyList()
    private var lastMax = 1000
    private var shotNo = 0

    // ---------- жизненный цикл ----------

    override fun onServiceConnected() {
        inst = this
        wm = getSystemService(WINDOW_SERVICE) as WindowManager
        buildBoard()
        buildMenu()
        restartRelay()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {}
    override fun onInterrupt() {}

    override fun onDestroy() {
        relay?.stop(); relay = null
        inst = null
        try { wm.removeView(board) } catch (_: Exception) {}
        try { wm.removeView(menu) } catch (_: Exception) {}
        picker?.let { try { wm.removeView(it) } catch (_: Exception) {} }
        super.onDestroy()
    }

    override fun onUnbind(intent: Intent?): Boolean { inst = null; relay?.stop(); return super.onUnbind(intent) }

    fun restartRelay() {
        relay?.stop()
        online = false; claudeAt = 0
        relay = Relay(Store.server(this), Store.code(this), ::onCommand) { ok, text ->
            online = ok; stateText = text; main.post { refresh() }
        }.also { it.start() }
        main.post { refresh() }
    }

    // ---------- окна поверх приложений ----------

    private fun fullLp(touchable: Boolean) = WindowManager.LayoutParams(
        WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT,
        WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
        WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            (if (touchable) 0 else WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE),
        PixelFormat.TRANSLUCENT
    ).apply {
        layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        gravity = Gravity.TOP or Gravity.START
    }

    private fun buildBoard() {
        board = Board(this)
        board.area = Store.area(this)
        board.markers = Store.markers(this)
        wm.addView(board, fullLp(false))
    }

    @SuppressLint("ClickableViewAccessibility", "SetTextI18n")
    private fun buildMenu() {
        val c = this
        menu = LinearLayout(c).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(6), dp(6), dp(6), dp(6))
        }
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
        lateinit var pauseBtn: TextView
        pauseBtn = chip("Пауза") { setPaused(!paused); pauseBtn.text = if (paused) "Разрешить" else "Пауза" }
        panel.addView(row(chip("Область") { pickArea() }, chip("Кнопки") { pickMarkers() }, chip("Снимок") { worker.execute { safeShot(null) } }))
        panel.addView(row(pauseBtn, chip("Стереть") { board.clearInk() }, chip("Claude", 0xFF6B4FBB.toInt()) { openClaude() }))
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

    /** Показать/скрыть меню из главного окна приложения. */
    fun setMenuShown(show: Boolean) = main.post {
        menuShown = show
        menu.visibility = if (show) View.VISIBLE else View.GONE
    }
    fun isMenuShown() = menuShown

    @SuppressLint("SetTextI18n")
    private fun refresh() {
        if (!::bubble.isInitialized) return
        val active = System.currentTimeMillis() - claudeAt < 5 * 60_000
        val col = when { paused -> 0xFFE05A5A.toInt(); !online -> 0xFF8A8799.toInt(); active -> 0xFF5AD08A.toInt(); else -> ACCENT }
        (bubble.background as GradientDrawable).setColor(col)
        val open = panel.visibility == View.VISIBLE
        status.visibility = if (open) View.VISIBLE else View.GONE
        status.text = "Код ${Store.code(this)}\n" + when {
            paused -> "пауза: управление запрещено"
            active -> "Claude подключён"
            else -> stateText
        }
        menu.background = if (open) GradientDrawable().apply { cornerRadius = dp(16).toFloat(); setColor(PANEL) } else null
    }

    private fun addLine(s: String) = main.post {
        lines.addLast(s); while (lines.size > 20) lines.removeFirst()
        log.text = lines.joinToString("\n")
    }

    private fun setPaused(p: Boolean) {
        paused = p; refresh()
        relay?.send(JSONObject().put("t", "state").put("paused", p))
        addLine(if (p) "Управление на паузе" else "Управление разрешено")
    }

    private fun sendChat() {
        val s = input.text.toString().trim()
        if (s.isEmpty()) return
        relay?.send(JSONObject().put("t", "msg").put("s", s).put("ts", System.currentTimeMillis() / 1000))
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

    // ---------- выбор области и кнопок ----------

    private fun showPicker(v: View) {
        closePicker()
        picker = v
        menu.visibility = View.GONE
        wm.addView(v, fullLp(true))
    }

    private fun closePicker() {
        picker?.let { try { wm.removeView(it) } catch (_: Exception) {} }
        picker = null
        menu.visibility = if (menuShown) View.VISIBLE else View.GONE
    }

    fun pickArea() = main.post {
        showPicker(AreaPicker(this, Store.area(this), { r ->
            Store.setArea(this, r); board.area = r; board.invalidate(); closePicker()
            addLine(if (r == null) "Область: весь экран" else "Область: ${r.width()}×${r.height()}")
            relay?.send(info(null))
        }, { closePicker() }))
    }

    fun pickMarkers() = main.post {
        showPicker(MarkerPicker(this, Store.markers(this), Store.area(this), { m ->
            Store.setMarkers(this, m); board.markers = m; board.invalidate(); closePicker()
            addLine("Отмечено кнопок: ${m.size}")
            relay?.send(info(null))
        }, { closePicker() }))
    }

    // ---------- геометрия ----------

    private fun screen(): Rect = wm.currentWindowMetrics.bounds

    private class Geo(val area: Rect, val scale: Float)

    private fun geo(): Geo {
        val s = screen()
        val a = Store.area(this)?.let { Rect(it) }?.takeIf { it.intersect(s) && it.width() > 4 && it.height() > 4 } ?: Rect(s)
        val scale = minOf(1f, lastMax.toFloat() / maxOf(a.width(), a.height()))
        return Geo(a, scale)
    }

    /** Координаты на снимке → точка экрана (внутри выбранной области). */
    private fun toScreen(g: Geo, x: Double, y: Double): PointF {
        val px = (g.area.left + x / g.scale).toFloat().coerceIn(g.area.left.toFloat(), g.area.right - 1f)
        val py = (g.area.top + y / g.scale).toFloat().coerceIn(g.area.top.toFloat(), g.area.bottom - 1f)
        return PointF(px, py)
    }

    private fun toImg(g: Geo, x: Int, y: Int) = intArrayOf(((x - g.area.left) * g.scale).toInt(), ((y - g.area.top) * g.scale).toInt())

    private fun strokes(g: Geo, arr: JSONArray): List<List<PointF>> = (0 until arr.length()).map { i ->
        val s = arr.getJSONArray(i)
        (0 until s.length()).map { j -> val p = s.getJSONArray(j); toScreen(g, p.getDouble(0), p.getDouble(1)) }
    }

    // ---------- команды от Claude ----------

    private fun onCommand(o: JSONObject) {
        claudeAt = System.currentTimeMillis()
        main.post { refresh() }
        worker.execute { handle(o) }
    }

    private fun handle(o: JSONObject) {
        val a = o.optString("a")
        val ack = JSONObject().put("t", "ack").put("id", o.opt("id") ?: JSONObject.NULL).put("a", a)
        try {
            when (a) {
                "hello" -> {
                    addLine("Claude: " + o.optString("s").ifEmpty { "подключился" })
                    relay?.send(info(o.opt("id"))); return
                }
                "say" -> { say(o.optString("s")) }
                else -> {
                    if (paused) throw IllegalStateException("paused: пользователь поставил паузу")
                    if (a != "shot") runOne(o)
                }
            }
            ack.put("ok", true)
        } catch (e: Exception) {
            ack.put("ok", false).put("err", e.message ?: e.javaClass.simpleName)
        }
        val wantShot = (a == "shot" || o.optBoolean("shot")) && !paused
        if (wantShot && ack.optBoolean("ok")) {
            if (a != "shot") Thread.sleep(o.optLong("delay", 600).coerceIn(0, 10000))
            safeShot(o, ack)
        } else relay?.send(ack)
    }

    private fun runOne(o: JSONObject) {
        val g = geo()
        when (val a = o.optString("a")) {
            "tap" -> { val p = toScreen(g, o.getDouble("x"), o.getDouble("y")); tap(p, 60) }
            "long" -> { val p = toScreen(g, o.getDouble("x"), o.getDouble("y")); tap(p, o.optLong("ms", 700)) }
            "swipe" -> {
                val p1 = toScreen(g, o.getDouble("x1"), o.getDouble("y1"))
                val p2 = toScreen(g, o.getDouble("x2"), o.getDouble("y2"))
                stroke(listOf(p1, p2), o.optLong("ms", 300))
            }
            "draw" -> {
                val list = strokes(g, o.getJSONArray("strokes"))
                for (s in list) { if (s.size == 1) tap(s[0], 50) else stroke(s, o.optLong("ms", 0)); Thread.sleep(40) }
            }
            "ink" -> {
                val list = strokes(g, o.getJSONArray("strokes"))
                val col = try { Color.parseColor(o.optString("color", "#FF3B30")) } catch (_: Exception) { Color.RED }
                val w = dp(o.optInt("w", 4)).toFloat()
                main.post { board.ink(list, col, w) }
            }
            "clear" -> main.post { board.clearInk() }
            "press" -> {
                val m = Store.markers(this); val n = o.getInt("n")
                if (n < 1 || n > m.size) throw IllegalArgumentException("нет кнопки №$n (отмечено ${m.size})")
                tap(PointF(m[n - 1][0].toFloat(), m[n - 1][1].toFloat()), 60)
            }
            "click" -> {
                val i = o.getInt("i")
                val p = lastEls.getOrNull(i) ?: throw IllegalArgumentException("нет элемента $i — сделайте новый снимок")
                tap(PointF(p.x.toFloat(), p.y.toFloat()), 60)
            }
            "text" -> setText(o.getString("s"), o.optBoolean("append"))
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
            .put("ver", "1.0")
            .put("screen", JSONArray().put(s.width()).put(s.height()))
            .put("area", JSONArray().put(g.area.left).put(g.area.top).put(g.area.right).put(g.area.bottom))
            .put("areaSet", Store.area(this) != null)
            .put("markers", Store.markers(this).size)
            .put("paused", paused)
    }

    // ---------- жесты ----------

    private fun tap(p: PointF, ms: Long) {
        val path = Path().apply { moveTo(p.x, p.y) }
        gesture(GestureDescription.Builder().addStroke(GestureDescription.StrokeDescription(path, 0, ms.coerceIn(1, 10000))).build())
        main.post { board.ink(listOf(listOf(p)), 0xAA5AD08A.toInt(), dp(5).toFloat(), 700) }
    }

    private fun stroke(pts: List<PointF>, msGiven: Long) {
        val path = Path().apply { moveTo(pts[0].x, pts[0].y); for (i in 1 until pts.size) lineTo(pts[i].x, pts[i].y) }
        var len = 0.0
        for (i in 1 until pts.size) len += hypot((pts[i].x - pts[i - 1].x).toDouble(), (pts[i].y - pts[i - 1].y).toDouble())
        val ms = if (msGiven > 0) msGiven else (len / 1.2).toLong().coerceIn(80, 8000)
        gesture(GestureDescription.Builder().addStroke(GestureDescription.StrokeDescription(path, 0, ms.coerceIn(1, 20000))).build())
        main.post { board.ink(listOf(pts), 0x995AD08A.toInt(), dp(3).toFloat(), 1200) }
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

    private fun setText(s: String, append: Boolean) {
        var node: AccessibilityNodeInfo? = null
        for (w in windows) { node = w.root?.findFocus(AccessibilityNodeInfo.FOCUS_INPUT); if (node != null && node.packageName != packageName) break; node = null }
        node ?: throw IllegalStateException("нет поля ввода в фокусе — сначала нажмите на поле")
        val text = if (append) (node.text?.toString() ?: "") + s else s
        val b = Bundle().apply { putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, text) }
        if (!node.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, b)) throw IllegalStateException("поле не принимает текст")
    }

    // ---------- снимок области ----------

    private fun safeShot(o: JSONObject?, ack: JSONObject? = null) {
        try { shot(o, ack) } catch (e: Exception) {
            relay?.send((ack ?: JSONObject().put("t", "ack").put("a", "shot")).put("ok", false).put("err", "снимок: " + (e.message ?: "")))
        }
    }

    private fun shot(o: JSONObject?, ack: JSONObject?) {
        if (paused) throw IllegalStateException("paused")
        o?.optInt("max", 0)?.takeIf { it in 200..2400 }?.let { lastMax = it }
        val q = o?.optInt("q", 70)?.coerceIn(20, 95) ?: 70
        val full = capture() ?: throw IllegalStateException("система не дала снимок экрана")
        val g = geo()
        val a = Rect(g.area); a.intersect(0, 0, full.width, full.height)
        val w = maxOf(1, (a.width() * g.scale).toInt()); val h = maxOf(1, (a.height() * g.scale).toInt())
        val crop = Bitmap.createBitmap(full, a.left, a.top, a.width(), a.height())
        val img = if (w != a.width()) Bitmap.createScaledBitmap(crop, w, h, true) else crop
        val out = ByteArrayOutputStream(); img.compress(Bitmap.CompressFormat.JPEG, q, out)

        val meta = JSONObject().put("t", "shot").put("sid", "${System.currentTimeMillis() / 1000}-${++shotNo}")
            .put("w", w).put("h", h).put("scale", g.scale.toDouble())
            .put("area", JSONArray().put(g.area.left).put(g.area.top).put(g.area.right).put(g.area.bottom))
            .put("paused", paused)
            .put("app", rootInActiveWindow?.packageName?.toString() ?: "")
        ack?.let { meta.put("ack", it) }
        val mk = JSONArray()
        Store.markers(this).forEachIndexed { i, m ->
            if (g.area.contains(m[0], m[1])) { val p = toImg(g, m[0], m[1]); mk.put(JSONArray().put(i + 1).put(p[0]).put(p[1])) }
        }
        meta.put("markers", mk)
        meta.put("els", elements(g))
        relay?.sendShot(out.toByteArray(), meta)
    }

    /** Снимок всего экрана (меню и рисунки на миг прячутся, чтобы не попасть в кадр). */
    private fun capture(): Bitmap? {
        repeat(4) {
            var bmp: Bitmap? = null
            val latch = CountDownLatch(1)
            main.post {
                board.alpha = 0f; menu.alpha = 0f
                main.postDelayed({
                    takeScreenshot(Display.DEFAULT_DISPLAY, mainExecutor, object : TakeScreenshotCallback {
                        override fun onSuccess(r: ScreenshotResult) {
                            board.alpha = 1f; menu.alpha = 1f
                            try {
                                val hb = r.hardwareBuffer
                                bmp = Bitmap.wrapHardwareBuffer(hb, r.colorSpace)?.copy(Bitmap.Config.ARGB_8888, false)
                                hb.close()
                            } catch (_: Exception) {}
                            latch.countDown()
                        }
                        override fun onFailure(code: Int) { board.alpha = 1f; menu.alpha = 1f; latch.countDown() }
                    })
                }, 120)
            }
            latch.await(6, TimeUnit.SECONDS)
            bmp?.let { return it }
            Thread.sleep(450) // система разрешает снимок не чаще ~3 раз в секунду
        }
        return null
    }

    /** Элементы интерфейса внутри области: текст, рамка на снимке, можно ли нажать. */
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
