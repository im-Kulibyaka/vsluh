package ru.vsluh.kontrol

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.os.Looper
import android.view.View
import android.widget.FrameLayout
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

/** Снимки оформления: чат поверх экрана, кнопка и главный экран. */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w393dp-h852dp-xxhdpi")
class ShotTest {
    private val out = File(System.getProperty("shots.dir") ?: "build/shots").apply { mkdirs() }

    private fun save(v: View, name: String, w: Int, h: Int) {
        v.measure(View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.AT_MOST))
        v.layout(0, 0, v.measuredWidth, v.measuredHeight)
        val bmp = Bitmap.createBitmap(v.measuredWidth, v.measuredHeight, Bitmap.Config.ARGB_8888)
        Canvas(bmp).apply { drawColor(Color.parseColor("#0E0E0D")) }.also { v.draw(it) }
        File(out, "$name.png").outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    @Test
    fun chat() {
        val c = RuntimeEnvironment.getApplication()
        val p = ChatPanel(c, {}, { _, _, _ -> }, {}, {}, {}, {}, {}, {}, {}, {})
        p.add("user", "Открыто приложение заметок, напиши в области «test1»")
        p.add("claude", "Готово: нажал на поле «Начните ввод» и ввёл **test1**. В заметке теперь 5 символов.")
        p.add("system", "Эфир включён")
        p.add("user", "Теперь нарисуй домик")
        p.markRead()
        p.setStatus("думает…", Pal.ACCENT, true, false)
        val box = FrameLayout(c).apply { setPadding(24, 24, 24, 24); addView(p) }
        shadowOf(Looper.getMainLooper()).idle()
        save(box, "chat", (c.resources.displayMetrics.density * 330).toInt() + 48, 3000)
        val b = Bubble(c).apply { unread = 2; setState(Pal.ACCENT, true) }
        save(FrameLayout(c).apply { setPadding(20, 20, 20, 20); addView(b, FrameLayout.LayoutParams(200, 200)) }, "bubble", 240, 240)
    }

    @Test
    fun masks() {
        val c = RuntimeEnvironment.getApplication()
        val dm = c.resources.displayMetrics
        val v = MaskPicker(c, listOf(android.graphics.Rect(80, 700, 1000, 1000), android.graphics.Rect(80, 1500, 600, 1700)), {}, {})
        val box = FrameLayout(c).apply { setBackgroundColor(Color.parseColor("#F4F1EA")); addView(v) }
        save(box, "masks", dm.widthPixels, dm.heightPixels)
    }

    @Test
    fun main() {
        val a = Robolectric.buildActivity(MainActivity::class.java).setup()
        shadowOf(Looper.getMainLooper()).idle()
        val root = a.get().window.decorView
        val bmp = Bitmap.createBitmap(root.width, root.height, Bitmap.Config.ARGB_8888)
        root.draw(Canvas(bmp))
        File(out, "main.png").outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }
}
