package ru.vsluh.kontrol

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.*
import android.graphics.drawable.GradientDrawable
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView

const val ACCENT = 0xFFD97757.toInt()
const val PANEL = 0xF0262624.toInt()

fun Context.dp(v: Int) = (v * resources.displayMetrics.density).toInt()
fun View.dp(v: Int) = context.dp(v)

fun Context.chip(text: String, color: Int = 0xFF30302E.toInt(), onClick: (() -> Unit)? = null) = TextView(this).apply {
    this.text = text
    setTextColor(Color.WHITE)
    textSize = 14f
    gravity = Gravity.CENTER
    setPadding(dp(12), dp(9), dp(12), dp(9))
    background = GradientDrawable().apply { cornerRadius = dp(18).toFloat(); setColor(color) }
    if (onClick != null) setOnClickListener { onClick() }
}

/** Точки на экране и линии Claude: экранные координаты → координаты вида. */
private fun View.origin(): IntArray = IntArray(2).also { getLocationOnScreen(it) }

/**
 * Прозрачный слой во весь экран, не принимает касания:
 * рамка выбранной области, рисунки и следы касаний Claude.
 */
class Board(c: Context) : View(c) {
    var area: Rect? = null
    var masks: List<Rect> = emptyList()
    private val maskFill = Paint().apply { color = 0x66000000 }
    private val maskLine = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = c.dp(2).toFloat(); color = 0xCCFFFFFF.toInt()
        pathEffect = DashPathEffect(floatArrayOf(c.dp(6).toFloat(), c.dp(4).toFloat()), 0f) }
    private val maskText = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE; textSize = c.dp(11).toFloat() }
    private class Ink(val path: Path, val paint: Paint, val until: Long)
    private val inks = mutableListOf<Ink>()

    private val frame = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE; strokeWidth = c.dp(2).toFloat(); color = ACCENT
        pathEffect = DashPathEffect(floatArrayOf(c.dp(8).toFloat(), c.dp(5).toFloat()), 0f)
    }
    /** Постоянный рисунок (до команды «стереть»). */
    fun ink(points: List<List<PointF>>, color: Int, width: Float, ttlMs: Long = Long.MAX_VALUE) {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE; strokeWidth = width; this.color = color
            strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND
        }
        val until = if (ttlMs == Long.MAX_VALUE) Long.MAX_VALUE else System.currentTimeMillis() + ttlMs
        for (s in points) {
            if (s.isEmpty()) continue
            val p = Path()
            p.moveTo(s[0].x, s[0].y)
            if (s.size == 1) p.addCircle(s[0].x, s[0].y, width * 2, Path.Direction.CW)
            for (i in 1 until s.size) p.lineTo(s[i].x, s[i].y)
            inks.add(Ink(p, paint, until))
        }
        invalidate()
        if (until != Long.MAX_VALUE) postDelayed({ invalidate() }, ttlMs + 50)
    }

    fun clearInk() { inks.clear(); invalidate() }

    override fun onDraw(cv: Canvas) {
        val o = origin()
        cv.save(); cv.translate(-o[0].toFloat(), -o[1].toFloat())
        area?.let { val pad = dp(3); cv.drawRect((it.left - pad).toFloat(), (it.top - pad).toFloat(), (it.right + pad).toFloat(), (it.bottom + pad).toFloat(), frame) }
        masks.forEach {
            cv.drawRect(it, maskFill); cv.drawRect(it, maskLine)
            cv.drawText("скрыто от Claude", it.left + dp(6).toFloat(), it.top + dp(15).toFloat(), maskText)
        }
        val now = System.currentTimeMillis()
        inks.removeAll { it.until < now }
        inks.forEach { cv.drawPath(it.path, it.paint) }
        cv.restore()
    }
}

/** Выбор области: протяните пальцем прямоугольник. */
@SuppressLint("ViewConstructor")
class AreaPicker(c: Context, start: Rect?, onDone: (Rect?) -> Unit, onCancel: () -> Unit) : FrameLayout(c) {
    private var rect: Rect? = start?.let { Rect(it) }
    private var sx = 0f; private var sy = 0f
    private val dim = Paint().apply { color = 0x88000000.toInt() }
    private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = c.dp(3).toFloat(); color = ACCENT }
    private val hint: TextView

    init {
        setWillNotDraw(false)
        hint = TextView(c).apply {
            text = "Проведите пальцем, чтобы выделить область для Claude"
            setTextColor(Color.WHITE); textSize = 15f; gravity = Gravity.CENTER
            setPadding(dp(16), dp(10), dp(16), dp(10))
            background = GradientDrawable().apply { cornerRadius = dp(10).toFloat(); setColor(PANEL) }
        }
        addView(hint, LayoutParams(LayoutParams.WRAP_CONTENT, LayoutParams.WRAP_CONTENT, Gravity.TOP or Gravity.CENTER_HORIZONTAL).apply { topMargin = dp(60) })
        val bar = LinearLayout(c).apply {
            orientation = LinearLayout.HORIZONTAL
            val gap = dp(6)
            fun add(v: View) = addView(v, LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply { setMargins(gap, 0, gap, 0) })
            add(c.chip("Готово", ACCENT) { val r = rect; if (r != null && r.width() > 20 && r.height() > 20) onDone(r) })
            add(c.chip("Весь экран") { onDone(null) })
            add(c.chip("Отмена") { onCancel() })
        }
        addView(bar, LayoutParams(LayoutParams.WRAP_CONTENT, LayoutParams.WRAP_CONTENT, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply { bottomMargin = dp(70) })
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> { sx = e.rawX; sy = e.rawY; rect = Rect(sx.toInt(), sy.toInt(), sx.toInt(), sy.toInt()) }
            MotionEvent.ACTION_MOVE, MotionEvent.ACTION_UP -> {
                rect = Rect(minOf(sx, e.rawX).toInt(), minOf(sy, e.rawY).toInt(), maxOf(sx, e.rawX).toInt(), maxOf(sy, e.rawY).toInt())
                rect?.let { hint.text = "Область ${it.width()} × ${it.height()} — нажмите «Готово»" }
            }
        }
        invalidate(); return true
    }

    override fun onDraw(cv: Canvas) {
        val o = IntArray(2).also { getLocationOnScreen(it) }
        val r = rect?.let { Rect(it).apply { offset(-o[0], -o[1]) } }
        if (r == null) { cv.drawRect(0f, 0f, width.toFloat(), height.toFloat(), dim); return }
        cv.drawRect(0f, 0f, width.toFloat(), r.top.toFloat(), dim)
        cv.drawRect(0f, r.bottom.toFloat(), width.toFloat(), height.toFloat(), dim)
        cv.drawRect(0f, r.top.toFloat(), r.left.toFloat(), r.bottom.toFloat(), dim)
        cv.drawRect(r.right.toFloat(), r.top.toFloat(), width.toFloat(), r.bottom.toFloat(), dim)
        cv.drawRect(r, line)
    }
}

/** Скрытые зоны: протяните прямоугольники поверх того, что Claude не должен видеть. Нажатие на зону убирает её. */
@SuppressLint("ViewConstructor")
class MaskPicker(c: Context, start: List<Rect>, onDone: (List<Rect>) -> Unit, onCancel: () -> Unit) : FrameLayout(c) {
    private val rects = start.map { Rect(it) }.toMutableList()
    private var cur: Rect? = null
    private var sx = 0f; private var sy = 0f
    private val dim = Paint().apply { color = 0x44000000 }
    private val fill = Paint().apply { color = 0xDD000000.toInt() }
    private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = c.dp(2).toFloat(); color = ACCENT }
    private val txt = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE; textSize = c.dp(12).toFloat() }

    init {
        setWillNotDraw(false)
        val hint = TextView(c).apply {
            text = "Выделите пальцем то, что Claude не должен видеть: текст, поля, уведомления.\nМожно несколько зон. Нажатие на зону убирает её."
            setTextColor(Color.WHITE); textSize = 14f; gravity = Gravity.CENTER
            setPadding(dp(16), dp(10), dp(16), dp(10))
            background = GradientDrawable().apply { cornerRadius = dp(14).toFloat(); setColor(PANEL) }
        }
        addView(hint, LayoutParams(LayoutParams.WRAP_CONTENT, LayoutParams.WRAP_CONTENT, Gravity.TOP or Gravity.CENTER_HORIZONTAL).apply { topMargin = dp(60); leftMargin = dp(16); rightMargin = dp(16) })
        val bar = LinearLayout(c).apply {
            val gap = dp(6)
            fun add(v: View) = addView(v, LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply { setMargins(gap, 0, gap, 0) })
            add(c.chip("Готово", ACCENT) { onDone(rects) })
            add(c.chip("Убрать все") { rects.clear(); invalidate() })
            add(c.chip("Отмена") { onCancel() })
        }
        addView(bar, LayoutParams(LayoutParams.WRAP_CONTENT, LayoutParams.WRAP_CONTENT, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply { bottomMargin = dp(70) })
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> { sx = e.rawX; sy = e.rawY; cur = null }
            MotionEvent.ACTION_MOVE -> cur = Rect(minOf(sx, e.rawX).toInt(), minOf(sy, e.rawY).toInt(), maxOf(sx, e.rawX).toInt(), maxOf(sy, e.rawY).toInt())
            MotionEvent.ACTION_UP -> {
                val r = cur
                if (r != null && r.width() > dp(12) && r.height() > dp(12)) rects.add(r)
                else rects.indexOfLast { it.contains(e.rawX.toInt(), e.rawY.toInt()) }.takeIf { it >= 0 }?.let { rects.removeAt(it) }
                cur = null
            }
        }
        invalidate(); return true
    }

    override fun onDraw(cv: Canvas) {
        cv.drawRect(0f, 0f, width.toFloat(), height.toFloat(), dim)
        val o = IntArray(2).also { getLocationOnScreen(it) }
        cv.save(); cv.translate(-o[0].toFloat(), -o[1].toFloat())
        (rects + listOfNotNull(cur)).forEach {
            cv.drawRect(it, fill); cv.drawRect(it, line)
            cv.drawText("скрыто", it.left + dp(6).toFloat(), it.top + dp(16).toFloat(), txt)
        }
        cv.restore()
    }
}
