package ru.vsluh.kontrol

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.text.InputType
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.StyleSpan
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.inputmethod.EditorInfo
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject

/** Палитра в духе тёмной темы приложения Claude. */
object Pal {
    const val BG = 0xFF262624.toInt()        // фон панели
    const val DEEP = 0xFF1F1E1D.toInt()      // фон экранов
    const val SURFACE = 0xFF30302E.toInt()   // поле ввода, карточки
    const val STROKE = 0xFF3E3E3A.toInt()
    const val USER = 0xFF141413.toInt()      // пузырь пользователя
    const val TEXT = 0xFFF5F4EF.toInt()
    const val MUTED = 0xFFA6A39A.toInt()
    const val ACCENT = 0xFFD97757.toInt()    // терракотовый
    const val GREEN = 0xFF7BC68F.toInt()
    const val RED = 0xFFE5715F.toInt()
    const val GREY = 0xFF77756E.toInt()
}

/** История переписки (последние 60 сообщений). */
object ChatStore {
    data class Msg(val role: String, val text: String, val ts: Long, var read: Boolean = false)

    private fun p(c: Context) = c.getSharedPreferences("chat", Context.MODE_PRIVATE)

    fun load(c: Context): MutableList<Msg> {
        val a = try { JSONArray(p(c).getString("m", "[]")) } catch (_: Exception) { JSONArray() }
        return (0 until a.length()).map { val o = a.getJSONObject(it); Msg(o.getString("r"), o.getString("t"), o.getLong("ts"), o.optBoolean("rd")) }.toMutableList()
    }

    fun save(c: Context, list: List<Msg>) {
        val a = JSONArray()
        list.takeLast(60).forEach { a.put(JSONObject().put("r", it.role).put("t", it.text).put("ts", it.ts).put("rd", it.read)) }
        p(c).edit().putString("m", a.toString()).apply()
    }
}

/** Простейший markdown: **жирный**. */
fun md(s: String): CharSequence {
    val b = SpannableStringBuilder()
    var i = 0
    var bold = false
    var start = 0
    while (i < s.length) {
        if (s.startsWith("**", i)) {
            if (bold) b.setSpan(StyleSpan(Typeface.BOLD), start, b.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE) else start = b.length
            bold = !bold; i += 2
        } else { b.append(s[i]); i++ }
    }
    return b
}

/**
 * Окно чата поверх приложений: шапка со статусом, лента сообщений, «Claude думает…», поле ввода.
 */
@SuppressLint("ViewConstructor", "ClickableViewAccessibility", "SetTextI18n")
class ChatPanel(
    c: Context,
    private val onSend: (String) -> Unit,
    private val onDrag: (Int, Int, Boolean) -> Unit,   // dx, dy, конец перетаскивания
    private val onInputFocus: (Boolean) -> Unit,
    onArea: () -> Unit,
    onMask: () -> Unit,
    onLive: () -> Unit,
    onPause: () -> Unit,
    onClear: () -> Unit,
    onOpenClaude: () -> Unit,
    onClose: () -> Unit,
) : LinearLayout(c) {

    private val msgs = ChatStore.load(c)
    private val list = LinearLayout(c).apply { orientation = VERTICAL; setPadding(dp(14), dp(6), dp(14), dp(6)) }
    private val scroll = ScrollView(c).apply { addView(list); isVerticalScrollBarEnabled = false }
    private val dot = View(c)
    private val subtitle = TextView(c)
    private val typing = TextView(c)
    val input = EditText(c)
    private val liveChip: TextView
    private val pauseChip: TextView
    private var dots = 0
    private var typingOn = false

    init {
        orientation = VERTICAL
        background = GradientDrawable().apply { cornerRadius = dp(22).toFloat(); setColor(Pal.BG); setStroke(dp(1), Pal.STROKE) }
        elevation = dp(10).toFloat()

        // Шапка: тянется за неё — окно перемещается
        val head = LinearLayout(c).apply { orientation = HORIZONTAL; gravity = Gravity.CENTER_VERTICAL; setPadding(dp(16), dp(12), dp(8), dp(6)) }
        dot.background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Pal.GREY) }
        head.addView(dot, LayoutParams(dp(9), dp(9)).apply { rightMargin = dp(10) })
        val titles = LinearLayout(c).apply { orientation = VERTICAL }
        titles.addView(TextView(c).apply { text = "Claude"; setTextColor(Pal.TEXT); textSize = 17f; typeface = Typeface.create("serif", Typeface.NORMAL) })
        subtitle.setTextColor(Pal.MUTED); subtitle.textSize = 12f
        titles.addView(subtitle)
        head.addView(titles, LayoutParams(0, LayoutParams.WRAP_CONTENT, 1f))
        head.addView(icon("✕") { onClose() })
        addView(head)
        var sx = 0f; var sy = 0f
        head.setOnTouchListener { _, e ->
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> { sx = e.rawX; sy = e.rawY }
                MotionEvent.ACTION_MOVE -> { onDrag((e.rawX - sx).toInt(), (e.rawY - sy).toInt(), false); sx = e.rawX; sy = e.rawY }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> onDrag(0, 0, true)
            }
            true
        }

        // Кнопки управления
        val tools = LinearLayout(c).apply { orientation = HORIZONTAL; setPadding(dp(12), 0, dp(12), dp(6)) }
        liveChip = pill("Эфир") { onLive() }
        pauseChip = pill("Пауза") { onPause() }
        listOf(pill("Область") { onArea() }, pill("Скрыть") { onMask() }, liveChip, pauseChip, pill("Стереть") { onClear() }).forEach {
            tools.addView(it, LayoutParams(LayoutParams.WRAP_CONTENT, LayoutParams.WRAP_CONTENT).apply { rightMargin = dp(6) })
        }
        val hs = android.widget.HorizontalScrollView(c).apply { isHorizontalScrollBarEnabled = false; addView(tools) }
        addView(hs)
        addView(View(c).apply { setBackgroundColor(Pal.STROKE) }, LayoutParams(LayoutParams.MATCH_PARENT, 1))

        // Лента
        addView(scroll, LayoutParams(LayoutParams.MATCH_PARENT, dp(300)))
        typing.setTextColor(Pal.MUTED); typing.textSize = 13f; typing.setPadding(dp(16), 0, dp(16), dp(4)); typing.visibility = GONE
        addView(typing)

        // Поле ввода, как в приложении Claude
        val bar = LinearLayout(c).apply {
            orientation = HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(6), dp(4), dp(6), dp(4))
            background = GradientDrawable().apply { cornerRadius = dp(24).toFloat(); setColor(Pal.SURFACE); setStroke(dp(1), Pal.STROKE) }
        }
        bar.addView(TextView(c).apply {
            text = "⧉"; textSize = 16f; setTextColor(Pal.MUTED); gravity = Gravity.CENTER
            contentDescription = "Открыть Claude"
            setOnClickListener { onOpenClaude() }
        }, LayoutParams(dp(36), dp(36)))
        input.apply {
            hint = "Напишите Claude…"; setHintTextColor(Pal.GREY); setTextColor(Pal.TEXT); textSize = 15f
            background = null; maxLines = 4
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES or InputType.TYPE_TEXT_FLAG_MULTI_LINE
            imeOptions = EditorInfo.IME_ACTION_SEND
            setPadding(dp(6), dp(8), dp(6), dp(8))
            setOnTouchListener { _, e -> if (e.action == MotionEvent.ACTION_DOWN) onInputFocus(true); false }
            setOnEditorActionListener { _, id, _ -> if (id == EditorInfo.IME_ACTION_SEND) { send(); true } else false }
        }
        bar.addView(input, LayoutParams(0, LayoutParams.WRAP_CONTENT, 1f))
        bar.addView(TextView(c).apply {
            text = "↑"; textSize = 18f; setTextColor(Color.WHITE); gravity = Gravity.CENTER; typeface = Typeface.DEFAULT_BOLD
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Pal.ACCENT) }
            contentDescription = "Отправить"
            setOnClickListener { send() }
        }, LayoutParams(dp(34), dp(34)))
        addView(bar, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT).apply { setMargins(dp(10), dp(4), dp(10), dp(4)) })
        addView(TextView(c).apply {
            text = "Открыть Claude и вставить /controle"; textSize = 11f; setTextColor(Pal.GREY); gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(10)); setOnClickListener { onOpenClaude() }
        })

        if (msgs.isEmpty()) msgs.add(ChatStore.Msg("claude", "Привет! Выделите область кнопкой «Область», затем нажмите ⧉: команда для подключения скопируется. Вставьте её в чат Claude Code.", System.currentTimeMillis(), true))
        render()
    }

    private fun icon(s: String, f: () -> Unit) = TextView(context).apply {
        text = s; textSize = 16f; setTextColor(Pal.MUTED); gravity = Gravity.CENTER
        setOnClickListener { f() }
        layoutParams = LayoutParams(dp(40), dp(40))
    }

    private fun pill(s: String, f: () -> Unit) = TextView(context).apply {
        text = s; textSize = 13f; setTextColor(Pal.TEXT); gravity = Gravity.CENTER
        setPadding(dp(12), dp(6), dp(12), dp(6))
        background = GradientDrawable().apply { cornerRadius = dp(16).toFloat(); setColor(Pal.SURFACE); setStroke(dp(1), Pal.STROKE) }
        setOnClickListener { f() }
    }

    private fun send() {
        val s = input.text.toString().trim()
        if (s.isEmpty()) return
        input.setText("")
        add("user", s)
        onSend(s)
        onInputFocus(false)
    }

    fun add(role: String, text: String) {
        if (role == "claude") { msgs.forEach { it.read = true }; setTyping(false) }
        msgs.add(ChatStore.Msg(role, text, System.currentTimeMillis(), role != "user"))
        while (msgs.size > 60) msgs.removeAt(0)
        ChatStore.save(context, msgs)
        render()
    }

    /** Claude получил сообщения — ✓✓ и «думает…». */
    fun markRead() {
        msgs.forEach { it.read = true }; ChatStore.save(context, msgs); render(); setTyping(true)
    }

    fun setTyping(on: Boolean) {
        typingOn = on
        typing.visibility = if (on) VISIBLE else GONE
        if (on) tick()
    }

    private fun tick() {
        if (!typingOn) return
        dots = (dots + 1) % 4
        typing.text = "Claude думает" + ".".repeat(dots)
        postDelayed({ tick() }, 450)
    }

    fun setStatus(text: String, color: Int, live: Boolean, paused: Boolean) {
        subtitle.text = text
        (dot.background as GradientDrawable).setColor(color)
        liveChip.text = if (live) "Эфир ●" else "Эфир ○"
        pauseChip.text = if (paused) "Разрешить" else "Пауза"
        (pauseChip.background as GradientDrawable).setColor(if (paused) Pal.RED else Pal.SURFACE)
    }

    fun clearHistory() { msgs.clear(); ChatStore.save(context, msgs); render() }

    private fun render() {
        list.removeAllViews()
        val c = context
        for (m in msgs) {
            when (m.role) {
                "user" -> {
                    val box = LinearLayout(c).apply { orientation = VERTICAL; gravity = Gravity.END }
                    box.addView(TextView(c).apply {
                        text = m.text; setTextColor(Pal.TEXT); textSize = 15f
                        setPadding(dp(14), dp(9), dp(14), dp(9))
                        background = GradientDrawable().apply { cornerRadius = dp(18).toFloat(); setColor(Pal.USER) }
                    }, LayoutParams(LayoutParams.WRAP_CONTENT, LayoutParams.WRAP_CONTENT).apply { leftMargin = dp(40); gravity = Gravity.END })
                    box.addView(TextView(c).apply { text = if (m.read) "✓✓ прочитано" else "✓ отправлено"; textSize = 10f; setTextColor(if (m.read) Pal.ACCENT else Pal.GREY); setPadding(0, dp(2), dp(6), 0) },
                        LayoutParams(LayoutParams.WRAP_CONTENT, LayoutParams.WRAP_CONTENT).apply { gravity = Gravity.END })
                    list.addView(box, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT).apply { topMargin = dp(8) })
                }
                "system" -> list.addView(TextView(c).apply {
                    text = m.text; setTextColor(Pal.GREY); textSize = 12f; gravity = Gravity.CENTER
                }, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT).apply { topMargin = dp(8) })
                else -> {
                    val row = LinearLayout(c).apply { orientation = HORIZONTAL }
                    row.addView(TextView(c).apply { text = "✦"; setTextColor(Pal.ACCENT); textSize = 14f; setPadding(0, dp(1), dp(8), 0) })
                    row.addView(TextView(c).apply { text = md(m.text); setTextColor(Pal.TEXT); textSize = 15f; setLineSpacing(0f, 1.15f) },
                        LayoutParams(0, LayoutParams.WRAP_CONTENT, 1f))
                    list.addView(row, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT).apply { topMargin = dp(10) })
                }
            }
        }
        scroll.post { scroll.fullScroll(View.FOCUS_DOWN) }
    }
}

/** Свёрнутое состояние: круглая кнопка со статусом и счётчиком новых ответов. */
@SuppressLint("ViewConstructor")
class Bubble(c: Context) : FrameLayout(c) {
    private val circle = TextView(c).apply {
        text = "✦"; textSize = 22f; gravity = Gravity.CENTER; setTextColor(Color.WHITE)
        background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Pal.ACCENT) }
        elevation = dp(6).toFloat()
    }
    private val badge = TextView(c).apply {
        textSize = 11f; setTextColor(Color.WHITE); gravity = Gravity.CENTER; typeface = Typeface.DEFAULT_BOLD
        background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Pal.RED) }
        elevation = dp(7).toFloat(); visibility = GONE
    }
    private val ring = View(c).apply { visibility = GONE }
    var unread = 0; set(v) { field = v; badge.visibility = if (v > 0) VISIBLE else GONE; badge.text = "$v" }

    init {
        addView(ring, LayoutParams(dp(60), dp(60), Gravity.CENTER))
        addView(circle, LayoutParams(dp(52), dp(52), Gravity.CENTER))
        addView(badge, LayoutParams(dp(20), dp(20), Gravity.TOP or Gravity.END))
    }

    fun setState(color: Int, live: Boolean) {
        (circle.background as GradientDrawable).setColor(color)
        ring.visibility = if (live) VISIBLE else GONE
        ring.background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setStroke(dp(2), Pal.GREEN) }
    }
}
