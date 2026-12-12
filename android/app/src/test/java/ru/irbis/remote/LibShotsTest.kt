package ru.irbis.remote

import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Looper
import android.view.View
import android.view.ViewGroup
import android.widget.ScrollView
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File
import java.time.Duration

/** Снимки библиотеки: тип устройства → бренды → подбор пульта → пульт → список. Данные — локальная irbis/lib (без сети). */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w393dp-h852dp-xxhdpi")
class LibShotsTest {
    @Test
    fun libFlow() {
        val lib = listOf(File("../../irbis/lib"), File("../irbis/lib"), File("irbis/lib")).firstOrNull { File(it, "index.json").exists() }
        assumeTrue(lib != null); lib!!
        val out = File(System.getProperty("shots.dir") ?: "build/shots").apply { mkdirs() }
        val ctl = Robolectric.buildActivity(MainActivity::class.java).setup()
        val act = ctl.get(); val root = act.window.decorView
        idle(9000)
        fun set(name: String, v: Any?) = MainActivity::class.java.getDeclaredField(name).apply { isAccessible = true }.set(act, v)
        @Suppress("UNCHECKED_CAST")
        val cache = MainActivity::class.java.getDeclaredField("libBrandCache").apply { isAccessible = true }.get(act) as HashMap<String, List<Lib.Model>>
        set("libIndex", Lib.parseIndex(File(lib, "index.json").readText()))
        cache["TVs/Samsung"] = Lib.parseBrand(File(lib, "TVs/Samsung.json").readText())
        fun shot(n: String) {
            idle(300)
            val bmp = Bitmap.createBitmap(root.width, root.height, Bitmap.Config.ARGB_8888); root.draw(Canvas(bmp))
            File(out, "lib-$n.png").outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }
        val scroll = find(root) { it is ScrollView } as ScrollView
        fun tap(t: String) { (find(root) { it is android.widget.TextView && it.text.toString() == t && it.isShown }!!.let { v ->
            var c: View = v; while (!c.isClickable && c.parent is View) c = c.parent as View; c }).performClick(); idle(200) }
        tap("Библиотека"); scroll.scrollTo(0, 0); shot("1-kinds")
        scroll.scrollTo(0, 1400); shot("1b-kinds")
        tap("ТВ"); scroll.scrollTo(0, 0); shot("2-brands")
        scroll.scrollTo(0, 2600); shot("2b-brands")
        tap("Samsung"); shot("3-match")
        tap(if (find(root) { it is android.widget.TextView && it.text.toString() == "✓ да" } != null) "✓ да" else "[ ✓ да ]"); shot("4-remote")
        tap(if (find(root) { it is android.widget.TextView && it.text.toString() == "☰ все модели" } != null) "☰ все модели" else "[ ☰ все модели ]"); shot("5-list")
    }

    private fun idle(ms: Long) = shadowOf(Looper.getMainLooper()).idleFor(Duration.ofMillis(ms))

    private fun find(v: View, p: (View) -> Boolean): View? {
        if (p(v)) return v
        if (v is ViewGroup) for (i in 0 until v.childCount) find(v.getChildAt(i), p)?.let { return it }
        return null
    }
}
