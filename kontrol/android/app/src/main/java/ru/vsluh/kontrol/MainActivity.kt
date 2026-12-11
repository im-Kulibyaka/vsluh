package ru.vsluh.kontrol

import android.annotation.SuppressLint
import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.widget.*

class MainActivity : Activity() {

    private val h = Handler(Looper.getMainLooper())
    private lateinit var codeView: TextView
    private lateinit var accState: TextView
    private lateinit var batState: TextView
    private lateinit var linkState: TextView
    private lateinit var menuBtn: TextView
    private val tick = object : Runnable { override fun run() { update(); h.postDelayed(this, 1000) } }

    @SuppressLint("SetTextI18n")
    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        window.statusBarColor = 0xFF1F1E1D.toInt()
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(20), dp(28), dp(20), dp(28))
            setBackgroundColor(0xFF1F1E1D.toInt())
        }
        fun text(s: String, size: Float = 15f, color: Int = 0xFFE8E6DF.toInt(), bold: Boolean = false) = TextView(this).apply {
            text = s; textSize = size; setTextColor(color); if (bold) typeface = Typeface.DEFAULT_BOLD
            setPadding(0, dp(4), 0, dp(4))
        }
        fun gap(v: Int = 12) = View(this).also { root.addView(it, LinearLayout.LayoutParams(1, dp(v))) }
        fun card(): LinearLayout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(14), dp(16), dp(14))
            background = GradientDrawable().apply { cornerRadius = dp(16).toFloat(); setColor(0xFF262624.toInt()) }
            root.addView(this, LinearLayout.LayoutParams(-1, -2).apply { bottomMargin = dp(12) })
        }
        fun LinearLayout.btn(s: String, color: Int = 0xFF30302E.toInt(), f: () -> Unit) =
            chip(s, color, f).also { addView(it, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) }) }

        root.addView(text("Контроль", 30f, 0xFFF5F4EF.toInt()).apply { typeface = android.graphics.Typeface.create("serif", android.graphics.Typeface.NORMAL) })
        root.addView(text("Меню поверх приложений. Вы выделяете область, Claude видит её в прямом эфире и полностью управляет ею: нажимает, листает, пишет, рисует."))
        gap()

        // Код связи
        card().apply {
            addView(text("Код связи", 13f, 0xFFA6A39A.toInt()))
            codeView = text("", 34f, ACCENT, true).apply { letterSpacing = 0.08f }
            addView(codeView)
            linkState = text("", 13f)
            addView(linkState)
            btn("Скопировать «/controle КОД» и открыть Claude", 0xFFD97757.toInt()) { openClaude() }
            btn("Новый код") {
                Store.setCode(this@MainActivity, Store.newCode())
                CtlService.inst?.restartRelay(); update()
            }
        }

        // Разрешения
        card().apply {
            addView(text("1. Спец. возможности", 17f, Color.WHITE, true))
            addView(text("Нужны для меню поверх других приложений, эфира выбранной области, нажатий и рисования.", 13f))
            accState = text("", 14f, bold = true); addView(accState)
            btn("Открыть настройки спец. возможностей", ACCENT) {
                startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                Toast.makeText(this@MainActivity, "Найдите «Контроль» → включите", Toast.LENGTH_LONG).show()
            }
            addView(text("Android 13+: если переключатель серый («Ограниченная настройка»), откройте «О приложении» → ⋮ (вверху справа) → «Разрешить ограниченные настройки», затем включите снова.", 12f, 0xFFA6A39A.toInt()))
            btn("О приложении (ограниченные настройки)") {
                startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
            }
        }
        card().apply {
            addView(text("2. Работа в фоне", 17f, Color.WHITE, true))
            addView(text("Чтобы связь с Claude не обрывалась, когда открыто другое приложение.", 13f))
            batState = text("", 14f, bold = true); addView(batState)
            btn("Разрешить работу без ограничений") {
                try {
                    startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName")))
                } catch (_: Exception) { startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)) }
            }
        }

        // Меню
        card().apply {
            addView(text("3. Чат поверх экрана", 17f, Color.WHITE, true))
            menuBtn = chip("", 0xFF30302E.toInt()) { CtlService.inst?.let { it.setMenuShown(!it.isMenuShown()); h.postDelayed({ update() }, 100) } }
            addView(menuBtn, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
            btn("Выбрать область") { CtlService.inst?.pickArea() ?: needService() }
        }

        // Как пользоваться
        card().apply {
            addView(text("Как пользоваться", 17f, Color.WHITE, true).apply { typeface = android.graphics.Typeface.create("serif", android.graphics.Typeface.NORMAL) })
            addView(text(
                "1. Включите разрешения выше: поверх экрана появится круглая кнопка ✦.\n" +
                "2. Нажмите на неё: откроется чат с Claude. «Область» — выделите зону, где он будет работать.\n" +
                "3. Значок ⧉ в поле ввода копирует /controle с кодом и открывает приложение Claude. Вставьте команду в чат Claude Code с репозиторием vsluh.\n" +
                "4. Зелёная точка «в сети»: Claude видит зону вживую и управляет ею. Пишите ему прямо в чате поверх экрана: ✓ — отправлено, ✓✓ — прочитано, «думает…» — готовит ответ.\n" +
                "5. «Эфир ○» — Claude видит кадр только после своих действий. «Пауза» сразу останавливает и эфир, и управление.", 14f))
        }

        // Сервер
        card().apply {
            addView(text("Сервер связи (piping-server)", 13f, 0xFFA6A39A.toInt()))
            val ed = EditText(this@MainActivity).apply {
                setText(Store.server(this@MainActivity)); setTextColor(Color.WHITE); textSize = 14f; isSingleLine = true
            }
            addView(ed)
            btn("Сохранить сервер") {
                Store.setServer(this@MainActivity, ed.text.toString().ifBlank { Store.DEFAULT_SERVER })
                CtlService.inst?.restartRelay()
                Toast.makeText(this@MainActivity, "Сохранено", Toast.LENGTH_SHORT).show()
            }
        }

        setContentView(ScrollView(this).apply { setBackgroundColor(0xFF1F1E1D.toInt()); addView(root) })
    }

    override fun onResume() { super.onResume(); h.post(tick) }
    override fun onPause() { super.onPause(); h.removeCallbacks(tick) }

    private fun needService() = Toast.makeText(this, "Сначала включите спец. возможности для «Контроль»", Toast.LENGTH_LONG).show()

    private fun openClaude() {
        val s = CtlService.inst
        if (s != null) { s.openClaude(); return }
        (getSystemService(CLIPBOARD_SERVICE) as ClipboardManager).setPrimaryClip(ClipData.newPlainText("controle", Store.command(this)))
        Toast.makeText(this, "Скопировано: ${Store.command(this)}", Toast.LENGTH_LONG).show()
        val i = packageManager.getLaunchIntentForPackage(CtlService.CLAUDE_PKG) ?: Intent(Intent.ACTION_VIEW, Uri.parse("https://claude.ai/code"))
        startActivity(i)
    }

    @SuppressLint("SetTextI18n")
    private fun update() {
        codeView.text = Store.code(this)
        val s = CtlService.inst
        accState.text = if (s != null) "✓ включено" else "✗ выключено"
        accState.setTextColor(if (s != null) 0xFF7BC68F.toInt() else 0xFFE5715F.toInt())
        val pm = getSystemService(POWER_SERVICE) as PowerManager
        val bat = pm.isIgnoringBatteryOptimizations(packageName)
        batState.text = if (bat) "✓ разрешено" else "✗ система может обрывать связь"
        batState.setTextColor(if (bat) 0xFF7BC68F.toInt() else 0xFFE0A85A.toInt())
        linkState.text = when {
            s == null -> "Связь начнётся после включения спец. возможностей"
            s.paused -> "Пауза: управление запрещено"
            s.online -> "Связь с сервером есть. Команда: ${Store.command(this)}"
            else -> "Связь: " + s.stateText
        }
        menuBtn.text = if (s == null) "Чат появится после включения" else if (s.isMenuShown()) "Скрыть чат поверх экрана" else "Показать чат поверх экрана"
        menuBtn.gravity = Gravity.CENTER
    }
}
