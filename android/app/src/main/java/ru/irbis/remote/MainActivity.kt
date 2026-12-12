package ru.irbis.remote

import android.app.Activity
import android.app.AlertDialog
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.os.SystemClock
import android.graphics.drawable.GradientDrawable
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbManager
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.GridLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

class MainActivity : Activity() {

    private enum class Mode { BUILTIN, AUTO, USB, AUDIO2, AUDIO1 }

    private val ui = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()
    private lateinit var usb: UsbManager
    private lateinit var builtin: BuiltinIr
    @Volatile private var usbIr: UsbIr? = null
    private var usbIrDevice: String? = null
    private lateinit var audio: AudioManager
    private var mode = Mode.BUILTIN

    private lateinit var modeLine: TextView
    private lateinit var status: TypeLine
    private val pressSeq = AtomicInteger(0)
    /** Номер нажатия, кнопка которого сейчас зажата; 0 — ничего не зажато. */
    @Volatile private var held = 0

    /** До Android 13 флага NOT_EXPORTED нет; подделка интента безвредна — доступ проверяется через UsbManager.hasPermission. */
    @android.annotation.SuppressLint("UnspecifiedRegisterReceiverFlag")
    private fun registerUsbReceiver(f: android.content.IntentFilter) {
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(usbReceiver, f, RECEIVER_NOT_EXPORTED) else registerReceiver(usbReceiver, f)
    }

    private val usbReceiver = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            val d = i.usbDevice() ?: return
            // доступ проверяем у системы, а не по полю интента: до Android 13 приёмник открыт и интент можно подделать
            val granted = runCatching { (getSystemService(USB_SERVICE) as UsbManager).hasPermission(d) }.getOrDefault(false)
            when (i.action) {
                ACTION_PERMISSION ->
                    if (granted) connect(d)
                    else say("Нет доступа к USB-передатчику", err = true)
                ACTION_FLASH_PERM -> { val cb = onFlashPerm; onFlashPerm = null; cb?.invoke(granted, d) }
                UsbManager.ACTION_USB_DEVICE_ATTACHED -> { findUsb(null); ui.postDelayed({ renderMode() }, 1000) }
                UsbManager.ACTION_USB_DEVICE_DETACHED -> {
                    if (d.deviceName == usbIrDevice) {
                        usbIr?.let { ir -> io.execute { ir.close() } }
                        usbIr = null
                        usbIrDevice = null
                        say("USB-передатчик отключён")
                    }
                    ui.postDelayed({ renderMode() }, 500)
                }
            }
        }
    }

    /** Тема оформления: «terminal» (по умолчанию), «prism», «thermal» или «blueprint». Меняется в [tx] → «Тема». */
    private val themeId get() = getPreferences(MODE_PRIVATE).getString(PREF_THEME, "terminal") ?: "terminal"

    override fun onCreate(savedInstanceState: Bundle?) {
        when (themeId) {
            "prism" -> setTheme(R.style.Theme_Prism)
            "thermal" -> setTheme(R.style.Theme_Thermal)
            "blueprint" -> setTheme(R.style.Theme_Blueprint)
        }
        super.onCreate(savedInstanceState)
        usb = getSystemService(USB_SERVICE) as UsbManager
        builtin = BuiltinIr(this)
        audio = getSystemService(AUDIO_SERVICE) as AudioManager
        // По умолчанию — встроенный ИК-порт. Ключ новый, чтобы после обновления старый выбор «Авто» не мешал.
        mode = runCatching { Mode.valueOf(getPreferences(MODE_PRIVATE).getString(PREF_MODE, null)!!) }.getOrDefault(Mode.BUILTIN)
        setContentView(buildUi(withSplash = savedInstanceState == null))
        hideNavBar()
        if (Term.blueprint || Term.prism) paintBars()   // окно уже создано — можно менять цвет строки состояния

        val f = IntentFilter().apply { addAction(ACTION_PERMISSION); addAction(ACTION_FLASH_PERM); addAction(UsbManager.ACTION_USB_DEVICE_ATTACHED); addAction(UsbManager.ACTION_USB_DEVICE_DETACHED) }
        registerUsbReceiver(f)

        findUsb(intent)
        renderMode()
    }

    /**
     * Кнопки навигации (назад / домой / недавние) скрыты: пульт занимает весь экран.
     * Свайп от нижнего края показывает их ненадолго — поверх, на прозрачном фоне.
     */
    private fun hideNavBar() {
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= 29) window.isNavigationBarContrastEnforced = false
        if (Build.VERSION.SDK_INT >= 30) {
            window.insetsController?.let {
                it.hide(android.view.WindowInsets.Type.navigationBars())
                it.systemBarsBehavior = android.view.WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            }
        } else {
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION or View.SYSTEM_UI_FLAG_LAYOUT_STABLE
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideNavBar()   // после диалогов и возврата в приложение — снова спрятать
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        findUsb(intent)
    }

    override fun onDestroy() {
        unregisterReceiver(usbReceiver)
        usbIr?.let { ir -> io.execute { ir.close() } }
        io.shutdown()
        RunService.onStop = null; RunService.stop(this)
        hid?.disconnect(quiet = true)
        super.onDestroy()
    }

    /* ---------- USB ---------- */

    override fun onPause() {
        super.onPause()
        if (hidAnyHeld()) hidReleaseAll()      // свернули приложение — ничего не оставляем зажатым
    }

    override fun onResume() {
        super.onResume()
        renderMode()   // ИК-порт или адаптер могли появиться, пока приложение было свёрнуто
    }

    private fun findUsb(intent: Intent?) {
        if (usbIr != null) return
        val d = intent?.takeIf { it.action == UsbManager.ACTION_USB_DEVICE_ATTACHED }?.usbDevice()?.takeIf { UsbIr.supports(it) }
            ?: usb.deviceList.values.firstOrNull { UsbIr.supports(it) }
            ?: return
        useUsb(d)
    }

    /** Открыть USB-устройство как ИК-передатчик (при необходимости спросить доступ). */
    private fun useUsb(d: UsbDevice) {
        if (usb.hasPermission(d)) connect(d)
        else {
            val flags = if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
            val pi = PendingIntent.getBroadcast(this, 0, Intent(ACTION_PERMISSION).setPackage(packageName), flags)
            usb.requestPermission(d, pi)
        }
    }

    private fun connect(d: UsbDevice) = io.execute {
        val ir = runCatching { UsbIr.open(usb, d) }.getOrNull()
        ui.post {
            usbIr?.takeIf { it !== ir }?.let { old -> io.execute { old.close() } }
            usbIr = ir
            usbIrDevice = if (ir != null) d.deviceName else null
            if (ir != null) say("USB-передатчик готов", ok = true) else say("Не удалось открыть USB-передатчик", err = true)
            renderMode()
        }
    }

    /* ---------- Передача ---------- */

    private val audio2 by lazy { AudioIr(this, twoLeds = true) }
    private val audio1 by lazy { AudioIr(this, twoLeds = false) }

    private fun current(): IrTransmitter? = when (mode) {
        Mode.USB -> usbIr
        Mode.BUILTIN -> builtin.takeIf { it.available }
        Mode.AUDIO2 -> audio2
        Mode.AUDIO1 -> audio1
        // Звуковой USB-C адаптер система видит как наушники — берём его, если ничего другого нет.
        Mode.AUTO -> usbIr ?: builtin.takeIf { it.available } ?: audio2.takeIf { AudioIr.adapterOutput(audio) != null }
    }

    private fun press(label: String, code: Long) {
        val tx = current() ?: return say(noTxMessage(), err = true)
        val frame = Nec.withGap(Nec.frame(code))
        // NEC2 (Epson, BenQ): при удержании — весь кадр заново; NEC — короткий код повтора
        val repeat = if (((code ushr 16).toInt() and 0xFFFF) in NEC2_ADDR) frame else Nec.withGap(Nec.REPEAT)
        val id = pressSeq.incrementAndGet()
        held = id
        say("> tx %-11s 0x%08X [sent]".format(label, code))
        io.execute {
            try {
                var next = System.currentTimeMillis()
                tx.transmit(frame)
                if (label !in REPEATABLE) return@execute
                // Удержание: после паузы 400 мс — повторы каждые 108 мс, пока палец на кнопке.
                next += 400
                while (held == id) {
                    val wait = next - System.currentTimeMillis()
                    if (wait > 0) Thread.sleep(wait)
                    if (held != id) break
                    tx.transmit(repeat)
                    next = maxOf(next + Nec.FRAME_PERIOD_MS, System.currentTimeMillis())
                }
            } catch (e: Exception) {
                ui.post { say(e.message ?: "Ошибка передачи", err = true) }
            }
        }
    }

    private fun noTxMessage() = when (mode) {
        Mode.USB -> "USB-C передатчик не найден — вкладка «Проверка»"
        Mode.BUILTIN -> "Встроенный ИК-порт не найден"
        else -> "Передатчик не найден — вкладка «Проверка»"
    }

    /* ---------- Интерфейс ---------- */

    private val keyViews = ArrayList<KeyView>()
    private lateinit var bg: TerminalBackground
    private var rootFrame: FrameLayout? = null      // корень для оверлеев (полноэкранный тачпад)
    private var fullTouch: View? = null             // активный оверлей полноэкранного тачпада

    private fun buildUi(withSplash: Boolean): View {
        getPreferences(MODE_PRIVATE).let {
            Term.init(this, themeId, it.getInt(PREF_COLOR, Term.DEFAULT_COLOR), it.getBoolean(PREF_MATRIX, false),
                it.getString(PREF_RGB, null), it.getString(PREF_HEAT, null), it.getFloat(PREF_BP, 0.5f), it.getFloat(PREF_BP_HUE, Blueprint.HUE),
                floatArrayOf(it.getFloat(PREF_PR[0], 0.5f), it.getFloat(PREF_PR[1], 0.5f), it.getFloat(PREF_PR[2], 0f), it.getFloat(PREF_PR[3], 0f)))
        }
        // RGB-перелив: весь экран рисуется белым и умножается на текущий перелив
        val frame = Term.rgb?.let { RgbFrame(this, it.second).also { f -> rgbFrame = f } } ?: FrameLayout(this)
        bg = TerminalBackground(this)
        frame.addView(bg, FrameLayout.LayoutParams(-1, -1))

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(18), dp(16), dp(20))
        }

        val header = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.TOP }
        val titles = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val title = TypeLine(this).apply {
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 54f)
            typeface = Term.mono
            setTextColor(Term.FG)
            setShadowLayer(dp(10).toFloat(), 0f, 0f, if (Term.prism) Term.IRIS[0] else if (Term.thermal) Heat.GLOW else Term.FG)
            includeFontPadding = false
        }
        if (Term.blueprint) {
            // заголовок как на чертеже «F-16C»: широкий Unbounded, без свечения
            title.typeface = resources.getFont(R.font.unbounded)
            title.setTextSize(TypedValue.COMPLEX_UNIT_SP, 32f)
            title.setShadowLayer(0f, 0f, 0f, 0)
        }
        if (Term.prism) {
            // заголовок залит радугой, перелив медленно «плывёт»
            title.setTextSize(TypedValue.COMPLEX_UNIT_SP, 32f)
            val shift = android.graphics.Matrix()
            val flow = object : Runnable {
                override fun run() {
                    val w = title.width.toFloat().coerceAtLeast(1f)
                    val sh = android.graphics.LinearGradient(0f, 0f, w, 0f, Term.IRIS, null, android.graphics.Shader.TileMode.MIRROR)
                    shift.setTranslate((System.currentTimeMillis() % 6000L) / 6000f * w * 2, 0f); sh.setLocalMatrix(shift)
                    title.paint.shader = sh; title.invalidate()
                    title.postDelayed(this, 50)
                }
            }
            title.post(flow)
        }
        if (Term.thermal) {
            // заголовок «раскалён»: по нему медленно плывёт палитра ironbow
            val shift = android.graphics.Matrix()
            val hot = intArrayOf(Heat.color(0.5f), Heat.color(0.68f), Heat.color(0.85f), Heat.color(1f), Heat.color(0.85f), Heat.color(0.68f), Heat.color(0.5f))
            val flow = object : Runnable {
                override fun run() {
                    val w = title.width.toFloat().coerceAtLeast(1f)
                    val sh = android.graphics.LinearGradient(0f, 0f, w, 0f, hot, null, android.graphics.Shader.TileMode.MIRROR)
                    shift.setTranslate((System.currentTimeMillis() % 5000L) / 5000f * w * 2, 0f); sh.setLocalMatrix(shift)
                    title.paint.shader = sh; title.invalidate()
                    title.postDelayed(this, 50)
                }
            }
            title.post(flow)
        }
        titles.addView(title)
        subtitle = text("#500202 :: IRBIS :: NEC 38kHz", if (clean) 13f else 18f, Term.DIM)
        if (clean) subtitle.typeface = Term.ru
        titles.addView(subtitle)
        modeLine = text("", 15f, Term.FG).apply {
            typeface = Term.ru; setPadding(0, dp(6), 0, 0)
            isSingleLine = true; ellipsize = android.text.TextUtils.TruncateAt.END
        }
        titles.addView(modeLine)
        header.addView(titles, LinearLayout.LayoutParams(0, -2, 1f))
        val gear = TextView(this).apply {
            text = "[tx]"
            typeface = Term.mono
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 22f)
            setTextColor(Term.FG)
            gravity = Gravity.CENTER
            background = Term.boxBg(this@MainActivity)
            contentDescription = "Передатчик"
            setOnClickListener { glitch(it); chooseMode() }
        }
        val help = TextView(this).apply {
            text = "[?]"
            typeface = Term.mono
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 22f)
            setTextColor(Term.FG)
            gravity = Gravity.CENTER
            background = Term.boxBg(this@MainActivity)
            contentDescription = "Как пользоваться"
            setOnClickListener { glitch(it); showHelp() }
        }
        val show = TextView(this).apply {
            text = "[▣]"
            typeface = Term.mono
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 22f)
            setTextColor(Term.FG)
            gravity = Gravity.CENTER
            background = Term.boxBg(this@MainActivity)
            contentDescription = "Шоу-экран"
            setOnClickListener { glitch(it); showTab(TAB_SHOW) }
            setOnLongClickListener {
                val cm = getSystemService(CLIPBOARD_SERVICE) as android.content.ClipboardManager
                cm.setPrimaryClip(android.content.ClipData.newPlainText("krisa37", SHORT_URL))
                say("> ссылка скопирована: $SHORT_URL", ok = true); true
            }
        }
        header.addView(show, LinearLayout.LayoutParams(dp(52), dp(44)).apply { topMargin = dp(10); rightMargin = dp(8) })
        header.addView(help, LinearLayout.LayoutParams(dp(52), dp(44)).apply { topMargin = dp(10); rightMargin = dp(8) })
        header.addView(gear, LinearLayout.LayoutParams(dp(64), dp(44)).apply { topMargin = dp(10) })
        root.addView(header)

        // вкладки: «Доски» (IRBIS, MocTec), «Проекторы», «Кондиционеры», «Рулетка» (подбор кода), «Цвет».
        // Без выравнивания по базовой линии: у русских подписей другой шрифт, и вкладка уезжала вниз.
        val tabs = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; isBaselineAligned = false }
        // все подписи русские: в VT323 нет кириллицы — системный моноширинный; размер такой, чтобы пять вкладок поместились
        val tabSp = if (Term.prism) 9.5f else if (clean) 12f else 12.5f
        fun ruTab(label: String, tab: String) = tabButton(label) { showTab(tab) }.apply {
            if (!clean) typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, tabSp)
        }
        tabBoards = ruTab("Доски", TAB_BOARDS)
        tabProj = ruTab("Проекторы", TAB_PROJ)
        tabAc = ruTab("Кондиционеры", TAB_AC)
        tabRoulette = ruTab("Рулетка", TAB_ROULETTE)
        tabColor = ruTab("Цвет", TAB_COLOR)
        tabScripts = ruTab("Сценарии", TAB_SCRIPTS)
        tabTouch = ruTab("Тачпад", TAB_TOUCH)
        tabLib = ruTab("Библиотека", TAB_LIB)
        tabShow = ruTab("Шоу", TAB_SHOW)
        // два ряда вкладок: устройства и «Шоу» сверху, «Сценарии», «Рулетка», «Цвет» и «Библиотека» — во втором; ширина — по длине подписи
        val tabs2 = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; isBaselineAligned = false }
        for ((row, list) in listOf(tabs to listOf(tabBoards, tabProj, tabAc, tabShow), tabs2 to listOf(tabScripts, tabTouch, tabRoulette, tabColor!!, tabLib))) {
            list.forEachIndexed { i, t ->
                row.addView(t, LinearLayout.LayoutParams(0, dp(40), t.text.length + 2.5f).apply { if (i > 0) leftMargin = dp(4) })
            }
        }
        root.addView(tabs, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        root.addView(tabs2, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(5) })

        boardsPanel = buildBoardsPanel()
        root.addView(boardsPanel, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        acPanel = buildAcPanel()
        root.addView(acPanel, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        scriptPanel = buildScriptPanel()
        root.addView(scriptPanel, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        touchPanel = buildTouchPanel()
        root.addView(touchPanel, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        projPanel = buildProjPanel()
        root.addView(projPanel, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        mocPanel = buildMocPanel()
        root.addView(mocPanel, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(12) })
        colorPanel = if (Term.thermal) buildHeatPanel() else if (Term.blueprint) buildShadePanel() else if (Term.prism) buildPrismPanel() else buildColorPanel()
        root.addView(colorPanel, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(12) })
        libPanel = buildLibPanel()
        root.addView(libPanel, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        showPanel = buildShowPanel()
        root.addView(showPanel, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        val prefs = getPreferences(MODE_PRIVATE)
        // старые вкладки IRBIS / MocTec теперь подвкладки «Досок»
        val start = when (val t = prefs.getString(PREF_TAB, null)) {
            null, TAB_IRBIS, TAB_MOC -> TAB_BOARDS
            else -> t
        }
        showTab(start)

        status = TypeLine(this).apply {
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            setTextColor(Term.DIM)
            setPadding(dp(6), dp(12), 0, 0)
        }
        root.addView(status)

        // на широких экранах (планшет/альбомная) контент по центру с ограничением ширины
        val bounded = MaxWidthFrame(this, dp(760)).apply { addView(root, FrameLayout.LayoutParams(-1, -2, Gravity.CENTER_HORIZONTAL)) }
        val scroll = ScrollView(this).apply { isFillViewport = true; addView(bounded) }
        frame.addView(scroll, FrameLayout.LayoutParams(-1, -1))
        attachLibAz(frame, scroll)

        val showUi: () -> Unit = {
            title.type("krisa37™")
            keyViews.forEachIndexed { i, k -> k.reveal(60L * i) }
            (status as TypeLine).type("> ready. ${KEYS.size} keys loaded")
            ui.postDelayed({ checkIrPort() }, 900)
        }
        if (withSplash) {
            val boot = listOf(
                "krisa37™ ir-remote v$versionName",
                "loading nec table ........ [ok]",
                "consumer_ir .............. [" + (if (builtin.available) "ok" else "--") + "]",
                "usb ir ................... [" + (if (usb.deviceList.values.any { UsbIr.supports(it) }) "ok" else "--") + "]",
                "decoding rat.png ......... [ok]",
            )
            lateinit var splash: SplashView
            splash = SplashView(this, boot) { frame.removeView(splash); showUi() }
            frame.addView(splash, FrameLayout.LayoutParams(-1, -1))
        } else ui.post(showUi)
        rootFrame = frame
        return frame
    }

    private val versionName get() = packageManager.getPackageInfo(packageName, 0).versionName

    /** Сетка кнопок пульта (12 штук на один экран, как в IrCode Finder). */
    private fun keyGrid(keys: List<Pair<String, Long>>, cols: Int = 2, first: Int = 0): GridLayout {
        val grid = GridLayout(this).apply { columnCount = cols; useDefaultMargins = false }
        val gap = dp(if (cols > 2) 3 else 5)
        val rowH = if (cols > 2) 64 else ((resources.configuration.screenHeightDp - 300) / 6 - 10).coerceIn(60, 110)
        keys.forEachIndexed { i, (label, code) ->
            val k = KeyView(this, label, first + i, code, inverted = label == "POWER")
            k.setOnTouchListener { v, e -> onKeyTouch(v as KeyView, e, label, code) }
            keyViews += k
            grid.addView(k, GridLayout.LayoutParams(GridLayout.spec(i / cols), GridLayout.spec(i % cols, 1f)).apply {
                width = 0; height = dp(rowH)
                setMargins(gap, gap, gap, gap)
            })
        }
        return grid
    }

    /* ---------- Вкладка «Рулетка»: подбор кода по очереди ---------- */

    private lateinit var subtitle: TextView
    private lateinit var tabBoards: TextView
    private lateinit var tabAc: TextView
    private lateinit var boardsPanel: View
    private lateinit var acPanel: View
    private lateinit var tabScripts: TextView
    private lateinit var scriptPanel: View
    private lateinit var tabRoulette: TextView
    private lateinit var mocPanel: View
    private lateinit var mocCode: TextView
    private lateinit var mocInfo: TextView
    private lateinit var mocRecent: TextView
    private lateinit var mocFound: TextView
    private lateinit var mocPlay: TextView
    @Volatile private var mocRun = false
    @Volatile private var mocIdx = 0
    private val mocSent = ArrayDeque<Int>()

    /** Сколько кодов в «Рулетке»: все 256 команд на каждом адресе из [ROULETTE_ADDR]. */
    private val rouletteSize = ROULETTE_ADDR.size * 256

    /** Код номер idx «Рулетки»: адрес idx / 256, команда idx % 256, затем инверсия команды (NEC). */
    private fun mocCodeOf(idx: Int): Long {
        val addr = ROULETTE_ADDR[(idx / 256).coerceIn(0, ROULETTE_ADDR.size - 1)].toLong()
        val cmd = idx and 0xFF
        return (addr shl 16) or (cmd.toLong() shl 8) or ((cmd.inv() and 0xFF).toLong())
    }

    private fun tabButton(label: String, onClick: () -> Unit) = TextView(this).apply {
        text = label
        typeface = Term.mono
        isSingleLine = true
        includeFontPadding = false
        setTextSize(TypedValue.COMPLEX_UNIT_SP, if (Term.prism) 11.5f else if (clean) 13f else 20f)   // пять вкладок в ряд
        gravity = Gravity.CENTER
        setOnClickListener { glitch(it); onClick() }
    }

    private fun styleTab(t: TextView, on: Boolean) {
        t.setTextColor(if (on) Term.onBoxText() else Term.FG)
        t.background = Term.boxBg(this, on)
    }

    private fun showTab(tab: String) {
        if (tab != TAB_ROULETTE) mocRun = false
        if (tab != TAB_BOARDS) scanRun = false
        styleTab(tabBoards, tab == TAB_BOARDS); styleTab(tabAc, tab == TAB_AC); styleTab(tabRoulette, tab == TAB_ROULETTE)
        styleTab(tabProj, tab == TAB_PROJ)
        projPanel.visibility = if (tab == TAB_PROJ) View.VISIBLE else View.GONE
        tabColor?.let { styleTab(it, tab == TAB_COLOR) }
        boardsPanel.visibility = if (tab == TAB_BOARDS) View.VISIBLE else View.GONE
        acPanel.visibility = if (tab == TAB_AC) View.VISIBLE else View.GONE
        styleTab(tabScripts, tab == TAB_SCRIPTS)
        scriptPanel.visibility = if (tab == TAB_SCRIPTS) View.VISIBLE else View.GONE
        styleTab(tabTouch, tab == TAB_TOUCH)
        touchPanel.visibility = if (tab == TAB_TOUCH) View.VISIBLE else View.GONE
        if (tab == TAB_TOUCH) hidAutoConnect() else if (::touchPanel.isInitialized && hidAnyHeld()) hidReleaseAll()
        mocPanel.visibility = if (tab == TAB_ROULETTE) View.VISIBLE else View.GONE
        colorPanel?.visibility = if (tab == TAB_COLOR) View.VISIBLE else View.GONE
        if (::tabLib.isInitialized) styleTab(tabLib, tab == TAB_LIB)
        if (::libPanel.isInitialized) libPanel.visibility = if (tab == TAB_LIB) View.VISIBLE else View.GONE
        if (tab == TAB_LIB) loadLibIndex() else libHideAz()
        if (::tabShow.isInitialized) styleTab(tabShow, tab == TAB_SHOW)
        if (::showPanel.isInitialized) showPanel.visibility = if (tab == TAB_SHOW) View.VISIBLE else View.GONE
        if (tab == TAB_SHOW) showWebLoad()
        subtitle.text = when (tab) {
            TAB_BOARDS -> boardSubtitle()
            TAB_AC -> acSubtitle()
            TAB_SCRIPTS -> "сценарий :: ${scripts.getOrNull(scriptIdx)?.name ?: "—"}"
            TAB_TOUCH -> "тачпад :: krisa37 HID :: " + hidStatusText(hid?.state ?: HidLink.State.OFF)
            TAB_ROULETTE -> "рулетка :: подбор :: NEC"
            TAB_PROJ -> PROJECTORS[projIdx].let { "проектор :: ${it.brand} :: ${projSource(it)}" }
            TAB_COLOR -> if (Term.thermal) "thermal :: palette" else if (Term.blueprint) "blueprint :: оттенок" else if (Term.prism) "призма :: стекло и свет" else "terminal :: phosphor color"
            TAB_LIB -> libSubtitle()
            TAB_SHOW -> "шоу :: саундпад, фото и видео"
            else -> boardSubtitle()
        }
        getPreferences(MODE_PRIVATE).edit().putString(PREF_TAB, tab).apply()
    }

    private var tabColor: TextView? = null
    private lateinit var tabLib: TextView
    private lateinit var tabProj: TextView
    private lateinit var projPanel: View
    private var projIdx = 0

    /**
     * Вкладка PROJ: пульты проекторов NEC, Epson, InFocus, BenQ. Сверху — выбор марки, ниже — 12 кнопок её пульта.
     * Выключение проекторы спрашивают подтверждением — POWER нажимается дважды.
     */
    private var boardIdx = 0
    private fun boardSubtitle() = if (boardIdx == 1) "доска :: MocTec :: NEC 04FB" else "доска :: IRBIS #500202 :: NEC 807F"

    /** Ряд «подвкладок» (марок) под вкладками; [select] вызывается при выборе и сразу для [initial]. */
    private fun chipRow(labels: List<String>, initial: Int, select: (Int, List<TextView>) -> Unit): LinearLayout {
        val chips = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; isBaselineAligned = false }
        val views = ArrayList<TextView>()
        labels.forEachIndexed { i, l ->
            val c = tabButton(l) { views.forEachIndexed { k, v -> styleTab(v, k == i) }; select(i, views) }
                .apply { setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 13f else 18f) }
            views += c
            chips.addView(c, LinearLayout.LayoutParams(0, dp(36), 1f).apply { if (i > 0) leftMargin = dp(6) })
        }
        views.forEachIndexed { k, v -> styleTab(v, k == initial) }
        return chips
    }

    /** Вкладка «Доски»: подвкладки IRBIS и MocTec, у каждой — своя сетка кнопок. */
    private fun buildBoardsPanel(): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        boardIdx = getPreferences(MODE_PRIVATE).getInt(PREF_BOARD, if (getPreferences(MODE_PRIVATE).getString(PREF_TAB, null) == TAB_MOC) 1 else 0).coerceIn(0, 1)
        ensureScripts()
        val grids = listOf(buildIrbis(), withExtras(MOC_KEYS, MOC_MAIN))   // у MocTec полный пульт: основные + «доп.»
        fun show(i: Int) { grids.forEachIndexed { k, g -> g.visibility = if (k == i) View.VISIBLE else View.GONE } }
        p.addView(chipRow(listOf("IRBIS", "MocTec"), boardIdx) { i, _ ->
            boardIdx = i; show(i); extraToggles.forEach { it() }; subtitle.text = boardSubtitle()
            getPreferences(MODE_PRIVATE).edit().putInt(PREF_BOARD, i).apply()
        }, LinearLayout.LayoutParams(-1, -2))
        grids.forEach { p.addView(it, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) }) }
        show(boardIdx)
        return p
    }

    /* ---------- Вкладка «Кондиционеры» ---------- */

    private val ac = Haier.State()
    private lateinit var acInfo: TextView
    private val acRefresh = ArrayList<() -> Unit>()
    private fun acSubtitle() = "кондиционер :: Haier :: ${Haier.MODELS[ac.model]}"

    private fun acLoad() {
        val v = getPreferences(MODE_PRIVATE).getString(PREF_AC, null)?.split(",") ?: return
        runCatching {
            ac.model = v[0].toInt(); ac.power = v[1] == "1"; ac.mode = Haier.Mode.valueOf(v[2]); ac.temp = v[3].toInt()
            ac.fan = Haier.Fan.valueOf(v[4]); ac.swing = v[5] == "1"; ac.vane = Haier.Vane.valueOf(v[6])
            ac.sleep = v[7] == "1"; ac.turbo = v[8] == "1"; ac.timer = v[9].toInt()
        }
    }

    private fun acSave() {
        fun b(x: Boolean) = if (x) "1" else "0"
        getPreferences(MODE_PRIVATE).edit().putString(PREF_AC, listOf(ac.model, b(ac.power), ac.mode.name, ac.temp, ac.fan.name,
            b(ac.swing), ac.vane.name, b(ac.sleep), b(ac.turbo), ac.timer).joinToString(",")).apply()
    }

    /** Изменить состояние кондиционера и сразу отправить его целиком, как настоящий пульт. */
    private fun acSend(btn: Haier.Button, change: () -> Unit) {
        change()
        acSave()
        acRefresh.forEach { it() }
        val bytes = Haier.bytes(ac, btn)
        val tx = current() ?: return say(noTxMessage(), err = true)
        say("> tx haier ${Haier.MODELS[ac.model]} ${if (ac.power) ac.mode.title else "выкл"} ${ac.temp}° [sent]")
        acInfo.text = Haier.hex(bytes)
        val frame = Haier.pattern(bytes)
        io.execute { try { tx.transmit(frame) } catch (e: Exception) { ui.post { say(e.message ?: "Ошибка передачи", err = true) } } }
    }

    /**
     * Пульт кондиционера Haier: термостат 16…30°, питание, режим, скорость, авто-поворот, направление,
     * сон, турбо и таймер выключения. Вверху — выбор одного из трёх форматов пульта Haier.
     */
    private fun buildAcPanel(): View {
        acLoad()
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        p.addView(chipRow(listOf("Haier"), 0) { _, _ -> }, LinearLayout.LayoutParams(-1, -2))
        p.addView(text("Пульт Haier бывает трёх видов. Если кондиционер не отвечает — выберите другой номер пульта.", 13f, Term.DIM)
            .apply { typeface = Term.ru; setPadding(dp(2), dp(8), 0, dp(6)) })
        p.addView(chipRow(Haier.MODELS.mapIndexed { i, m -> "${i + 1} · $m" }, ac.model) { i, _ ->
            ac.model = i; acSave(); subtitle.text = acSubtitle()
        }, LinearLayout.LayoutParams(-1, -2))

        val dial = ThermoDial(this, ac.temp, { if (ac.power) ac.mode.title else "выключен" }) { t ->
            if (t != ac.temp) acSend(if (t > ac.temp) Haier.Button.TEMP_UP else Haier.Button.TEMP_DOWN) { ac.temp = t }
        }
        acRefresh += { dial.set(ac.temp) }
        p.addView(dial, LinearLayout.LayoutParams(-1, dp(260)).apply { topMargin = dp(6) })

        fun row(vararg v: View) = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            v.forEachIndexed { i, x -> addView(x, LinearLayout.LayoutParams(0, dp(54), 1f).apply { if (i > 0) leftMargin = dp(8) }) }
        }
        /** Кнопка с подписью, которая обновляется вместе с состоянием; on — подсветка включённой функции. */
        fun acButton(label: () -> String, on: () -> Boolean = { false }, click: () -> Unit) =
            mocButton(label()) { click() }.apply {
                typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (Term.prism) 12f else 14f)
                val upd = { text = btnLabel(label()); styleTab(this, on()) }
                acRefresh += upd; upd()
            }
        p.addView(row(
            acButton({ "[ − ]" }) { acSend(Haier.Button.TEMP_DOWN) { ac.temp = (ac.temp - 1).coerceAtLeast(16) } },
            acButton({ "[ + ]" }) { acSend(Haier.Button.TEMP_UP) { ac.temp = (ac.temp + 1).coerceAtMost(30) } },
        ), LinearLayout.LayoutParams(-1, -2))
        p.addView(row(
            acButton({ if (ac.power) "[ питание: вкл ]" else "[ питание: выкл ]" }, { ac.power }) { acSend(Haier.Button.POWER) { ac.power = !ac.power } },
            acButton({ "[ режим: ${ac.mode.title} ]" }) { acSend(Haier.Button.MODE) { ac.mode = Haier.Mode.values()[(ac.mode.ordinal + 1) % 5] } },
        ), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        p.addView(row(
            acButton({ "[ скорость: ${ac.fan.title} ]" }) { acSend(Haier.Button.FAN) { ac.fan = Haier.Fan.values()[(ac.fan.ordinal + 1) % 4] } },
            acButton({ "[ авто поворот ]" }, { ac.swing }) { acSend(Haier.Button.SWING) { ac.swing = !ac.swing } },
        ), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        p.addView(row(
            acButton({ "[ направление: ${ac.vane.title} ]" }) { acSend(Haier.Button.SWING) { ac.swing = false; ac.vane = Haier.Vane.values()[(ac.vane.ordinal + 1) % 4] } },
            acButton({ "[ сон ]" }, { ac.sleep }) { acSend(Haier.Button.SLEEP) { ac.sleep = !ac.sleep } },
        ), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        p.addView(row(
            acButton({ "[ турбо ]" }, { ac.turbo }) { acSend(Haier.Button.TURBO) { ac.turbo = !ac.turbo } },
            acButton({ if (ac.timer == 0) "[ таймер выкл: нет ]" else "[ таймер выкл: ${ac.timer} ч ]" }, { ac.timer > 0 }) {
                acSend(Haier.Button.TIMER) { ac.timer = Haier.TIMERS[(Haier.TIMERS.indexOf(ac.timer) + 1) % Haier.TIMERS.size] }
            },
        ), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        acInfo = text("", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(2), dp(10), 0, 0) }
        p.addView(acInfo)
        p.addView(text("Пульт кондиционера при каждом нажатии передаёт всё сразу: режим, температуру, скорость. " +
            "Поэтому приложение запоминает состояние — если кондиционер включали другим пультом, сначала выставьте здесь то же самое.", 12f, Term.DIM)
            .apply { typeface = Term.ru; setPadding(dp(2), dp(6), 0, 0) })
        return p
    }

    private val extraToggles = ArrayList<() -> Unit>()

    /* ---------- IRBIS: найденные команды, «Мои кнопки» (макросы) и сканер ---------- */

    private lateinit var irbisFoundBox: LinearLayout
    private lateinit var macroBox: LinearLayout
    private lateinit var scanPanel: View
    private lateinit var scanBtn: TextView
    private lateinit var scanCode: TextView
    private lateinit var scanInfo: TextView
    private lateinit var scanPlay: TextView
    private lateinit var scanAddrBtn: TextView
    private lateinit var scanSkipBtn: TextView
    private lateinit var scanPaceBtn: TextView
    private lateinit var scanFoundBtn: TextView
    private var scanAddr = IRBIS_ADDR
    @Volatile private var scanCmd = 0
    private var scanSkip = true
    private var scanPace = 1
    @Volatile private var scanRun = false
    private val scanCode0 get() = Scripts.nec(scanAddr, scanCmd)

    /** Подвкладка IRBIS: 12 кнопок пульта, под ними найденные сканером, «Мои кнопки» и сканер. */
    private fun buildIrbis(): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        p.addView(keyGrid(KEYS))
        irbisFoundBox = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        p.addView(irbisFoundBox, LinearLayout.LayoutParams(-1, -2))
        p.addView(text("мои кнопки", 14f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(12), 0, dp(2)) })
        macroBox = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        p.addView(macroBox, LinearLayout.LayoutParams(-1, -2))
        scanPanel = buildScanner().apply { visibility = View.GONE }
        scanBtn = mocButton("") { setScan(scanPanel.visibility != View.VISIBLE) }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 14f else 16f) }
        val add = mocButton("[ + макрос ]") { newMacro() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 14f else 16f) }
        p.addView(LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            addView(add, LinearLayout.LayoutParams(0, dp(48), 1f))
            addView(scanBtn, LinearLayout.LayoutParams(0, dp(48), 1f).apply { leftMargin = dp(6) })
        }, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        p.addView(scanPanel, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        setScan(false)
        extraToggles += { setScan(false) }
        renderFound(); renderMacros()
        return p
    }

    private fun setScan(open: Boolean) {
        if (!open) scanRun = false
        scanPanel.visibility = if (open) View.VISIBLE else View.GONE
        scanBtn.text = btnLabel(if (open) "[ сканер ▴ ]" else "[ сканер ▾ ]")
        styleTab(scanBtn, open)
    }

    /** Найденные сканером команды — отдельной сеткой под пультом (нумерация продолжается с 13). */
    private fun renderFound() {
        if (!::irbisFoundBox.isInitialized) return
        irbisFoundBox.removeAllViews()
        if (Scripts.irbisFound.isEmpty()) return
        irbisFoundBox.addView(text("найденные сканером", 14f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(12), 0, dp(2)) })
        val g = keyGrid(Scripts.irbisFound, cols = 3, first = KEYS.size)
        for (i in 0 until g.childCount) (g.getChildAt(i) as KeyView).alpha = 1f
        irbisFoundBox.addView(g)
        if (::scanFoundBtn.isInitialized) scanFoundBtn.text = btnLabel("[ найденные: ${Scripts.irbisFound.size} ]")
    }

    private fun saveFound() {
        getPreferences(MODE_PRIVATE).edit().putString(PREF_FOUND, Scripts.keysToJson(Scripts.irbisFound)).apply()
        renderFound()
        if (::scanFoundBtn.isInitialized) scanFoundBtn.text = btnLabel("[ найденные: ${Scripts.irbisFound.size} ]")
    }

    /** «Мои кнопки»: сценарии с отметкой «на пульт». Нажать — выполнить (ещё раз — стоп), удерживать — меню. */
    private fun renderMacros() {
        if (!::macroBox.isInitialized) return
        macroBox.removeAllViews()
        val pinned = scripts.filter { it.pin }
        if (pinned.isEmpty()) {
            macroBox.addView(text("нет — нажмите «+ макрос» или в «Сценариях» кнопку «на пульт»", 13f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), 0, 0, 0) })
            return
        }
        pinned.chunked(2).forEach { pair ->
            val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            pair.forEachIndexed { i, s ->
                val b = mocButton("[ ${s.name} ]") { v -> if (scriptRun) scriptRun = false else runScript(s, v as TextView) }.apply {
                    typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 14f else 16f)
                    ellipsize = android.text.TextUtils.TruncateAt.END
                    setOnLongClickListener { macroMenu(s); true }
                }
                row.addView(b, LinearLayout.LayoutParams(0, dp(52), 1f).apply { if (i > 0) leftMargin = dp(6) })
            }
            if (pair.size == 1) row.addView(View(this), LinearLayout.LayoutParams(0, dp(52), 1f).apply { leftMargin = dp(6) })
            macroBox.addView(row, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        }
    }

    private fun macroMenu(s: Scripts.Script) {
        AlertDialog.Builder(this).setTitle(s.name)
            .setItems(arrayOf("Изменить в «Сценариях»", "Переименовать", "Убрать с пульта", "Удалить")) { _, w ->
                when (w) {
                    0 -> openScript(s)
                    1 -> askText("Имя кнопки", s.name) { n -> s.name = n; scriptChanged() }
                    2 -> { s.pin = false; scriptChanged() }
                    else -> AlertDialog.Builder(this).setTitle("Удалить «${s.name}»?").setNegativeButton("Нет", null).setPositiveButton("Удалить") { _, _ ->
                        val i = scripts.indexOf(s)
                        scripts.remove(s); if (scripts.isEmpty()) scripts += Scripts.Script("Сценарий 1")
                        if (scriptIdx >= i && scriptIdx > 0) scriptIdx--
                        scriptChanged()
                    }.showThemed()
                }
            }.showThemed()
    }

    private fun openScript(s: Scripts.Script) {
        scriptIdx = scripts.indexOf(s).coerceAtLeast(0); scriptChanged(); showTab(TAB_SCRIPTS)
    }

    /** Новый макрос: имя, затем редактор блоков с уже поставленным устройством IRBIS. */
    private fun newMacro() {
        askText("Новая кнопка-макрос", "Макрос ${scripts.count { it.pin } + 1}") { n ->
            val s = Scripts.Script(n, mutableListOf(Scripts.Block.Dev(0)), pin = true)
            scripts += s; openScript(s)
            say("> добавляйте блоки «отправить», «ждать», «повторить» — кнопка уже на пульте IRBIS")
        }
    }

    /**
     * Сканер: по одной перебирает команды 00–FF на адресе пульта (по умолчанию IRBIS, 807F).
     * Известные коды можно пропускать. Сработало — «★ сохранить»: код станет кнопкой IRBIS и командой в «Сценариях».
     */
    private fun buildScanner(): View {
        val prefs = getPreferences(MODE_PRIVATE)
        scanAddr = prefs.getInt(PREF_SCAN_ADDR, IRBIS_ADDR); scanCmd = prefs.getInt(PREF_SCAN_CMD, 0).coerceIn(0, 255)
        scanSkip = prefs.getBoolean(PREF_SCAN_SKIP, true); scanPace = prefs.getInt(PREF_SCAN_PACE, 1).coerceIn(0, SCAN_PACE.size - 1)
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        p.addView(text("⚠ Сканер шлёт команды, которых нет на пульте. Доска может открыть сервисное меню, поменять настройки " +
            "или выключиться — авто-режим не оставляйте без присмотра.\n" +
            "1. Направьте телефон на доску, нажмите «▶ авто» (или «▶|» по одной).\n" +
            "2. Доска отреагировала — «пауза», затем «◀» и «⟳», чтобы найти точный код.\n" +
            "3. «★ сработало» — дайте имя, и код станет кнопкой пульта и командой в «Сценариях».", 13f, Term.DIM).apply {
            typeface = Term.ru
            if (Term.prism || Term.thermal || Term.blueprint) { background = Term.boxBg(this@MainActivity); setTextColor(Term.FG); setPadding(dp(12), dp(10), dp(12), dp(10)) }
        })
        val box = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; background = Term.boxBg(this@MainActivity); setPadding(0, dp(10), 0, dp(10)) }
        scanCode = text("", if (clean) 30f else 44f, Term.FG).apply { gravity = Gravity.CENTER; setShadowLayer(dp(8).toFloat(), 0f, 0f, if (Term.thermal) Heat.GLOW else Term.FG) }
        scanInfo = text("", 14f, Term.DIM).apply { typeface = Term.ru; gravity = Gravity.CENTER }
        box.addView(scanCode); box.addView(scanInfo)
        p.addView(box, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        fun small(label: String, click: () -> Unit) = mocButton(label) { click() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 13f else 15f) }
        fun row(h: Int, vararg v: View) = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            v.forEachIndexed { i, x -> addView(x, LinearLayout.LayoutParams(0, dp(h), 1f).apply { if (i > 0) leftMargin = dp(6) }) }
        }
        scanPlay = mocButton("[▶ авто]") { if (scanRun) scanPause() else scanStart() }
        p.addView(row(54, mocButton("[◀]") { scanStep(-1) }, mocButton("[⟳]") { scanStep(0) }, mocButton("[▶|]") { scanStep(+1) }),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        p.addView(row(54, scanPlay, small("[ ★ сработало ]") { scanSave() }), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        scanAddrBtn = small("") {
            askText("Адрес NEC (4 hex-цифры)", "%04X".format(scanAddr)) { t ->
                t.toIntOrNull(16)?.takeIf { t.length <= 4 }?.let { scanAddr = it; scanCmd = 0; scanRender() } ?: say("Нужно 4 hex-цифры, например 807F", err = true)
            }
        }
        scanSkipBtn = small("") { scanSkip = !scanSkip; scanRender() }.apply { setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 12f else 13f) }
        scanPaceBtn = small("") { scanPace = (scanPace + 1) % SCAN_PACE.size; scanRender() }
        p.addView(row(44, scanAddrBtn, scanSkipBtn, scanPaceBtn), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        scanFoundBtn = small("") { manageFound() }
        p.addView(row(44, small("[ с 00 ]") { scanPause(); scanCmd = 0; scanRender() }, scanFoundBtn), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        scanRender()
        return p
    }

    private fun scanRender() {
        val c = scanCode0
        scanCode.text = "%04X %04X".format(c ushr 16, c and 0xFFFF)
        scanInfo.text = "команда 0x%02X · %d / 256 · ".format(scanCmd, scanCmd + 1) + (Scripts.knownLabel(c)?.let { "известна: $it" } ?: "новая")
        scanAddrBtn.text = btnLabel("[ адрес %04X ]".format(scanAddr))
        scanSkipBtn.text = btnLabel(if (scanSkip) "[ только новые ]" else "[ все коды ]")
        scanPaceBtn.text = btnLabel("[ темп ${Scripts.fmt(SCAN_PACE[scanPace] / 1000.0)} с ]")
        scanFoundBtn.text = btnLabel("[ найденные: ${Scripts.irbisFound.size} ]")
        getPreferences(MODE_PRIVATE).edit().putInt(PREF_SCAN_ADDR, scanAddr).putInt(PREF_SCAN_CMD, scanCmd)
            .putBoolean(PREF_SCAN_SKIP, scanSkip).putInt(PREF_SCAN_PACE, scanPace).apply()
    }

    /** Следующая (dir = ±1) команда с учётом «без известных»; −1, если дальше ничего нет. */
    private fun scanNext(from: Int, dir: Int): Int {
        var i = from + dir
        while (i in 0..255) { if (!scanSkip || Scripts.knownLabel(Scripts.nec(scanAddr, i)) == null) return i; i += dir }
        return -1
    }

    private fun scanSend(tx: IrTransmitter) {
        val c = scanCode0
        tx.transmit(Nec.withGap(Nec.frame(c)))
        ui.post { say("> tx скан 0x%08X [sent]".format(c)) }
    }

    private fun scanStep(dir: Int) {
        if (scanRun) scanPause()
        val tx = current() ?: return say(noTxMessage(), err = true)
        if (dir != 0) { val n = scanNext(scanCmd, dir); if (n < 0) return say(if (dir > 0) "> дальше команд нет (FF)" else "> это первая команда"); scanCmd = n }
        scanRender()
        io.execute { try { scanSend(tx) } catch (e: Exception) { ui.post { say(e.message ?: "Ошибка передачи", err = true) } } }
    }

    private fun scanStart() {
        val tx = current() ?: return say(noTxMessage(), err = true)
        if (scanSkip && Scripts.knownLabel(scanCode0) != null) scanCmd = scanNext(scanCmd, 1).takeIf { it >= 0 } ?: 0
        scanRun = true
        scanPlay.text = btnLabel("[|| пауза]"); styleTab(scanPlay, true)
        window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        val pace = SCAN_PACE[scanPace]
        bgStart("Сканер IRBIS: адрес %04X".format(scanAddr))
        io.execute {
            try {
                while (scanRun) {
                    scanSend(tx)
                    ui.post { scanRender() }
                    var left = pace
                    while (left > 0 && scanRun) { Thread.sleep(minOf(left, 100L)); left -= 100 }
                    if (!scanRun) break
                    val n = scanNext(scanCmd, 1)
                    if (n < 0) { scanRun = false; ui.post { say("> сканер прошёл все команды адреса %04X".format(scanAddr), ok = true) }; break }
                    scanCmd = n
                }
            } catch (e: Exception) { ui.post { say(e.message ?: "Ошибка передачи", err = true) } }
            ui.post { scanPause(quiet = true) }
        }
    }

    private fun scanPause(quiet: Boolean = false) {
        if (!quiet && scanRun) say("> пауза на 0x%08X".format(scanCode0))
        scanRun = false
        scanPlay.text = btnLabel("[▶ авто]"); styleTab(scanPlay, false)
        window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        scanRender()
        bgEnd()
    }

    private fun scanSave() {
        if (scanRun) scanPause()
        val c = scanCode0
        Scripts.knownLabel(c)?.let { return say("> этот код уже есть: $it") }
        askText("Что сделала доска? (имя кнопки)", "CMD %02X".format(scanCmd)) { n ->
            Scripts.irbisFound = Scripts.irbisFound + (n to c); saveFound()
            say("> «$n» (0x%08X) — новая кнопка IRBIS".format(c), ok = true)
        }
    }

    private fun manageFound() {
        val f = Scripts.irbisFound
        if (f.isEmpty()) return say("> пока ничего не найдено")
        AlertDialog.Builder(this).setTitle("Найденные команды")
            .setItems(f.map { "${it.first} · %08X".format(it.second) }.toTypedArray()) { _, w ->
                val (l, c) = f[w]
                AlertDialog.Builder(this).setTitle(l).setItems(arrayOf("Переименовать", "Удалить")) { _, a ->
                    if (a == 0) askText("Имя кнопки", l) { n -> Scripts.irbisFound = Scripts.irbisFound.map { if (it.second == c) n to c else it }; saveFound() }
                    else { Scripts.irbisFound = Scripts.irbisFound.filter { it.second != c }; saveFound() }
                }.showThemed()
            }.showThemed()
    }

    /**
     * Основные кнопки пульта сеткой в 3 колонки, под ними — кнопка «доп.», которая раскрывает остальные.
     * Нумерация сквозная. При смене марки или подвкладки меню сворачивается.
     */
    private fun withExtras(keys: List<Pair<String, Long>>, main: Int): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        p.addView(keyGrid(keys.take(main), cols = 3))
        val extra = keyGrid(keys.drop(main), cols = 3, first = main).apply { visibility = View.GONE }
        lateinit var btn: TextView
        fun set(open: Boolean) {
            extra.visibility = if (open) View.VISIBLE else View.GONE
            btn.text = btnLabel(if (open) "[ доп. ▴ ]" else "[ доп. ▾ ]")
            styleTab(btn, open)
        }
        btn = mocButton("[ доп. ▾ ]") { set(extra.visibility != View.VISIBLE) }.apply {
            typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 14f else 16f)
        }
        set(false)
        extraToggles += { set(false) }
        p.addView(btn, LinearLayout.LayoutParams(-1, dp(48)).apply { topMargin = dp(8) })
        p.addView(extra, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        return p
    }

    /* ---------- Вкладка «Сценарии»: редактор из блоков ---------- */

    private var scripts: MutableList<Scripts.Script> = ArrayList()
    private var scriptIdx = 0
    @Volatile private var scriptRun = false
    private lateinit var scriptList: LinearLayout
    private lateinit var scriptName: TextView
    private lateinit var scriptPlay: TextView
    private val blockRows = ArrayList<TextView>()
    private val script get() = scripts[scriptIdx]

    private var scriptsLoaded = false
    /** Загрузить сценарии и найденные команды (один раз); при первом запуске 1.30 — добавить готовые макросы. */
    private fun ensureScripts() {
        if (scriptsLoaded) return
        scriptsLoaded = true
        val prefs = getPreferences(MODE_PRIVATE)
        Scripts.irbisFound = Scripts.keysFromJson(prefs.getString(PREF_FOUND, null))
        scripts = Scripts.fromJson(prefs.getString(PREF_SCRIPTS, null))
        if (scripts.isEmpty()) scripts += Scripts.example()
        if (!prefs.getBoolean(PREF_MACROS_SEEDED, false)) {
            scripts.addAll(Scripts.presets())
            prefs.edit().putBoolean(PREF_MACROS_SEEDED, true).putString(PREF_SCRIPTS, Scripts.toJson(scripts)).apply()
        }
        scriptIdx = prefs.getInt(PREF_SCRIPT_CUR, 0).coerceIn(0, scripts.size - 1)
    }

    private fun scriptsSave() {
        getPreferences(MODE_PRIVATE).edit().putString(PREF_SCRIPTS, Scripts.toJson(scripts)).putInt(PREF_SCRIPT_CUR, scriptIdx).apply()
    }

    /**
     * Сценарий — список блоков: устройство, команда, задержка, цикл ×N … конец цикла.
     * «▶ Отправить» выполняет его по порядку, текущий блок подсвечивается; «■ Стоп» — прервать.
     */
    private fun buildScriptPanel(): View {
        ensureScripts()
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        p.addView(text("Как в Scratch: блоки из палитры нажмите или перетащите в сценарий (удерживайте). Нажатие на блок — изменить, " +
            "перетащить — переставить или в корзину. Команда идёт устройству из блока «устройство» выше неё.", 13f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(2), 0, 0, dp(8)) })
        // имя сценария: нажать — выбрать другой; «новый», «имя», «удалить»
        scriptName = mocButton("") { pickScript() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 14f else 17f) }
        p.addView(scriptName, LinearLayout.LayoutParams(-1, dp(50)))
        fun small(label: String, click: () -> Unit) = mocButton(label) { click() }.apply {
            typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (Term.prism) 11f else 13f)
        }
        fun row(vararg v: View) = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            v.forEachIndexed { i, x -> addView(x, LinearLayout.LayoutParams(0, dp(44), 1f).apply { if (i > 0) leftMargin = dp(6) }) }
        }
        p.addView(row(
            small("[ новый ]") { askText("Новый сценарий", "Сценарий ${scripts.size + 1}") { n -> scripts += Scripts.Script(n); scriptIdx = scripts.size - 1; scriptChanged() } },
            small("[ имя ]") { askText("Имя сценария", script.name) { n -> script.name = n; scriptChanged() } },
            small("") { script.pin = !script.pin; scriptChanged(); say(if (script.pin) "> «${script.name}» — кнопка на пульте IRBIS" else "> «${script.name}» убран с пульта") }.also { pinBtn = it },
            small("[ удалить ]") {
                AlertDialog.Builder(this).setTitle("Удалить «${script.name}»?").setNegativeButton("Нет", null).setPositiveButton("Удалить") { _, _ ->
                    scripts.removeAt(scriptIdx); if (scripts.isEmpty()) scripts += Scripts.Script("Сценарий 1")
                    scriptIdx = scriptIdx.coerceAtMost(scripts.size - 1); scriptChanged()
                }.showThemed()
            },
        ), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })

        // палитра блоков (как в Scratch): категории сверху, блоки — лентой; нажать — добавить в конец, удерживать — перетащить
        p.addView(buildPalette(), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        scriptList = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(0, dp(6), 0, dp(6)) }
        p.addView(scriptList, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        // корзина: перетащите сюда блок, чтобы удалить
        val trash = text("✕  перетащите блок сюда, чтобы удалить", 13f, Term.DIM).apply {
            typeface = Term.ru; gravity = Gravity.CENTER; background = Term.boxBg(this@MainActivity)
            setOnDragListener(dropTarget({ -2 }))
        }
        p.addView(trash, LinearLayout.LayoutParams(-1, dp(40)).apply { topMargin = dp(6) })

        scriptPlay = mocButton("[ ▶ Отправить ]") { if (scriptRun) scriptRun = false else runScript() }
        p.addView(scriptPlay, LinearLayout.LayoutParams(-1, dp(58)).apply { topMargin = dp(12) })
        scriptChanged()
        return p
    }

    private lateinit var pinBtn: TextView

    private fun scriptChanged() {
        scriptsSave()
        scriptName.text = btnLabel("[ ${script.name} ▾ ]")
        pinBtn.text = btnLabel(if (script.pin) "[ ✓ на пульте ]" else "[ на пульт ]"); styleTab(pinBtn, script.pin)
        renderMacros()
        if (::subtitle.isInitialized && ::scriptPanel.isInitialized && scriptPanel.visibility == View.VISIBLE) subtitle.text = "сценарий :: ${script.name}"
        renderBlocks()
    }

    /** Откуда тащат блок: из сценария (индекс) или из палитры (что создать). */
    private class DragSrc(val index: Int = -1, val make: (() -> Unit)? = null, val place: ((Int) -> Unit)? = null)
    private val shapes = HashMap<Int, Scratch.Shape>()

    private fun blockLabel(b: Scripts.Block, cat: Scratch.Cat): CharSequence {
        val sb = android.text.SpannableStringBuilder()
        Scratch.parts(b).forEach { (t, kind) ->
            val st = sb.length; sb.append(t)
            if (kind > 0) sb.setSpan(Scratch.Field(kind == 1, cat, resources.displayMetrics.density), st, sb.length, 0)
        }
        return sb
    }

    private fun blockText(label: CharSequence, shape: Scratch.Shape) = TextView(this).apply {
        text = label; setTextColor(shape.cat.ink); typeface = android.graphics.Typeface.create(Term.ru, android.graphics.Typeface.BOLD)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f); isSingleLine = true; ellipsize = android.text.TextUtils.TruncateAt.END
        gravity = Gravity.CENTER_VERTICAL; background = shape
        setPadding(dp(12), dp(4), dp(10), dp(4) + shape.bump.toInt())
    }

    /** Цель для перетаскивания: [pos] — куда вставить (-2 — корзина). */
    private fun dropTarget(pos: () -> Int) = View.OnDragListener { v, e ->
        when (e.action) {
            android.view.DragEvent.ACTION_DRAG_STARTED -> true
            android.view.DragEvent.ACTION_DRAG_ENTERED -> { v.alpha = 0.55f; true }
            android.view.DragEvent.ACTION_DRAG_EXITED, android.view.DragEvent.ACTION_DRAG_ENDED -> { v.alpha = 1f; true }
            android.view.DragEvent.ACTION_DROP -> {
                v.alpha = 1f
                val src = e.localState as? DragSrc ?: return@OnDragListener false
                val to = pos()
                when {
                    to == -2 -> if (src.index >= 0) { Scripts.remove(script, src.index); scriptChanged() }
                    src.index >= 0 -> if (Scripts.move(script, src.index, to)) scriptChanged()
                    else -> src.place?.invoke(to)
                }
                true
            }
            else -> true
        }
    }

    private fun startDrag(v: View, src: DragSrc): Boolean {
        v.startDragAndDrop(android.content.ClipData.newPlainText("block", ""), View.DragShadowBuilder(v), src, 0)
        return true
    }

    /** Рисует сценарий: шапка «когда нажата ▶», под ней блоки; цикл — C-блок с содержимым внутри. */
    private fun renderBlocks() {
        scriptList.removeAllViews(); blockRows.clear(); shapes.clear()
        val d = resources.displayMetrics.density
        val hatShape = Scratch.Shape(Scratch.EVENT, 1, d)
        val hat = blockText("когда нажата  ▶ Отправить", hatShape).apply {
            setPadding(dp(12), dp(18), dp(10), dp(4) + hatShape.bump.toInt()); setOnDragListener(dropTarget { 0 })
        }
        scriptList.addView(hat, LinearLayout.LayoutParams(-2, dp(60)).apply { })
        fun stack(into: LinearLayout, from: Int, to: Int) {
            var i = from
            while (i < to) {
                val b = script.blocks[i]; val idx = i
                if (b == Scripts.Block.End) { i++; continue }
                val cat = Scratch.cat(b)
                val lp = LinearLayout.LayoutParams(-2, -2).apply { topMargin = -(5 * d).toInt() }
                if (b is Scripts.Block.Loop) {
                    val end = Scripts.rangeEnd(script, i)
                    val shape = Scratch.Shape(cat, 2, d, top = 44 * d, arm = 16 * d, bottom = 22 * d)
                    val c = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; background = shape; minimumWidth = dp(200) }
                    val head = blockText(blockLabel(b, cat), Scratch.Shape(cat, 0, d)).apply {
                        background = null; setPadding(dp(12), dp(4), dp(10), dp(4))
                        setOnClickListener { glitch(it); editBlock(idx) }
                        setOnLongClickListener { startDrag(c, DragSrc(idx)) }
                        setOnDragListener(dropTarget { idx + 1 })
                    }
                    c.addView(head, LinearLayout.LayoutParams(-2, dp(44)))
                    val body = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; minimumHeight = dp(26); setOnDragListener(dropTarget { idx + 1 }) }
                    stack(body, i + 1, if (script.blocks.getOrNull(end) == Scripts.Block.End) end else end + 1)
                    c.addView(body, LinearLayout.LayoutParams(-2, -2).apply { leftMargin = dp(16); topMargin = dp(5) })
                    c.addView(View(this), LinearLayout.LayoutParams(dp(1), dp(22) + shape.bump.toInt()))
                    shapes[idx] = shape; blockRows += head
                    into.addView(c, lp)
                    i = end + 1
                } else {
                    val shape = Scratch.Shape(cat, 0, d)
                    val v = blockText(blockLabel(b, cat), shape).apply {
                        minHeight = dp(44)
                        setOnClickListener { glitch(it); editBlock(idx) }
                        setOnLongClickListener { startDrag(it, DragSrc(idx)) }
                        setOnDragListener(dropTarget { Scripts.rangeEnd(script, idx) + 1 })
                    }
                    shapes[idx] = shape; blockRows += v
                    into.addView(v, lp)
                    i++
                }
            }
        }
        stack(scriptList, 0, script.blocks.size)
        if (script.blocks.isEmpty()) scriptList.addView(text("перетащите или нажмите блок в палитре выше", 13f, Term.DIM).apply {
            typeface = Term.ru; setPadding(dp(4), dp(8), 0, 0) })
    }

    /** Подсветка выполняемого блока белой обводкой (как в Scratch). */
    private fun markBlock(i: Int) { shapes.forEach { (k, sh) -> val on = k == i; if (sh.lit != on) { sh.lit = on; sh.invalidateSelf() } }; scriptList.invalidate() }

    private var paletteCat = 0
    private lateinit var paletteRow: LinearLayout

    /** Палитра: «Устройства», «Команды», «Управление». */
    private fun buildPalette(): View {
        val box = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        box.addView(chipRow(listOf("Устройства", "Команды", "Управление"), paletteCat) { i, _ -> paletteCat = i; fillPalette() }.apply {
            for (k in 0 until childCount) (getChildAt(k) as TextView).apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (Term.prism) 11f else 13f) }
        }, LinearLayout.LayoutParams(-1, -2))
        paletteRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; setPadding(0, dp(8), 0, dp(4)) }
        box.addView(android.widget.HorizontalScrollView(this).apply { isHorizontalScrollBarEnabled = false; addView(paletteRow) },
            LinearLayout.LayoutParams(-1, -2))
        fillPalette()
        return box
    }

    private fun fillPalette() {
        paletteRow.removeAllViews()
        val d = resources.displayMetrics.density
        fun item(b: Scripts.Block, place: (Int) -> Unit) {
            val cat = Scratch.cat(b)
            val v = blockText(blockLabel(b, cat), Scratch.Shape(cat, 0, d)).apply {
                minHeight = dp(44)
                setOnClickListener { glitch(it); place(script.blocks.size) }
                setOnLongClickListener { startDrag(it, DragSrc(place = place)) }
            }
            paletteRow.addView(v, LinearLayout.LayoutParams(-2, -2).apply { rightMargin = dp(8) })
        }
        when (paletteCat) {
            0 -> Scripts.DEVICES.forEachIndexed { i, _ -> item(Scripts.Block.Dev(i)) { at -> insertAt(at, Scripts.Block.Dev(i)) } }
            1 -> {
                item(Scripts.Block.Cmd("кнопка", 0)) { at -> addCommand(insertAt = at) }
                item(Scripts.Block.Ac()) { at -> editAc(null, at) }
            }
            else -> {
                item(Scripts.Block.Delay(1.0)) { at -> insertAt(at, Scripts.Block.Delay(1.0)) }
                item(Scripts.Block.Loop(3)) { at -> insertAt(at, Scripts.Block.Loop(3), Scripts.Block.End) }
            }
        }
    }

    private fun insertAt(at: Int, vararg b: Scripts.Block) {
        script.blocks.addAll(at.coerceIn(0, script.blocks.size), b.toList()); scriptChanged()
    }

    private fun pickScript() {
        AlertDialog.Builder(this).setTitle("Сценарии")
            .setSingleChoiceItems(scripts.map { it.name }.toTypedArray(), scriptIdx) { d, w -> d.dismiss(); scriptIdx = w; scriptChanged() }
            .showThemed()
    }

    /** Выбор устройства: для нового блока ([edit] = null) или для изменения существующего. */
    private fun pickDevice(edit: Scripts.Block.Dev?) {
        AlertDialog.Builder(this).setTitle("Устройство")
            .setItems(Scripts.DEVICES.map { it.title }.toTypedArray()) { _, w -> if (edit != null) { edit.device = w; scriptChanged() } else insertAt(script.blocks.size, Scripts.Block.Dev(w)) }
            .showThemed()
    }

    private fun addCommand(replaceAt: Int = -1, insertAt: Int = script.blocks.size) {
        val dev = Scripts.deviceAt(script, if (replaceAt >= 0) replaceAt else insertAt - 1)
        if (dev < 0) { say("Сначала поставьте выше блок «устройство»", err = true); paletteCat = 0; fillPalette(); return }
        val d = Scripts.DEVICES[dev]
        if (d.acModel >= 0) { if (replaceAt >= 0) editAc(script.blocks[replaceAt] as? Scripts.Block.Ac) else editAc(null, insertAt); return }
        AlertDialog.Builder(this).setTitle(d.title)
            .setItems(d.keys.map { it.first }.toTypedArray()) { _, w ->
                val (l, c) = d.keys[w]
                if (replaceAt >= 0) { script.blocks[replaceAt] = Scripts.Block.Cmd(l, c); scriptChanged() } else insertAt(insertAt, Scripts.Block.Cmd(l, c))
            }.showThemed()
    }

    /** Команда кондиционеру: питание, режим, температура, скорость — кнопками, которые перебирают значения. */
    private fun editAc(edit: Scripts.Block.Ac?, at: Int = script.blocks.size) {
        val b = edit ?: Scripts.Block.Ac(ac.power, ac.mode, ac.temp, ac.fan)
        val box = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(dp(20), dp(8), dp(20), 0) }
        val rows = ArrayList<() -> Unit>()
        fun cyc(label: () -> String, click: () -> Unit) = TextView(this).apply {
            typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f); gravity = Gravity.CENTER; setPadding(0, dp(10), 0, dp(10))
            val upd = { text = label() }; rows += upd; upd()
            setOnClickListener { click(); rows.forEach { it() } }
        }
        box.addView(cyc({ "питание: " + if (b.power) "вкл" else "выкл" }) { b.power = !b.power })
        box.addView(cyc({ "режим: " + b.mode.title }) { b.mode = Haier.Mode.values()[(b.mode.ordinal + 1) % 5] })
        box.addView(cyc({ "температура: ${b.temp}° (нажмите: +1)" }) { b.temp = if (b.temp >= 30) 16 else b.temp + 1 })
        box.addView(cyc({ "скорость: " + b.fan.title }) { b.fan = Haier.Fan.values()[(b.fan.ordinal + 1) % 4] })
        AlertDialog.Builder(this).setTitle("Кондиционер").setView(box).setNegativeButton("Отмена", null)
            .setPositiveButton("OK") { _, _ -> if (edit != null) scriptChanged() else insertAt(at, b) }.showThemed()
    }

    private fun editBlock(i: Int) {
        when (val b = script.blocks[i]) {
            is Scripts.Block.Dev -> pickDevice(b)
            is Scripts.Block.Cmd -> addCommand(i)
            is Scripts.Block.Ac -> editAc(b)
            is Scripts.Block.Delay -> askNumber("Задержка, секунд", Scripts.fmt(b.sec)) { v -> b.sec = v.coerceIn(0.1, 600.0); scriptChanged() }
            is Scripts.Block.Loop -> askNumber("Сколько раз повторить", b.times.toString(), integer = true) { v -> b.times = v.toInt().coerceIn(1, 999); scriptChanged() }
            Scripts.Block.End -> say("Конец цикла: перемещайте его стрелками ↑ ↓")
        }
    }

    private fun askText(title: String, value: String, ok: (String) -> Unit) {
        val e = android.widget.EditText(this).apply { setText(value); setSelection(value.length); setSingleLine() }
        AlertDialog.Builder(this).setTitle(title).setView(e).setNegativeButton("Отмена", null)
            .setPositiveButton("OK") { _, _ -> e.text.toString().trim().takeIf { it.isNotEmpty() }?.let(ok) }.showThemed()
    }

    private fun askNumber(title: String, value: String, integer: Boolean = false, ok: (Double) -> Unit) {
        val e = android.widget.EditText(this).apply {
            setText(value); setSelection(value.length); setSingleLine()
            inputType = android.text.InputType.TYPE_CLASS_NUMBER or (if (integer) 0 else android.text.InputType.TYPE_NUMBER_FLAG_DECIMAL)
        }
        AlertDialog.Builder(this).setTitle(title).setView(e).setNegativeButton("Отмена", null)
            .setPositiveButton("OK") { _, _ -> e.text.toString().replace(',', '.').toDoubleOrNull()?.let(ok) }.showThemed()
    }

    /* ---------- Работа при выключенном экране ---------- */

    /** Запущено что-то долгое (сценарий, макрос, сканер, рулетка) — держим службу с уведомлением, чтобы не уснуть. */
    private fun bgStart(title: String) {
        RunService.onStop = { ui.post { scriptRun = false; scanRun = false; mocRun = false } }
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED
            && !getPreferences(MODE_PRIVATE).getBoolean(PREF_NOTIF_ASKED, false)) {
            getPreferences(MODE_PRIVATE).edit().putBoolean(PREF_NOTIF_ASKED, true).apply()
            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 37)   // уведомление с кнопкой «Стоп»; без него всё равно работает
        }
        RunService.start(this, title)
    }

    /** Всё долгое закончилось — отпускаем службу. */
    private fun bgEnd() { if (!scriptRun && !scanRun && !mocRun) RunService.stop(this) }

    /** Выполнить сценарий [s]; [btn] — кнопка-макрос, которая подсвечивается, пока он идёт. */
    private fun runScript(s: Scripts.Script = script, btn: TextView? = null) {
        val tx = current() ?: return say(noTxMessage(), err = true)
        if (s.blocks.isEmpty()) return say("Сценарий пуст", err = true)
        scriptRun = true
        scriptPlay.text = btnLabel("[ ■ Стоп ]"); styleTab(scriptPlay, true)
        btn?.let { styleTab(it, true) }
        window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)   // экран не гаснет, пока идёт сценарий
        say("> сценарий «${s.name}»: старт")
        bgStart("Выполняется «${s.name}»")
        io.execute {
            var err: String? = null
            try {
                Scripts.run(s, send = { frame, what -> tx.transmit(frame); ui.post { say("> tx $what [sent]") } },
                    mark = { i -> ui.post { if (s === script) markBlock(i) } },
                    stopped = { !scriptRun })
            } catch (e: Exception) { err = e.message ?: "Ошибка передачи" }
            ui.post {
                val stoppedByUser = !scriptRun
                scriptRun = false
                window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                scriptPlay.text = btnLabel("[ ▶ Отправить ]"); styleTab(scriptPlay, false)
                btn?.let { styleTab(it, false) }
                markBlock(-1)
                bgEnd()
                if (err != null) say(err!!, err = true) else say(if (stoppedByUser) "> сценарий остановлен" else "> сценарий выполнен", ok = !stoppedByUser)
            }
        }
    }

    /* ---------- Вкладка «Тачпад»: мышь и клавиатура через донгл krisa37 HID ---------- */

    private var hid: HidLink? = null
    private lateinit var tabTouch: TextView
    private lateinit var touchPanel: View
    private lateinit var hidStatus: TextView
    private lateinit var hidBtn: TextView
    private lateinit var hidLangBtn: TextView
    private var hidSens = 1f
    private var hidLang = 0
    private var hidWantConnect = false
    /** Комбинации смены раскладки: подпись, модификаторы, клавиша. */
    private val HID_LANG = listOf(
        Triple("Alt+Shift", HidLink.ALT or HidLink.SHIFT, 0), Triple("Win+Space", HidLink.WIN, 0x2C),
        Triple("Ctrl+Shift", HidLink.CTRL or HidLink.SHIFT, 0), Triple("Ctrl+Space", HidLink.CTRL, 0x2C))

    /** 8 случайных байт — по ним донгл узнаёт «свой» телефон (первый подключившийся). */
    private fun hidToken(): ByteArray {
        val prefs = getPreferences(MODE_PRIVATE)
        prefs.getString("hid_token", null)?.takeIf { it.length == 16 }?.let { h -> return ByteArray(8) { h.substring(it * 2, it * 2 + 2).toInt(16).toByte() } }
        val t = ByteArray(8).also { java.security.SecureRandom().nextBytes(it) }
        prefs.edit().putString("hid_token", t.joinToString("") { "%02x".format(it) }).apply()
        return t
    }

    private fun hidLink(): HidLink = hid ?: HidLink(this, hidToken()) { s, msg -> hidRender(s, msg) }
        .also { l ->
            l.address = getPreferences(MODE_PRIVATE).getString("hid_addr", null); hid = l
            l.onForget = { getPreferences(MODE_PRIVATE).edit().remove("hid_addr").apply(); say("> прежний донгл не отвечает — ищу заново") }
            l.onChoose = { list ->
                AlertDialog.Builder(this).setTitle("Рядом несколько донглов — ближний сверху")
                    .setItems(list.map { it.second }.toTypedArray()) { _, w -> l.choose(list[w].first) }
                    .setNegativeButton("Отмена", null).showThemed()
            }
            l.onInfoExtra = { runOnUiThread { refreshWifiStatus() } }
        }

    private var wifiStatusView: TextView? = null
    private fun refreshWifiStatus() {
        val v = wifiStatusView ?: return
        val l = hid
        // адрес: имя krisa37.local удобнее IP, если прошивка его сообщает
        val addr = l?.wifiHost?.ifEmpty { l.wifiIp } ?: ""
        v.text = when {
            l == null || l.state == HidLink.State.OFF -> "донгл не подключён"
            l.wifiMode.isEmpty() -> "Wi-Fi недоступен — нужна прошивка v2 («сеть»)"
            l.wifiMode == "off" -> "Wi-Fi выключен"
            l.wifiMode == "ap" -> "своя точка · откройте http://" + addr.ifEmpty { "192.168.4.1" } + " · сеть «krisa37-hid»"
            l.wifiMode == "sta" -> "домашняя сеть · " + (if (addr.isNotEmpty()) "откройте http://$addr" else "подключение…")
            else -> l.wifiMode
        }
    }

    private fun promptWifiSta() {
        val l = hid
        if (l == null || l.state == HidLink.State.OFF) { say("> донгл не подключён — [ подключить ]", err = true); return }
        val box = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(dp(20), dp(8), dp(20), 0) }
        val eSsid = android.widget.EditText(this).apply { hint = "имя сети (Wi-Fi)"; setSingleLine() }
        val ePass = android.widget.EditText(this).apply { hint = "пароль сети"; setSingleLine() }
        box.addView(eSsid); box.addView(ePass)
        AlertDialog.Builder(this).setTitle("Домашняя сеть Wi-Fi")
            .setMessage("Донгл войдёт в эту сеть. Телефон должен быть в той же сети.")
            .setView(box).setNegativeButton("Отмена", null)
            .setPositiveButton("Подключить") { _, _ ->
                val ssid = eSsid.text.toString().trim()
                if (ssid.isEmpty()) { say("> укажите имя сети", err = true); return@setPositiveButton }
                hidSend { wifi(2, ssid, ePass.text.toString()) }
                say("> донгл подключается к «$ssid» — адрес появится в статусе", ok = true)
            }.showThemed()
    }

    private fun hidStatusText(s: HidLink.State) = when (s) {
        HidLink.State.OFF -> "не подключён"
        HidLink.State.SCANNING -> "поиск…"
        HidLink.State.CONNECTING -> "подключение…"
        HidLink.State.READY -> "подключён"
        HidLink.State.USB_OFF -> if (hid?.c3 == true) "подключён · подключите «krisa37 HID» в Bluetooth доски" else "подключён · доска не видит USB"
        HidLink.State.DENIED -> "донгл привязан к другому телефону — удерживайте BOOT 3 с"
    }

    private fun hidRender(s: HidLink.State, msg: String?) {
        if (!::hidStatus.isInitialized) return
        hidStatus.text = hidStatusText(s)
        val on = s != HidLink.State.OFF
        if (!on && hidAnyHeld()) {   // донгл всё отпустил сам — снимаем подсветку залипших
            stickyMods = 0; mouseLatch = 0
            stickyBtns.forEach { (b, _) -> styleTab(b, false) }
            mouseBtns.forEach { (b, _) -> styleTab(b, false) }
            heldKeys.forEach { (b, _) -> styleTab(b, false) }; heldKeys.clear()
        }
        if (!on) ledSentThisLink = false
        if ((s == HidLink.State.READY || s == HidLink.State.USB_OFF) && !ledSentThisLink) {
            ledSentThisLink = true
            if (ledMode != 0) ledSendNow()        // свой цвет — сразу после привязки
        }
        ledRender()
        hidBtn.text = btnLabel(if (on) "[ отключить ]" else "[ подключить ]"); styleTab(hidBtn, on)
        refreshWifiStatus()
        if (s == HidLink.State.READY || s == HidLink.State.USB_OFF) {
            hid?.address?.let { getPreferences(MODE_PRIVATE).edit().putString("hid_addr", it).apply() }
            if (s == HidLink.State.READY) say("> донгл krisa37 HID подключён", ok = true)
        }
        if (s == HidLink.State.DENIED) say("Донгл привязан к другому телефону — удерживайте на нём BOOT 3 секунды", err = true)
        msg?.let { say("> $it", err = s == HidLink.State.OFF) }
        if (::touchPanel.isInitialized && touchPanel.visibility == View.VISIBLE) subtitle.text = "тачпад :: krisa37 HID :: " + hidStatusText(s)
    }

    private fun hidPerms(): Array<String> = if (Build.VERSION.SDK_INT >= 31)
        arrayOf(android.Manifest.permission.BLUETOOTH_SCAN, android.Manifest.permission.BLUETOOTH_CONNECT)
        else arrayOf(android.Manifest.permission.ACCESS_FINE_LOCATION)

    private fun hidHasPerms() = hidPerms().all { checkSelfPermission(it) == android.content.pm.PackageManager.PERMISSION_GRANTED }

    private fun hidConnect() {
        if (!hidHasPerms()) { hidWantConnect = true; requestPermissions(hidPerms(), REQ_BT); return }
        val l = hidLink()
        if (!l.bluetoothOn) {
            say("> включите Bluetooth и нажмите «подключить» ещё раз")
            runCatching { @Suppress("DEPRECATION", "MissingPermission") startActivity(Intent(android.bluetooth.BluetoothAdapter.ACTION_REQUEST_ENABLE)) }
            return
        }
        l.connect()
    }

    /** Открыли вкладку: если донгл уже знаком и разрешения есть — подключаемся сами. */
    private fun hidAutoConnect() {
        if (hid?.state?.let { it != HidLink.State.OFF } == true) return
        if (getPreferences(MODE_PRIVATE).getString("hid_addr", null) == null || !hidHasPerms()) return
        if (hidLink().bluetoothOn) hidLink().connect()
    }

    override fun onRequestPermissionsResult(code: Int, perms: Array<out String>, res: IntArray) {
        super.onRequestPermissionsResult(code, perms, res)
        if (code == REQ_BT && hidWantConnect) {
            hidWantConnect = false
            if (hidHasPerms()) hidConnect() else say("Без доступа к Bluetooth тачпад не работает", err = true)
        }
    }

    /** Команда донглу; не подключены — подсказка в журнал. */
    private fun hidSend(cmd: HidLink.() -> Boolean) {
        val l = hid
        if (l == null || !l.cmd()) say("> донгл не подключён — [ подключить ]", err = true)
    }

    private fun buildTouchPanel(): View {
        val prefs = getPreferences(MODE_PRIVATE)
        hidSens = prefs.getFloat("hid_sens", 1f); hidLang = prefs.getInt("hid_lang", 0).coerceIn(0, HID_LANG.size - 1)
        loadCombos()
        val outer = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        fun small(label: String, click: () -> Unit) = mocButton(label) { click() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 13f else 15f) }
        fun row(h: Int, vararg v: View) = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            v.forEachIndexed { i, x -> addView(x, LinearLayout.LayoutParams(0, dp(h), 1f).apply { if (i > 0) leftMargin = dp(6) }) }
        }
        // кнопка текст-рисунка: системный шрифт (есть все глифы) + автоподгон размера, чтобы не обрезалось
        fun artBtn(a: String) = mocButton(a) { hidSend { text(a) } }.apply {
            typeface = android.graphics.Typeface.DEFAULT; isSingleLine = true
            try { setAutoSizeTextTypeUniformWithConfiguration(10, 18, 1, TypedValue.COMPLEX_UNIT_SP) } catch (e: Exception) { setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f) }
        }
        // статус и «подключить»
        hidStatus = text("не подключён", 14f, Term.FG).apply { typeface = Term.ru; gravity = Gravity.CENTER_VERTICAL }
        hidBtn = small("[ подключить ]") { if (hid?.state?.let { it != HidLink.State.OFF } == true) { hidReleaseAll(); hid?.disconnect() } else hidConnect() }
        hidBtn.setOnLongClickListener {
            AlertDialog.Builder(this).setTitle("Забыть донгл?")
                .setMessage("Приложение забудет запомненную плату и в следующий раз найдёт донгл заново — нужно, если поменяли плату.")
                .setNegativeButton("Нет", null).setPositiveButton("Забыть") { _, _ ->
                    hid?.disconnect(); if (hid != null) hidLink().forget() else getPreferences(MODE_PRIVATE).edit().remove("hid_addr").apply()
                    say("> донгл забыт — нажмите «подключить»", ok = true)
                }.showThemed()
            true
        }
        outer.addView(LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            addView(hidStatus, LinearLayout.LayoutParams(0, dp(48), 1.2f))
            addView(hidBtn, LinearLayout.LayoutParams(0, dp(48), 1f).apply { leftMargin = dp(6) })
        })
        // подвкладки v2 «только тачпад»: тачпад | светодиод | скрипт | ТВ | прошивка (геймпад и презентер убраны)
        val ledPage = buildLedPage()
        val scrPage = buildScriptHidPage()
        val tvPage = buildTvPage()
        val fwPage = buildFirmwarePage()
        val idPage = buildIdentityPage()
        val subPages = listOf(p, ledPage, scrPage, tvPage, fwPage, idPage)
        val sub = prefs.getInt("touch_sub", 0).coerceIn(0, subPages.size - 1)
        val subViews = ArrayList<TextView>()
        fun showSub(i: Int) {
            subViews.forEachIndexed { k, v -> styleTab(v, k == i) }
            subPages.forEachIndexed { k, v -> v.visibility = if (k == i) View.VISIBLE else View.GONE }
        }
        val subLabels = listOf("тачпад", "светодиод", "скрипт", "ТВ", "прошивка", "данные")
        subLabels.forEachIndexed { i, l ->
            subViews += tabButton(l) { showSub(i); prefs.edit().putInt("touch_sub", i).apply() }
                .apply { setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 11.5f else 14f) }
        }
        subViews.chunked(4).forEach { rowList ->
            outer.addView(LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL; isBaselineAligned = false
                rowList.forEachIndexed { i, v -> addView(v, LinearLayout.LayoutParams(0, dp(36), 1f).apply { if (i > 0) leftMargin = dp(6) }) }
            }, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        }
        subPages.forEach { outer.addView(it, LinearLayout.LayoutParams(-1, -2)) }
        showSub(sub)
        // переключатель «рисовать»: касание поля сразу зажимает левую кнопку и ведёт
        drawMode = false
        lateinit var drawBtn: TextView
        drawBtn = small("[ ✎ рисовать ]") {
            drawMode = !drawMode; styleTab(drawBtn, drawMode)
            say(if (drawMode) "> рисование включено — ведите пальцем по полю" else "> рисование выключено")
        }
        p.addView(drawBtn, LinearLayout.LayoutParams(-1, dp(44)).apply { topMargin = dp(8) })
        // поле-тачпад
        val pad = TouchpadView(this, { hidSens }, {
            hid?.takeIf { it.state == HidLink.State.READY || it.state == HidLink.State.USB_OFF }
                ?: null.also { if (hid?.state != HidLink.State.SCANNING) say("> донгл не подключён — [ подключить ]", err = true) }
        }, { drawMode })
        p.addView(pad, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        p.addView(text("один палец — курсор · касание — клик · два пальца — прокрутка и правый клик · удержание — перетащить", 12f, Term.DIM).apply {
            typeface = Term.ru; setPadding(dp(4), dp(4), 0, 0) })
        p.addView(row(48, small("[ Л ]") { hidSend { click(1) } }, small("[ С ]") { hidSend { click(4) } }, small("[ П ]") { hidSend { click(2) } }),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        p.addView(small("[ тачпад на весь экран ]") { openFullTouchpad() }, LinearLayout.LayoutParams(-1, dp(48)).apply { topMargin = dp(6) })
        // кнопки мыши с залипанием: касание фиксирует, ещё касание отпускает; тащите по полю = перетаскивание
        mouseBtns.clear()
        val mL = small("↓Л") { toggleMouseBtn(1) }.apply { mouseBtns += this to 1 }
        val mS = small("↓С") { toggleMouseBtn(4) }.apply { mouseBtns += this to 4 }
        val mP = small("↓П") { toggleMouseBtn(2) }.apply { mouseBtns += this to 2 }
        p.addView(text("кнопки мыши с залипанием (касание — зажать, ещё раз — отпустить; тащите по полю):", 12f, Term.DIM).apply {
            typeface = Term.ru; setPadding(dp(4), dp(8), 0, 0) })
        p.addView(row(48, mL, mS, mP), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(4) })
        // чувствительность
        val sens = GradientSlider(this, intArrayOf(Term.shade(Term.FG, 0.35f), Term.FG), ((hidSens - 0.3f) / 2.7f).coerceIn(0f, 1f), 0.26f, Term.FG) { v, final ->
            hidSens = 0.3f + 2.7f * v
            if (final) prefs.edit().putFloat("hid_sens", hidSens).apply()
        }
        p.addView(sliderBox(sens, "медленнее", "быстрее"), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        // печать
        val input = android.widget.EditText(this).apply {
            hint = "⌨ печатать…"; setTextColor(Term.FG); setHintTextColor(Term.DIM); typeface = Term.ru
            background = Term.boxBg(this@MainActivity); setPadding(dp(12), 0, dp(12), 0); setSingleLine()
            imeOptions = android.view.inputmethod.EditorInfo.IME_ACTION_SEND
        }
        fun sendText(enter: Boolean) {
            val t = input.text.toString() + if (enter) "\n" else ""
            if (t.isEmpty()) return
            hidSend { text(t) }; input.setText("")
        }
        input.setOnEditorActionListener { _, _, _ -> sendText(enter = true); true }
        p.addView(LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            addView(input, LinearLayout.LayoutParams(0, dp(48), 2f))
            addView(small("[ отправить ]") { sendText(enter = false) }, LinearLayout.LayoutParams(0, dp(48), 1f).apply { leftMargin = dp(6) })
        }, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        // текст-рисунки: печатаются на компьютере как обычный текст (только ASCII — рисуется любым шрифтом и всегда печатается)
        p.addView(text("текст-рисунки (печатаются на компьютере):", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(10), 0, 0) })
        val artAscii = listOf(":)", ":D", ";)", ":P", ":(", "<3", "^_^", ">_<", "o_O", "-_-", "T_T", ":3", "\\o/", "=)", "xD", ":|")
        artAscii.chunked(4).forEach { r ->
            p.addView(row(44, *r.map { a -> artBtn(a) }.toTypedArray()),
                LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        }
        // запуск приложений на компьютере (Windows) через плату
        p.addView(text("открыть на компьютере (Windows):", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(12), 0, 0) })
        p.addView(row(46,
            small("Пуск") { hidSend { key(HidLink.WIN, 0) } },
            small("Проводник") { hidSend { key(HidLink.WIN, 0x08) } },      // Win+E
            small("Выполнить") { hidSend { key(HidLink.WIN, 0x15) } }),     // Win+R
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        p.addView(small("[ открыть приложение… ]") { promptOpenApp() }, LinearLayout.LayoutParams(-1, dp(46)).apply { topMargin = dp(6) })
        p.addView(text("«открыть приложение» наберёт название в Пуске и нажмёт Enter — так запускается любое по умолчанию.", 12f, Term.DIM).apply {
            typeface = Term.ru; setPadding(dp(4), dp(4), 0, 0) })
        // раскладка
        hidLangBtn = small("") { hidLang = (hidLang + 1) % HID_LANG.size; prefs.edit().putInt("hid_lang", hidLang).apply(); hidLangBtn.text = btnLabel("[ ${HID_LANG[hidLang].first} ▾ ]") }
        hidLangBtn.text = btnLabel("[ ${HID_LANG[hidLang].first} ▾ ]")
        p.addView(row(48, small("[ РУС/ENG ]") { val (_, m, k) = HID_LANG[hidLang]; hidSend { key(m, k) } }, hidLangBtn),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        // быстрые клавиши
        val C = HidLink.CTRL; val S = HidLink.SHIFT; val A = HidLink.ALT; val W = HidLink.WIN
        val keys = listOf(
            Triple("Esc", 0, 0x29), Triple("Tab", 0, 0x2B), Triple("Enter", 0, 0x28), Triple("⌫", 0, 0x2A),
            Triple("Win", W, 0), Triple("Alt+Tab", A, 0x2B), Triple("Alt+F4", A, 0x3D), Triple("Del", 0, 0x4C),
            Triple("Ctrl+C", C, 0x06), Triple("Ctrl+V", C, 0x19), Triple("Ctrl+Z", C, 0x1D), Triple("Ctrl+A", C, 0x04),
            Triple("←", 0, 0x50), Triple("→", 0, 0x4F), Triple("↑", 0, 0x52), Triple("↓", 0, 0x51),
            Triple("F5", 0, 0x3E), Triple("Shift+F5", S, 0x3E), Triple("PgUp", 0, 0x4B), Triple("PgDn", 0, 0x4E),
            Triple("Home", 0, 0x4A), Triple("End", 0, 0x4D), Triple("Win+D", W, 0x07), Triple("Ctrl+S", C, 0x16))
        // залипающие модификаторы: касание — зажать, ещё касание — отпустить; «отпустить всё» — сброс
        stickyBtns.clear()
        val sticky = listOf("Ctrl" to C, "Shift" to S, "Alt" to A, "Win" to W).map { (l, m) ->
            small(l) { toggleSticky(m) }.apply { setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 12f else 13f); stickyBtns += this to m }
        }
        val relAll = small("отпустить") { hidReleaseAll(); say("> всё отпущено") }.apply { setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 11f else 12f) }
        p.addView(text("зажать (касание — зажать, ещё раз — отпустить):", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(10), 0, 0) })
        p.addView(row(46, *(sticky + relAll).toTypedArray()), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(4) })
        p.addView(text("клавиши (держите палец — клавиша зажата):", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(10), 0, 0) })
        keys.chunked(4).forEach { r ->
            p.addView(row(46, *r.map { (l, m, k) -> holdButton(l, m, k) }.toTypedArray()),
                LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        }
        // свои сочетания
        p.addView(text("мои сочетания", 14f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(14), 0, 0) })
        combosBox = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        p.addView(combosBox, LinearLayout.LayoutParams(-1, -2))
        renderCombos()
        p.addView(text("Как прошить донгл →", 15f, Term.FG).apply {
            typeface = Term.ru; paintFlags = paintFlags or android.graphics.Paint.UNDERLINE_TEXT_FLAG; setPadding(dp(4), dp(14), 0, dp(4))
            setOnClickListener { openExternal(android.net.Uri.parse(FLASH_URL)) }
        })
        return outer
    }

    /* ---------- «Тачпад» → «ТВ»: медиа-клавиши для ТВ/телефона/ПК ---------- */

    /** Отправить медиа-клавишу; не подключены — подсказка. */
    private fun tvC(usage: Int) { val l = hid; if (l == null || !l.consumer(usage)) say("> донгл не подключён — [ подключить ]", err = true) }
    private fun tvK(code: Int) = hidSend { key(0, code) }

    private fun buildTvPage(): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        fun btn(label: String, click: () -> Unit) = mocButton(label) { click() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 15f else 18f) }
        fun row(h: Int, vararg v: View) = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            v.forEachIndexed { i, x -> addView(x, LinearLayout.LayoutParams(0, dp(h), 1f).apply { if (i > 0) leftMargin = dp(6) }) }
        }
        p.addView(row(54, btn("вкл") { tvC(0x0030) }, btn("дом") { tvC(0x0223) }, btn("↩") { tvC(0x0224) }, btn("☰") { tvC(0x0040) }),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        // крестовина
        p.addView(row(56, View(this), btn("▲") { tvK(0x52) }, View(this)), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        p.addView(row(56, btn("◀") { tvK(0x50) }, btn("OK") { tvK(0x28) }, btn("▶") { tvK(0x4F) }), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        p.addView(row(56, View(this), btn("▼") { tvK(0x51) }, View(this)), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        p.addView(row(54, btn("гром −") { tvC(0x00EA) }, btn("без звука") { tvC(0x00E2) }, btn("гром +") { tvC(0x00E9) }),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(12) })
        p.addView(row(50, btn("Канал −") { tvC(0x009D) }, btn("Канал ＋") { tvC(0x009C) }),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        p.addView(row(50, btn("пред") { tvC(0x00B6) }, btn("пауза") { tvC(0x00CD) }, btn("стоп") { tvC(0x00B7) }, btn("след") { tvC(0x00B5) }),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        p.addView(text("Медиа-клавиши работают на ТВ, телефоне или ПК, подключённом к донглу. Нужна прошивка донгла 1.6 (ESP32-C3 — 1.4).", 12f, Term.DIM).apply {
            typeface = Term.ru; setPadding(dp(4), dp(12), 0, 0) })
        return p
    }

    /* ---------- «Тачпад» → «прошивка»: обновление платы по Bluetooth (OTA) и по USB-кабелю ---------- */

    private val FW_VERSION = "1.8"
    @Volatile private var onFlashPerm: ((Boolean, UsbDevice?) -> Unit)? = null

    private fun buildFirmwarePage(): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        fun big(label: String, click: () -> Unit) = mocButton(label) { click() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 15f else 18f) }
        p.addView(text("Обновление прошивки донгла $FW_VERSION — прямо с телефона.", 14f, Term.FG).apply { typeface = Term.ru; setPadding(dp(4), dp(8), 0, dp(4)) })
        p.addView(big("[ ⟳ обновить по Bluetooth ]") { otaUpdate() }, LinearLayout.LayoutParams(-1, dp(52)).apply { topMargin = dp(8) })
        p.addView(text("По воздуху, без проводов. Плата должна быть уже прошита и подключена (вкладка «тачпад» → «подключить»). Новая прошивка пишется в запасной раздел; при сбое плата остаётся на старой.", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(4), 0, dp(10)) })
        p.addView(big("[ ⎓ прошить по USB-кабелю ]") { usbFlash() }, LinearLayout.LayoutParams(-1, dp(52)).apply { topMargin = dp(6) })
        p.addView(text("Через переходник USB-OTG (бета). Подходит даже для чистой платы. Переведите плату в режим прошивки: зажмите BOOT, подключите кабель (или нажмите RST), отпустите BOOT. Только Android.", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(4), 0, dp(10)) })
        p.addView(text("Прошить с компьютера (Chrome/Edge) →", 15f, Term.FG).apply {
            typeface = Term.ru; paintFlags = paintFlags or android.graphics.Paint.UNDERLINE_TEXT_FLAG; setPadding(dp(4), dp(8), 0, dp(4))
            setOnClickListener { openExternal(android.net.Uri.parse(FLASH_URL)) }
        })
        // --- Wi-Fi донгла (прошивка «сеть») ---
        p.addView(text("Wi-Fi донгла", 15f, Term.FG).apply { typeface = Term.ru; setPadding(dp(4), dp(18), 0, dp(2)) })
        p.addView(text("Тачпад из браузера, в том числе в Safari на iPhone без приложения.", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), 0, 0, dp(4)) })
        val ws = text("", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), 0, 0, dp(6)) }
        wifiStatusView = ws; p.addView(ws)
        fun wsmall(label: String, click: () -> Unit) = mocButton(label) { click() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 12f else 14f) }
        p.addView(LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL; isBaselineAligned = false
            val btns = listOf(
                wsmall("[ выкл ]") { hidSend { wifi(0) } },
                wsmall("[ своя точка ]") { hidSend { wifi(1) }; say("> донгл поднимает Wi-Fi «krisa37-hid» (пароль krisa3737). Подключитесь к ней и откройте http://192.168.4.1", ok = true) },
                wsmall("[ домашняя сеть ]") { promptWifiSta() })
            btns.forEachIndexed { i, b -> addView(b, LinearLayout.LayoutParams(0, dp(46), 1f).apply { if (i > 0) leftMargin = dp(6) }) }
        }, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(4) })
        p.addView(text("«Своя точка» — донгл раздаёт свой Wi-Fi (надёжно, без роутера). «Домашняя сеть» — донгл войдёт в вашу сеть. Нужна прошивка «сеть» (2.0) — кнопка «Bluetooth + Wi-Fi» на сайте прошивки.", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(4), 0, dp(4)) })
        refreshWifiStatus()
        p.addView(text("Как плата видна компьютеру и телефону (имя, VID/PID, Bluetooth) — в под-вкладке «данные».", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(14), 0, dp(4)) })
        return p
    }

    /* ---------- «Тачпад» → «данные»: как плата представляется компьютеру и телефону ---------- */
    private fun buildIdentityPage(): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        fun big(label: String, click: () -> Unit) = mocButton(label) { click() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 15f else 18f) }
        p.addView(text("Данные платы", 14f, Term.FG).apply { typeface = Term.ru; setPadding(dp(4), dp(8), 0, dp(2)) })
        p.addView(text("Как плата видна компьютеру (USB) и телефону (Bluetooth): имя, производитель, серийник, VID/PID, имя Bluetooth.", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), 0, 0, dp(4)) })
        p.addView(big("[ сменить данные платы ]") { promptIdentity() }, LinearLayout.LayoutParams(-1, dp(52)).apply { topMargin = dp(8) })
        p.addView(text("Нужна прошивка 2.0 и подключённый донгл. После смены плата перезагрузится и появится как новое устройство. Сброс к заводским — в диалоге или удержанием BOOT 3 с на плате.", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(6), 0, dp(4)) })
        // --- krisa touch: тачпад из браузера (в т.ч. iPhone/Safari) ---
        p.addView(text("krisa touch — тачпад в браузере", 14f, Term.FG).apply { typeface = Term.ru; setPadding(dp(4), dp(20), 0, dp(2)) })
        p.addView(text("Открыть тачпад на другом телефоне или на iPhone без приложения — наведите камеру на QR или нажмите ссылку.", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), 0, 0, dp(6)) })
        p.addView(android.widget.ImageView(this).apply {
            setImageResource(R.drawable.krisa_touch_qr)
            adjustViewBounds = true
            scaleType = android.widget.ImageView.ScaleType.FIT_START
            contentDescription = "QR на krisa touch"
            setBackgroundColor(android.graphics.Color.WHITE)
            setPadding(dp(8), dp(8), dp(8), dp(8))
            setOnClickListener { openExternal(android.net.Uri.parse(TOUCH_URL)) }
        }, LinearLayout.LayoutParams(dp(200), dp(200)).apply { leftMargin = dp(4) })
        p.addView(text("$TOUCH_URL →", 14f, Term.FG).apply {
            typeface = Term.ru; paintFlags = paintFlags or android.graphics.Paint.UNDERLINE_TEXT_FLAG; setPadding(dp(4), dp(10), 0, dp(4))
            setOnClickListener { openExternal(android.net.Uri.parse(TOUCH_URL)) }
        })
        p.addView(text("На этом телефоне тачпад уже есть во вкладке «Тачпад». QR и ссылка нужны, чтобы дать управление с другого устройства (например, iPhone — там работает по Wi-Fi через http://krisa37.local).", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(4), 0, dp(4)) })
        return p
    }

    private fun promptIdentity() {
        val l = hid
        if (l == null || l.state == HidLink.State.OFF) { say("> донгл не подключён — [ подключить ]", err = true); return }
        val prefs = getPreferences(MODE_PRIVATE)
        fun field(key: String, hintText: String, def: String) = android.widget.EditText(this).apply {
            hint = hintText; setSingleLine(); setText(prefs.getString(key, def)); setTextColor(Term.FG); setHintTextColor(Term.DIM)
        }
        val eName = field("id_name", "название (напр. krisa37 HID)", "")
        val eMfg = field("id_mfg", "производитель (напр. krisa37)", "")
        val eSer = field("id_ser", "серийный номер (пусто — авто)", "")
        val eBle = field("id_ble", "имя Bluetooth (напр. krisa37 HID)", "")
        val eVid = field("id_vid", "VID hex (пусто — заводской, 303A)", "")
        val ePid = field("id_pid", "PID hex (пусто — заводской)", "")
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; setPadding(dp(20), dp(4), dp(20), 0)
            addView(text("Пустое поле — заводское значение. Чужой VID указывать не стоит.", 12f, Term.DIM).apply { typeface = Term.ru })
            listOf(eName, eMfg, eSer, eBle, eVid, ePid).forEach { addView(it) }
        }
        fun hex(s: String): Int = s.trim().removePrefix("0x").removePrefix("0X").ifEmpty { "0" }.toIntOrNull(16) ?: -1
        AlertDialog.Builder(this).setTitle("Данные опознавания платы")
            .setView(android.widget.ScrollView(this).apply { addView(box) })
            .setNeutralButton("Сбросить") { _, _ ->
                prefs.edit().remove("id_name").remove("id_mfg").remove("id_ser").remove("id_ble").remove("id_vid").remove("id_pid").apply()
                hidSend { identityReset() }
                say("> сброс к заводским — плата перезагружается", ok = true)
            }
            .setNegativeButton("Отмена", null)
            .setPositiveButton("Применить") { _, _ ->
                val vid = hex(eVid.text.toString()); val pid = hex(ePid.text.toString())
                if (vid < 0 || pid < 0 || vid > 0xFFFF || pid > 0xFFFF) { say("> VID/PID — это hex, напр. 303A", err = true); return@setPositiveButton }
                prefs.edit().putString("id_name", eName.text.toString()).putString("id_mfg", eMfg.text.toString())
                    .putString("id_ser", eSer.text.toString()).putString("id_ble", eBle.text.toString())
                    .putString("id_vid", eVid.text.toString()).putString("id_pid", ePid.text.toString()).apply()
                hidSend { identity(eName.text.toString().trim(), eMfg.text.toString().trim(), eSer.text.toString().trim(), eBle.text.toString().trim(), vid, pid) }
                say("> данные применяются — плата перезагрузится и появится заново", ok = true)
            }.showThemed()
    }

    /* ---------- Вкладка «Шоу»: саундпад, показ фото/видео, библиотека (GitHub), экран/пульт по коду ---------- */

    private lateinit var tabShow: TextView
    private lateinit var showPanel: View
    private var showWeb: android.webkit.WebView? = null
    private var showMode = 0          // 0 — саундпад и показ (/pad/), 1 — экран/пульт по коду (/show/)
    private var showLoaded = -1
    private var webFileCb: android.webkit.ValueCallback<Array<android.net.Uri>>? = null

    /** Адрес страницы шоу с темой приложения: цвета, шрифт, заливка кнопок; tr — прозрачный фон (виден фон приложения). */
    private fun showUrl(tr: Boolean = true) = (when (showMode) { 1 -> SHOW_URL; 2 -> SP_URL; else -> PAD_URL }) + "?" + themeQuery(tr)

    private fun hex6(c: Int) = String.format("%06X", c and 0xFFFFFF)
    private fun themeQuery(tr: Boolean): String {
        val t = if (Term.prism) "prism" else if (Term.thermal) "thermal" else if (Term.blueprint) "blueprint" else "terminal"
        val panel = when { Term.prism -> Color.argb(30, 255, 255, 255); Term.thermal -> Color.argb(170, 0, 0, 0); Term.blueprint -> Blueprint.PANEL; else -> Color.BLACK }
        val line = if (Term.thermal) Heat.YELLOW else Term.LINE
        val on = when {
            Term.prism -> Term.IRIS.take(5)
            Term.thermal -> listOf(Heat.color(0.55f), Heat.color(0.72f), Heat.color(0.86f))
            else -> listOf(Term.FG)
        }.joinToString(",") { hex6(it) }
        return "app=1&t=$t&fg=${hex6(Term.FG)}&dim=${hex6(Term.DIM)}&line=${hex6(line)}&ink=${hex6(Term.onBoxText())}" +
            "&panel=${hex6(panel)}${String.format("%02X", (panel ushr 24) and 0xFF)}&bg=${hex6(Term.BG)}&on=$on" + (if (tr) "&tr=1" else "")
    }

    /** WebView со страницами шоу: JS, localStorage (токен), выбор файлов из галереи; наш сайт — внутри, прочее — в браузер. */
    private fun makeShowWeb(onProg: ((Int) -> Unit)? = null, onErr: (() -> Unit)? = null): android.webkit.WebView = android.webkit.WebView(this).apply {
        setBackgroundColor(Color.BLACK)
        settings.javaScriptEnabled = true
        settings.domStorageEnabled = true
        settings.mediaPlaybackRequiresUserGesture = false
        webChromeClient = object : android.webkit.WebChromeClient() {
            override fun onProgressChanged(view: android.webkit.WebView?, p: Int) { onProg?.invoke(p) }
            override fun onShowFileChooser(wv: android.webkit.WebView?, cb: android.webkit.ValueCallback<Array<android.net.Uri>>?, params: FileChooserParams?): Boolean {
                webFileCb?.onReceiveValue(null); webFileCb = cb
                return try { startActivityForResult(params!!.createIntent(), REQ_FILE); true } catch (e: Exception) { webFileCb = null; false }
            }
        }
        webViewClient = object : android.webkit.WebViewClient() {
            override fun onReceivedError(v: android.webkit.WebView?, r: android.webkit.WebResourceRequest?, e: android.webkit.WebResourceError?) {
                if (r?.isForMainFrame == true) onErr?.invoke()
            }
            override fun shouldOverrideUrlLoading(v: android.webkit.WebView, r: android.webkit.WebResourceRequest): Boolean {
                val u = r.url
                if (u.lastPathSegment?.startsWith("krisa37-show.") == true) { downloadFile(u); return true }   // файл-ссылка — скачать
                if ((u.scheme == "http" || u.scheme == "https") && u.host == "im-kulibyaka.github.io") return false
                if (u.scheme == "http" || u.scheme == "https") { openExternal(u); return true }
                return false
            }
        }
        setDownloadListener { url, _, _, _, _ -> downloadFile(android.net.Uri.parse(url)) }
    }

    /** Скачать файл в «Загрузки» через системный менеджер загрузок; не вышло — открыть в браузере. */
    private fun downloadFile(u: android.net.Uri) {
        try {
            val name = u.lastPathSegment ?: "krisa37-file"
            val dm = getSystemService(DOWNLOAD_SERVICE) as android.app.DownloadManager
            dm.enqueue(android.app.DownloadManager.Request(u).setTitle(name)
                .setNotificationVisibility(android.app.DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                .setDestinationInExternalPublicDir(android.os.Environment.DIRECTORY_DOWNLOADS, name))
            say("> скачивается в «Загрузки»: $name", ok = true)
        } catch (e: Exception) { openExternal(u) }
    }

    private val SHOW_MODES = listOf(
        Triple("♫ саундпад", "Звуки и фото/видео. Добавить/удалить: «Библиотека» вверху страницы → ключ администратора. ⧉ ссылка · ↗ браузер · ⟳ обновить", PAD_URL),
        Triple("▣ экран·пульт", "На доске/ТВ откройте ссылку → «Экран», здесь → «Пульт» и введите код. Звуки, фото и видео — на большой экран.", SHOW_URL),
        Triple("♪ sound pad", "Чёрный экран на доске только для звуков: жмёте кнопки здесь — звук играет там.", SP_URL))
    private var showHint: TextView? = null
    private var showErr: View? = null
    private var showClearHist = false   // после смены режима «Назад» не должен возвращать на прошлый режим

    /** Ссылка, которой удобно поделиться: для «экран·пульт» — короткая clck.ru, для остальных — полный адрес страницы. */
    private fun showShareUrl() = if (showMode == 1) SHORT_URL else SHOW_MODES[showMode].third

    private fun buildShowPanel(): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val prefs = getPreferences(MODE_PRIVATE)
        showMode = prefs.getInt("show_mode", 0).coerceIn(0, 2)
        p.addView(chipRow(SHOW_MODES.map { it.first }, showMode) { i, _ ->
            showMode = i; prefs.edit().putInt("show_mode", i).apply(); showHint?.text = SHOW_MODES[i].second; showWebLoad()
        }, LinearLayout.LayoutParams(-1, -2))
        showHint = text(SHOW_MODES[showMode].second, 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(6), dp(4), 0) }
        // кнопки — сразу под режимами, чтобы не уезжали вниз за страницу
        fun btn(label: String, click: () -> Unit) = mocButton(label) { click() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 13f else 15f) }
        p.addView(LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            addView(btn("[ ⛶ весь экран ]") { showFullWeb(showUrl(false)) }, LinearLayout.LayoutParams(0, dp(40), 2f))
            addView(btn("[ ⧉ ]") {
                val cm = getSystemService(CLIPBOARD_SERVICE) as android.content.ClipboardManager
                cm.setPrimaryClip(android.content.ClipData.newPlainText("krisa37", showShareUrl()))
                say("> ссылка скопирована: ${showShareUrl()}", ok = true)
            }, LinearLayout.LayoutParams(0, dp(40), 0.7f).apply { leftMargin = dp(6) })
            addView(btn("[ ↗ ]") { openExternal(android.net.Uri.parse(SHOW_MODES[showMode].third)) },
                LinearLayout.LayoutParams(0, dp(40), 0.7f).apply { leftMargin = dp(6) })
            addView(btn("[ ⟳ ]") { showReload() }, LinearLayout.LayoutParams(0, dp(40), 0.7f).apply { leftMargin = dp(6) })
        }, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        p.addView(showHint)

        // окно страницы: тонкая полоска загрузки сверху и заглушка «нет связи»
        val frame = android.widget.FrameLayout(this)
        val bar = android.widget.ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100; progressTintList = android.content.res.ColorStateList.valueOf(Term.FG)
            progressBackgroundTintList = android.content.res.ColorStateList.valueOf(Color.TRANSPARENT) }
        val err = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER; visibility = View.GONE
            setBackgroundColor(Color.argb(200, 0, 0, 0))
            addView(text("нет связи с сайтом", 18f, Term.FG).apply { typeface = Term.ru; gravity = Gravity.CENTER })
            addView(text("проверьте интернет и нажмите ⟳", 13f, Term.DIM).apply { typeface = Term.ru; gravity = Gravity.CENTER; setPadding(0, dp(6), 0, dp(12)) })
            addView(mocButton("[ ⟳ повторить ]") { showReload() }.apply { typeface = Term.ru }, LinearLayout.LayoutParams(dp(200), dp(46)))
        }
        showErr = err
        val web = makeShowWeb(
            onProg = { v -> bar.progress = v; bar.visibility = if (v >= 100) View.INVISIBLE else View.VISIBLE
                if (v >= 100 && showClearHist) { showClearHist = false; showWeb?.clearHistory() } },
            onErr = { err.visibility = View.VISIBLE }
        ).apply {
            setBackgroundColor(Color.TRANSPARENT)   // сквозь страницу виден фон темы (лог, «Матрица», призма, чертёж)
            // страница прокручивается внутри, а не вся вкладка
            setOnTouchListener { v, _ -> v.parent?.requestDisallowInterceptTouchEvent(true); false }
        }
        showWeb = web
        frame.addView(web, android.widget.FrameLayout.LayoutParams(-1, -1))
        frame.addView(bar, android.widget.FrameLayout.LayoutParams(-1, dp(3)))
        frame.addView(err, android.widget.FrameLayout.LayoutParams(-1, -1))
        frame.clipToOutline = true
        frame.outlineProvider = object : android.view.ViewOutlineProvider() {
            override fun getOutline(v: View, o: android.graphics.Outline) { o.setRoundRect(0, 0, v.width, v.height, dp(10).toFloat()) }
        }
        val h = (resources.displayMetrics.heightPixels * 0.74f).toInt()
        p.addView(frame, LinearLayout.LayoutParams(-1, h).apply { topMargin = dp(8) })

        return p
    }

    private fun showReload() { showErr?.visibility = View.GONE; showLoaded = -1; showWebLoad() }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        if (fullTouch != null) { closeFullTouchpad(); return }
        if (::libPanel.isInitialized && libPanel.visibility == View.VISIBLE && libBack()) return
        val w = showWeb
        if (w != null && ::showPanel.isInitialized && showPanel.isShown && w.canGoBack()) { w.goBack(); return }
        @Suppress("DEPRECATION") super.onBackPressed()
    }

    private fun showWebLoad() { val w = showWeb ?: return; if (showLoaded != showMode) { showLoaded = showMode; showErr?.visibility = View.GONE; showClearHist = true; w.loadUrl(showUrl()) } }

    /** Та же страница шоу на весь экран (для доски/ТВ). */
    private fun showFullWeb(url: String) {
        val d = android.app.Dialog(this, android.R.style.Theme_Black_NoTitleBar_Fullscreen)
        val web = makeShowWeb().apply { loadUrl(url) }
        d.setContentView(web)
        d.setOnKeyListener { _, code, ev ->
            if (code == android.view.KeyEvent.KEYCODE_BACK && ev.action == android.view.KeyEvent.ACTION_UP && web.canGoBack()) { web.goBack(); true } else false
        }
        d.setOnDismissListener { webFileCb?.onReceiveValue(null); webFileCb = null; web.destroy() }
        d.show()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_FILE) {
            val cb = webFileCb; webFileCb = null
            cb?.onReceiveValue(android.webkit.WebChromeClient.FileChooserParams.parseResult(resultCode, data))
        }
    }

    /** Диалог с заголовком, строкой состояния и полоской прогресса. */
    private fun progressDialog(title: String, onCancel: (() -> Unit)?): Triple<AlertDialog, TextView, android.widget.ProgressBar> {
        val status = text("", 14f, Term.FG).apply { typeface = Term.ru }
        val bar = android.widget.ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply { max = 100; isIndeterminate = false }
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; setPadding(dp(22), dp(16), dp(22), 0)
            addView(status); addView(bar, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(14) })
        }
        val b = AlertDialog.Builder(this).setTitle(title).setView(box).setCancelable(false)
        if (onCancel != null) b.setNegativeButton("Отмена") { _, _ -> onCancel() }
        return Triple(b.showThemed(), status, bar)
    }

    /** Обновить прошивку по Bluetooth (OTA): скачать нужный образ и залить на плату. */
    private fun otaUpdate() {
        val l = hid?.takeIf { it.state == HidLink.State.READY || it.state == HidLink.State.USB_OFF }
            ?: return say("> донгл не подключён — вкладка «тачпад» → «подключить»", err = true)
        val bin = when { !l.c3 -> "krisa37-hid-app.bin"; l.chipC3 -> "krisa37-hid-c3-app.bin"; else -> "krisa37-hid-s3bt-app.bin" }
        val (dlg, status, bar) = progressDialog("Обновление по Bluetooth") { l.otaCancel() }
        status.text = "Скачивание прошивки…"; bar.isIndeterminate = true
        io.execute {
            val img = runCatching { Lib.getBytes(FLASH_URL + bin) }.getOrNull()
            ui.post {
                if (img == null || img.size < 1000) { status.text = "Не удалось скачать прошивку"; ui.postDelayed({ dlg.dismiss() }, 2500); return@post }
                bar.isIndeterminate = false; status.text = "Загрузка на плату…"
                l.otaFlash(img,
                    onProgress = { sent, total -> val pct = if (total > 0) sent * 100 / total else 0; bar.progress = pct; status.text = "Загрузка на плату… $pct%" },
                    onDone = { ok ->
                        if (ok) { bar.progress = 100; status.text = "Готово! Плата перезагружается."; say("> прошивка обновлена", ok = true) }
                        else { status.text = "Ошибка прошивки — плата осталась на старой версии"; say("> прошивка не удалась", err = true) }
                        ui.postDelayed({ dlg.dismiss() }, if (ok) 1800 else 3000)
                    })
            }
        }
    }

    /** Прошить плату по USB-кабелю (OTG): выбрать тип платы, затем образ. */
    private fun usbFlash() {
        val types = listOf(
            "ESP32-S3 SuperMini" to "krisa37-hid.bin",
            "ESP32-S3 N8R8 / N16R8" to "krisa37-hid-opi.bin",
            "ESP32-C3 SuperMini" to "krisa37-hid-c3.bin",
            "ESP32-S3 (Bluetooth-режим)" to "krisa37-hid-s3bt.bin")
        AlertDialog.Builder(this).setTitle("Какая у вас плата?")
            .setItems(types.map { it.first }.toTypedArray()) { _, idx -> usbFlashRun(types[idx].second, types[idx].first) }
            .setNegativeButton("Отмена", null).showThemed()
    }

    private fun usbFlashRun(bin: String, label: String) {
        val dev = EspFlash.find(usb)
            ?: return say("Плата не найдена по USB. Переходник OTG? Режим прошивки: зажать BOOT, подключить (или RST), отпустить BOOT.", err = true)
        fun go() {
            val (dlg, status, bar) = progressDialog("Прошивка по USB · $label", null)
            status.text = "Скачивание прошивки…"; bar.isIndeterminate = true
            Thread {
                val img = runCatching { Lib.getBytes(FLASH_URL + bin) }.getOrNull()
                if (img == null || img.size < 1000) { ui.post { status.text = "Не удалось скачать прошивку"; ui.postDelayed({ dlg.dismiss() }, 2500) }; return@Thread }
                ui.post { bar.isIndeterminate = false; status.text = "Подключение к плате…" }
                val fl = EspFlash(usb,
                    log = { m -> ui.post { status.text = m } },
                    progress = { sent, total -> ui.post { bar.progress = if (total > 0) sent * 100 / total else 0 } })
                val ok = fl.flash(dev, img)
                ui.post {
                    if (ok) { bar.progress = 100; say("> плата прошита по USB", ok = true) } else say("> прошивка по USB не удалась", err = true)
                    ui.postDelayed({ dlg.dismiss() }, if (ok) 2000 else 4000)
                }
            }.start()
        }
        if (usb.hasPermission(dev)) go()
        else {
            onFlashPerm = { ok, _ -> if (ok) go() else say("Нет доступа к USB-плате", err = true) }
            val flags = if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
            usb.requestPermission(dev, PendingIntent.getBroadcast(this, 1, Intent(ACTION_FLASH_PERM).setPackage(packageName), flags))
        }
    }

    /* ---------- «Тачпад» → «скрипт»: Ducky Script, автозапвск. Только для своих устройств. ---------- */

    private class HidScript(var name: String, var src: String, var auto: Boolean)
    private var hidScripts = ArrayList<HidScript>()
    private var hidScriptIdx = 0
    private lateinit var scrName: TextView
    private lateinit var scrEditor: android.widget.EditText
    private lateinit var scrStatus: TextView
    private lateinit var scrAutoBtn: TextView
    @Volatile private var scrRunning = false

    private val SCR_EXAMPLES get() = listOf(
        HidScript("Блокнот", "REM печатает в Блокноте — проверьте на своём ПК\nGUI r\nDELAY 400\nSTRING notepad\nENTER\nDELAY 600\nSTRING Привет от krisa37!", false),
        HidScript("Свернуть всё", "GUI d", false),
        HidScript("Переключить окно", "ALT TAB", false))

    private fun scrLoad() {
        hidScripts = ArrayList()
        runCatching {
            val a = org.json.JSONArray(getPreferences(MODE_PRIVATE).getString("hid_scripts", "[]"))
            for (i in 0 until a.length()) a.getJSONObject(i).let { hidScripts += HidScript(it.getString("n"), it.getString("src"), it.optBoolean("auto")) }
        }
        if (hidScripts.isEmpty()) hidScripts = ArrayList(SCR_EXAMPLES)
        hidScriptIdx = getPreferences(MODE_PRIVATE).getInt("hid_script_cur", 0).coerceIn(0, hidScripts.size - 1)
    }

    private fun scrSave() {
        val cur = hidScripts.getOrNull(hidScriptIdx)
        if (cur != null && ::scrEditor.isInitialized) cur.src = scrEditor.text.toString()
        val a = org.json.JSONArray()
        hidScripts.forEach { a.put(org.json.JSONObject().put("n", it.name).put("src", it.src).put("auto", it.auto)) }
        getPreferences(MODE_PRIVATE).edit().putString("hid_scripts", a.toString()).putInt("hid_script_cur", hidScriptIdx).apply()
    }

    private fun scrParse(): Ducky.Result {
        val r = Ducky.parse(scrEditor.text.toString())
        scrStatus.text = r.error?.let { "ошибка: $it" } ?: "OK, ${r.acts.size} действий"
        scrStatus.setTextColor(if (r.error != null) Color.parseColor("#E05050") else Term.DIM)
        return r
    }

    /** Проиграть прямо сейчас через подключённый донгл (команды + паузы). */
    private fun scrRun() {
        val l = hid?.takeIf { it.state == HidLink.State.READY || it.state == HidLink.State.USB_OFF }
            ?: return say("> донгл не подключён — [ подключить ]", err = true)
        val r = scrParse(); if (r.error != null || r.acts.isEmpty()) return
        if (scrRunning) { scrRunning = false; return }
        scrRunning = true; say("> скрипт пошёл")
        io.execute {
            try {
                for (a in r.acts) {
                    if (!scrRunning) break
                    when (a) {
                        is Ducky.Act.Text -> l.text(a.s)
                        is Ducky.Act.Key -> l.key(a.mods, a.code)
                        is Ducky.Act.Delay -> { var left = a.ms.toLong(); while (left > 0 && scrRunning) { val s2 = minOf(left, 50L); Thread.sleep(s2); left -= s2 } }
                        is Ducky.Act.Move -> l.move(a.dx.toFloat(), a.dy.toFloat())
                        is Ducky.Act.Click -> l.click(a.mask, a.count)
                        is Ducky.Act.Scroll -> l.scroll(a.n.toFloat())
                    }
                    Thread.sleep(8)
                }
            } catch (e: Exception) {} finally { scrRunning = false; ui.post { say("> скрипт завершён", ok = true) } }
        }
    }

    private fun scrUpload(auto: Boolean) {
        val l = hid?.takeIf { it.state == HidLink.State.READY || it.state == HidLink.State.USB_OFF }
            ?: return say("> донгл не подключён — [ подключить ]", err = true)
        val r = scrParse(); if (r.error != null) return
        hidScripts.getOrNull(hidScriptIdx)?.auto = auto; scrSave()
        l.uploadScript(Ducky.bytecode(r.acts), auto)
        say(if (auto) "> скрипт записан на плату, автозапуск включён" else "> скрипт записан на плату", ok = true)
        ui.postDelayed({ scrRenderAuto() }, 400)
    }

    private fun scrRenderAuto() {
        if (::scrAutoBtn.isInitialized) {
            val auto = hidScripts.getOrNull(hidScriptIdx)?.auto == true
            scrAutoBtn.text = btnLabel(if (auto) "[ ⎙ автозапуск: вкл ]" else "[ ⎙ автозапуск: выкл ]"); styleTab(scrAutoBtn, auto)
        }
    }

    private fun scrPick() {
        AlertDialog.Builder(this).setTitle("Скрипты")
            .setItems(hidScripts.map { it.name }.toTypedArray()) { _, w -> scrSave(); hidScriptIdx = w; scrEditor.setText(hidScripts[w].src); scrName.text = btnLabel("[ ${hidScripts[w].name} ▾ ]"); scrParse(); scrRenderAuto() }
            .showThemed()
    }

    private fun buildScriptHidPage(): View {
        scrLoad()
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        fun small(label: String, click: () -> Unit) = mocButton(label) { click() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 12f else 13f) }
        fun row(h: Int, vararg v: View) = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            v.forEachIndexed { i, x -> addView(x, LinearLayout.LayoutParams(0, dp(h), 1f).apply { if (i > 0) leftMargin = dp(6) }) }
        }
        p.addView(text("⚠ Автоввод работает на вашем компьютере. Не подключайте донгл к чужим устройствам без разрешения.", 12f, Color.parseColor("#E0A040")).apply {
            typeface = Term.ru; setPadding(dp(4), dp(6), dp(4), dp(6)) })
        scrName = mocButton("") { scrPick() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 14f else 17f) }
        p.addView(scrName, LinearLayout.LayoutParams(-1, dp(50)))
        p.addView(row(44,
            small("[ новый ]") { scrSave(); askText("Новый скрипт", "Скрипт ${hidScripts.size + 1}") { n -> hidScripts += HidScript(n, "REM новый скрипт\n", false); hidScriptIdx = hidScripts.size - 1; scrEditor.setText(hidScripts.last().src); scrName.text = btnLabel("[ $n ▾ ]"); scrParse(); scrRenderAuto() } },
            small("[ имя ]") { askText("Имя скрипта", hidScripts[hidScriptIdx].name) { n -> hidScripts[hidScriptIdx].name = n; scrName.text = btnLabel("[ $n ▾ ]"); scrSave() } },
            small("[ удалить ]") {
                AlertDialog.Builder(this).setTitle("Удалить «${hidScripts[hidScriptIdx].name}»?").setNegativeButton("Нет", null).setPositiveButton("Удалить") { _, _ ->
                    hidScripts.removeAt(hidScriptIdx); if (hidScripts.isEmpty()) hidScripts += HidScript("Скрипт 1", "", false)
                    hidScriptIdx = hidScriptIdx.coerceAtMost(hidScripts.size - 1); scrEditor.setText(hidScripts[hidScriptIdx].src); scrName.text = btnLabel("[ ${hidScripts[hidScriptIdx].name} ▾ ]"); scrSave(); scrParse(); scrRenderAuto()
                }.showThemed()
            }), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        scrEditor = android.widget.EditText(this).apply {
            setText(hidScripts.getOrNull(hidScriptIdx)?.src ?: "")
            typeface = android.graphics.Typeface.MONOSPACE; setTextColor(Term.FG); setHintTextColor(Term.DIM)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f); gravity = Gravity.TOP or Gravity.START
            background = Term.boxBg(this@MainActivity); setPadding(dp(10), dp(8), dp(10), dp(8)); isSingleLine = false
            hint = "STRING привет\nENTER\nGUI r\nDELAY 500\nMOUSE MOVE 40 0"
            addTextChangedListener(object : android.text.TextWatcher {
                override fun afterTextChanged(e: android.text.Editable?) {}
                override fun beforeTextChanged(c: CharSequence?, a: Int, b: Int, d: Int) {}
                override fun onTextChanged(c: CharSequence?, a: Int, b: Int, d: Int) { if (::scrStatus.isInitialized) scrParse() }
            })
        }
        p.addView(scrEditor, LinearLayout.LayoutParams(-1, dp(220)).apply { topMargin = dp(8) })
        scrStatus = text("", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(4), dp(4), 0, 0) }
        p.addView(scrStatus)
        scrName.text = btnLabel("[ ${hidScripts.getOrNull(hidScriptIdx)?.name ?: "—"} ▾ ]")
        p.addView(row(50, small("[ ▶ Выполнить ]") { scrSave(); scrRun() }, small("[ ⤓ На плату ]") { scrSave(); scrUpload(hidScripts.getOrNull(hidScriptIdx)?.auto == true) }),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        scrAutoBtn = small("") {
            val now = hidScripts.getOrNull(hidScriptIdx)?.auto == true
            if (now) { hidScripts[hidScriptIdx].auto = false; scrSave(); hid?.takeIf { it.state == HidLink.State.READY || it.state == HidLink.State.USB_OFF }?.let { scrUpload(false) } ?: scrRenderAuto() }
            else {
                AlertDialog.Builder(this).setTitle("Автозапуск")
                    .setMessage("Плата будет сама печатать этот скрипт при каждом включении. Подключайте её только к своему компьютеру. Включить?")
                    .setNegativeButton("Отмена", null).setPositiveButton("Включить") { _, _ -> scrUpload(true) }.showThemed()
            }
        }
        p.addView(row(48, scrAutoBtn, small("[ ✖ стереть с платы ]") { hid?.takeIf { it.state == HidLink.State.READY || it.state == HidLink.State.USB_OFF }?.clearScript(); hidScripts.getOrNull(hidScriptIdx)?.auto = false; scrSave(); scrRenderAuto(); say("> скрипт стёрт с платы") }),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        p.addView(text("Ducky Script: STRING текст · ENTER TAB ESC · GUI/CTRL/ALT/SHIFT [клавиша] · DELAY мс · " +
            "MOUSE MOVE dx dy · MOUSE LEFT/RIGHT/SCROLL n · REM комментарий. Нужна прошивка донгла 1.5 (ESP32-C3 — 1.3).", 12f, Term.DIM).apply {
            typeface = Term.ru; setPadding(dp(4), dp(10), 0, 0) })
        scrParse(); scrRenderAuto()
        return p
    }

    /* ---------- «Тачпад» → «светодиод»: цвет светодиода на донгле ---------- */

    private var ledMode = 0
    private var ledHue = 210f
    private var ledColor = Color.rgb(0, 120, 255)
    private var ledBright = 40
    private var ledLastSent = 0L
    private var ledSentThisLink = false
    private val ledModeBtns = ArrayList<TextView>()
    private val ledRgbOnly = ArrayList<View>()
    private lateinit var ledPreview: View
    private lateinit var ledBrightSlider: GradientSlider
    private val ledRunnable = Runnable { ledSendNow() }

    private val LED_SWATCHES = intArrayOf(0xFF0000, 0xFF6000, 0xFFC800, 0x80FF00, 0x00FF40, 0x00FFC0,
        0x00C0FF, 0x0040FF, 0x8000FF, 0xFF00C0, 0xFFFFFF, 0xFFB070).map { it or 0xFF000000.toInt() }

    private fun ledLoad() {
        val v = getPreferences(MODE_PRIVATE).getString("hid_led", null)?.split(",")?.mapNotNull { it.toIntOrNull() } ?: return
        if (v.size >= 5) { ledMode = v[0].coerceIn(0, 4); ledColor = Color.rgb(v[1], v[2], v[3]); ledBright = v[4].coerceIn(0, 255) }
        if (v.size >= 6) ledHue = v[5].toFloat()
    }

    private fun ledSave() = getPreferences(MODE_PRIVATE).edit().putString("hid_led",
        "$ledMode,${Color.red(ledColor)},${Color.green(ledColor)},${Color.blue(ledColor)},$ledBright,${ledHue.toInt()}").apply()

    /** Отправить донглу; во время движения ползунка — не чаще раза в 60 мс. */
    private fun ledApply(final: Boolean) {
        ledSave(); ledRender()
        ui.removeCallbacks(ledRunnable)
        val wait = 60 - (SystemClock.uptimeMillis() - ledLastSent)
        if (final || wait <= 0) ledSendNow() else ui.postDelayed(ledRunnable, wait)
        if (final && hid?.let { it.state == HidLink.State.READY || it.state == HidLink.State.USB_OFF } != true)
            say("> донгл не подключён — цвет применится при подключении")
    }

    private fun ledSendNow() {
        ledLastSent = SystemClock.uptimeMillis()
        hid?.takeIf { it.state == HidLink.State.READY || it.state == HidLink.State.USB_OFF }
            ?.led(ledMode, Color.red(ledColor), Color.green(ledColor), Color.blue(ledColor), ledBright)
    }

    /** Цвет предпросмотра: выбранный × яркость (на C3 — синий). */
    private fun ledShown(): Int {
        if (ledMode == 4) return Color.BLACK
        val c = if (hid?.ledMono == true) Color.rgb(0, 90, 255) else if (ledMode == 3) Color.HSVToColor(floatArrayOf(ledHue, 1f, 1f)) else ledColor
        val k = 0.15f + 0.85f * ledBright / 255f
        return Color.rgb((Color.red(c) * k).toInt(), (Color.green(c) * k).toInt(), (Color.blue(c) * k).toInt())
    }

    private fun ledRender() {
        if (!::ledPreview.isInitialized) return
        val mono = hid?.ledMono == true
        ledModeBtns.forEachIndexed { i, b -> styleTab(b, i == ledMode); if (i == 3) b.text = btnLabel(if (mono) "мигает" else "радуга") }
        ledRgbOnly.forEach { it.visibility = if (mono) View.GONE else View.VISIBLE }
        (ledPreview.background as android.graphics.drawable.GradientDrawable).setColor(if (ledMode == 0) Term.FAINT else ledShown())
        ledBrightSlider.setTrack(intArrayOf(Color.BLACK, if (mono) Color.rgb(0, 90, 255) else ledColor))
    }

    private fun buildLedPage(): View {
        ledLoad()
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        fun small(label: String, click: () -> Unit) = mocButton(label) { click() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 12f else 13f) }
        // режимы
        ledModeBtns.clear()
        val modes = listOf("авто", "цвет", "дыхание", "радуга", "выкл").mapIndexed { i, l ->
            small(l) { ledMode = i; ledApply(true) }.also { ledModeBtns += it }
        }
        p.addView(LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            modes.forEachIndexed { i, v -> addView(v, LinearLayout.LayoutParams(0, dp(46), 1f).apply { if (i > 0) leftMargin = dp(5) }) }
        }, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        p.addView(text("авто — светодиод показывает статус: синий мигает — ждёт телефон, зелёный — подключён", 12f, Term.DIM).apply {
            typeface = Term.ru; setPadding(dp(4), dp(4), 0, 0) })
        // предпросмотр
        ledPreview = View(this).apply {
            background = android.graphics.drawable.GradientDrawable().apply { cornerRadius = dp(14).toFloat(); setStroke(dp(1), Term.LINE) }
        }
        p.addView(ledPreview, LinearLayout.LayoutParams(-1, dp(56)).apply { topMargin = dp(10) })
        // палитра 2×6
        LED_SWATCHES.chunked(6).forEach { r ->
            val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            r.forEachIndexed { i, c ->
                row.addView(View(this).apply {
                    background = android.graphics.drawable.GradientDrawable().apply { cornerRadius = dp(10).toFloat(); setColor(c); setStroke(dp(1), Term.LINE) }
                    setOnClickListener {
                        glitch(it); ledColor = c; val hsv = FloatArray(3); Color.colorToHSV(c, hsv); ledHue = hsv[0]
                        if (ledMode == 0 || ledMode == 4 || ledMode == 3) ledMode = 1
                        ledApply(true)
                    }
                }, LinearLayout.LayoutParams(0, dp(42), 1f).apply { if (i > 0) leftMargin = dp(6) })
            }
            ledRgbOnly += row
            p.addView(row, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        }
        // оттенок
        val rainbow = IntArray(7) { Color.HSVToColor(floatArrayOf(it * 60f, 1f, 1f)) }
        val hue = GradientSlider(this, rainbow, ledHue / 360f, null, rainbow[0]) { v, final ->
            ledHue = v * 360f; ledColor = Color.HSVToColor(floatArrayOf(ledHue, 1f, 1f))
            if (ledMode == 0 || ledMode == 4 || ledMode == 3) ledMode = 1
            ledApply(final)
        }
        val hueBox = sliderBox(hue, "оттенок", "")
        ledRgbOnly += hueBox
        p.addView(hueBox, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        // яркость
        ledBrightSlider = GradientSlider(this, intArrayOf(Color.BLACK, ledColor), ledBright / 255f, 40 / 255f, ledColor) { v, final ->
            ledBright = (v * 255).toInt().coerceIn(0, 255)
            if (ledMode == 0 || ledMode == 4) ledMode = 1
            ledApply(final)
        }
        p.addView(sliderBox(ledBrightSlider, "тусклее", "ярче"), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        p.addView(text("Нужна прошивка донгла 1.3 (ESP32-C3 — 1.2). На ESP32-C3 светодиод синий — меняются яркость и режим.", 12f, Term.DIM).apply {
            typeface = Term.ru; setPadding(dp(4), dp(10), 0, 0) })
        ledRender()
        return p
    }

    /* ---------- Тачпад: зажатие клавиш, залипающие модификаторы, свои сочетания ---------- */

    private var stickyMods = 0
    private val stickyBtns = ArrayList<Pair<TextView, Int>>()
    /** Залипшие (зажатые долгим нажатием) быстрые клавиши/сочетания: кнопка + действие снятия подсветки. */
    private val heldKeys = ArrayList<Pair<TextView, () -> Unit>>()
    /** Залипшие кнопки мыши (маска) и их кнопки для подсветки. */
    private var mouseLatch = 0
    private val mouseBtns = ArrayList<Pair<TextView, Int>>()
    /** Режим «рисовать»: касание поля сразу зажимает левую кнопку и ведёт. */
    private var drawMode = false
    private lateinit var combosBox: LinearLayout
    private var combosEdit = false
    private class Combo(var name: String, val mods: Int, val code: Int)
    private var combos = ArrayList<Combo>()

    /**
     * Клавиша: короткое нажатие — нажал-отпустил (KEYDOWN на касание, KEYUP при отпускании);
     * долгое нажатие (500 мс) — «зажать»: клавиша остаётся нажатой и подсвеченной после отпускания,
     * повторное касание — отпустить. Несколько клавиш можно держать одновременно (игры: W+A).
     */
    @android.annotation.SuppressLint("ClickableViewAccessibility")
    private fun holdButton(label: String, mods: Int, code: Int) = mocButton(label) {}.apply {
        typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 12f else 13f)
        isSingleLine = true; ellipsize = android.text.TextUtils.TruncateAt.END
        var armed = false     // палец на кнопке, KEYDOWN отправлен
        var latched = false   // клавиша зафиксирована (держится после отпускания)
        fun release() { latched = false; armed = false; styleTab(this, false); hid?.keyUp(mods, code); heldKeys.removeAll { it.first === this } }
        val latchSoon = Runnable { if (armed) { latched = true; performHapticFeedback(HapticFeedbackConstants.LONG_PRESS) } }
        setOnTouchListener { v, e ->
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    if (latched) { release(); return@setOnTouchListener true }   // касание зафиксированной — отпустить
                    armed = true; styleTab(this, true); glitch(v); v.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                    hidSend { keyDown(mods, code) }
                    postDelayed(latchSoon, 500)
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> if (armed) {
                    removeCallbacks(latchSoon)
                    if (latched) {
                        // остаётся зажатой — подсветку не снимаем, запоминаем для «отпустить всё»
                        armed = false; heldKeys.removeAll { it.first === this }; heldKeys += this to { release() }
                    } else {
                        armed = false; styleTab(this, false); hid?.keyUp(mods, code)
                    }
                    if (e.actionMasked == MotionEvent.ACTION_UP) v.performClick()
                }
            }
            true
        }
    }

    /** Кнопка мыши с залипанием: касание — зажать (buttons с битом), ещё касание — отпустить. */
    private fun toggleMouseBtn(bit: Int) {
        val on = mouseLatch and bit == 0
        mouseLatch = if (on) mouseLatch or bit else mouseLatch and bit.inv()
        hidSend { buttons(mouseLatch) }
        mouseBtns.forEach { (b, m) -> styleTab(b, mouseLatch and m != 0) }
    }

    /** Есть ли что-то зажатое (модификаторы, клавиши или кнопки мыши). */
    private fun hidAnyHeld() = stickyMods != 0 || mouseLatch != 0 || heldKeys.isNotEmpty()

    private fun toggleSticky(m: Int) {
        val on = stickyMods and m == 0
        hidSend { if (on) keyDown(m, 0) else keyUp(m, 0) }
        stickyMods = if (on) stickyMods or m else stickyMods and m.inv()
        stickyBtns.forEach { (b, bm) -> styleTab(b, stickyMods and bm != 0) }
    }

    /** Отпустить всё на донгле и снять подсветку залипших модификаторов, клавиш и кнопок мыши. */
    private fun hidReleaseAll() {
        hid?.takeIf { it.state == HidLink.State.READY || it.state == HidLink.State.USB_OFF }?.releaseAll()
        stickyMods = 0
        stickyBtns.forEach { (b, _) -> styleTab(b, false) }
        heldKeys.forEach { (b, _) -> styleTab(b, false) }
        heldKeys.clear()
        mouseLatch = 0
        mouseBtns.forEach { (b, _) -> styleTab(b, false) }
    }

    /** Полноэкранный тачпад: большое поле + две кнопки (левая/правая) снизу, как на ноутбуке.
     *  Делаем оверлеем внутри активности (а не Dialog) — так гарантированно рисуется и содержимое, и текстура. */
    private fun openFullTouchpad() {
        val frame = rootFrame ?: return
        if (fullTouch != null) return
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; setBackgroundColor(Term.BG)
            setPadding(dp(10), dp(10), dp(10), dp(10)); isClickable = true   // перехватываем касания, не пропускаем на фон
        }
        val top = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        top.addView(text("тачпад — ведите пальцем, кнопки снизу", 13f, Term.DIM).apply {
            typeface = Term.ru; gravity = Gravity.CENTER_VERTICAL }, LinearLayout.LayoutParams(0, dp(44), 1f))
        top.addView(mocButton("[ ✕ закрыть ]") { closeFullTouchpad() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f) },
            LinearLayout.LayoutParams(dp(140), dp(44)))
        root.addView(top)
        // поле с выраженной текстурой (strong=true), занимает всё оставшееся место
        val pad = TouchpadView(this, { hidSens }, {
            hid?.takeIf { it.state == HidLink.State.READY || it.state == HidLink.State.USB_OFF }
                ?: null.also { if (hid?.state != HidLink.State.SCANNING) say("> донгл не подключён — [ подключить ]", err = true) }
        }, { drawMode }, true)
        root.addView(pad, LinearLayout.LayoutParams(-1, 0, 1f).apply { topMargin = dp(10) })
        var mask = 0
        fun hold(bit: Int, label: String): TextView {
            // выделенные кнопки: рамка-плашка + подсветка при нажатии
            val b = mocButton(label) {}.apply {
                typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
                background = Term.boxBg(this@MainActivity); setTextColor(Term.FG)
            }
            b.setOnTouchListener { v, e ->
                when (e.actionMasked) {
                    MotionEvent.ACTION_DOWN -> { mask = mask or bit; hidSend { buttons(mask) }; styleTab(b, true); v.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY) }
                    MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> { mask = mask and bit.inv(); hid?.buttons(mask); styleTab(b, false) }
                }
                true
            }
            return b
        }
        root.addView(LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            addView(hold(1, "ЛЕВАЯ"), LinearLayout.LayoutParams(0, dp(76), 1f))
            addView(hold(2, "ПРАВАЯ"), LinearLayout.LayoutParams(0, dp(76), 1f).apply { leftMargin = dp(10) })
        }, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        fullTouch = root
        frame.addView(root, FrameLayout.LayoutParams(-1, -1))
        root.bringToFront()
    }

    private fun closeFullTouchpad() {
        val v = fullTouch ?: return
        hid?.buttons(0)
        rootFrame?.removeView(v)
        fullTouch = null
    }

    /** Спросить название и открыть приложение на компьютере через меню «Пуск». */
    private fun promptOpenApp() {
        val input = android.widget.EditText(this).apply {
            hint = "например: chrome, word, калькулятор"; setTextColor(Term.FG); setHintTextColor(Term.DIM); typeface = Term.ru
            background = Term.boxBg(this@MainActivity); setPadding(dp(12), dp(4), dp(12), dp(4)); setSingleLine()
        }
        AlertDialog.Builder(this).setTitle("Открыть приложение на ПК")
            .setMessage("Название наберётся в меню «Пуск» (Windows) и нажмётся Enter.")
            .setView(input)
            .setNegativeButton("Отмена", null)
            .setPositiveButton("Открыть") { _, _ -> val n = input.text.toString().trim(); if (n.isNotEmpty()) hidOpenApp(n) }
            .showThemed()
    }

    /** Открыть приложение по имени: Win → набрать имя → Enter (для Windows-ПК). */
    private fun hidOpenApp(name: String) {
        val l = hid?.takeIf { it.state == HidLink.State.READY || it.state == HidLink.State.USB_OFF }
            ?: return say("> донгл не подключён — [ подключить ]", err = true)
        val h = android.os.Handler(android.os.Looper.getMainLooper())
        l.key(HidLink.WIN, 0)                                               // открыть Пуск
        h.postDelayed({ l.text(name) }, 500)
        h.postDelayed({ l.key(0, 0x28) }, 500L + 80L * name.length + 350L)  // Enter
        say("> открываю «$name» на компьютере…", ok = true)
    }

    private fun comboLabel(mods: Int, code: Int): String {
        val parts = ArrayList<String>()
        if (mods and HidLink.CTRL != 0) parts += "Ctrl"; if (mods and HidLink.SHIFT != 0) parts += "Shift"
        if (mods and HidLink.ALT != 0) parts += "Alt"; if (mods and HidLink.WIN != 0) parts += "Win"
        HID_KEYS.firstOrNull { it.second == code && code != 0 }?.let { parts += it.first }
        return parts.joinToString("+").ifEmpty { "—" }
    }

    /** Клавиши для конструктора сочетаний: подпись → HID-код. */
    private val HID_KEYS: List<Pair<String, Int>> by lazy {
        ('A'..'Z').mapIndexed { i, ch -> ch.toString() to 0x04 + i } +
            (1..9).map { it.toString() to 0x1D + it } + listOf("0" to 0x27) +
            (1..12).map { "F$it" to 0x39 + it } +
            listOf("Esc" to 0x29, "Tab" to 0x2B, "Enter" to 0x28, "Space" to 0x2C, "⌫" to 0x2A, "Del" to 0x4C, "Insert" to 0x49,
                "Home" to 0x4A, "End" to 0x4D, "PgUp" to 0x4B, "PgDn" to 0x4E, "←" to 0x50, "→" to 0x4F, "↑" to 0x52, "↓" to 0x51,
                "PrtSc" to 0x46, "Pause" to 0x48, "CapsLock" to 0x39, "-" to 0x2D, "=" to 0x2E, "[" to 0x2F, "]" to 0x30,
                ";" to 0x33, "'" to 0x34, "," to 0x36, "." to 0x37, "/" to 0x38, "`" to 0x35)
    }

    private fun loadCombos() {
        combos = ArrayList()
        runCatching {
            val a = org.json.JSONArray(getPreferences(MODE_PRIVATE).getString("hid_combos", "[]"))
            for (i in 0 until a.length()) a.getJSONObject(i).let { combos += Combo(it.getString("n"), it.getInt("m"), it.getInt("k")) }
        }
    }

    private fun saveCombos() {
        val a = org.json.JSONArray()
        combos.forEach { a.put(org.json.JSONObject().put("n", it.name).put("m", it.mods).put("k", it.code)) }
        getPreferences(MODE_PRIVATE).edit().putString("hid_combos", a.toString()).apply()
        renderCombos()
    }

    private fun renderCombos() {
        if (!::combosBox.isInitialized) return
        combosBox.removeAllViews()
        val views = combos.map { c ->
            if (combosEdit) mocButton(c.name) { comboMenu(c) }.apply {
                typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 12f else 13f); styleTab(this, true)
                isSingleLine = true; ellipsize = android.text.TextUtils.TruncateAt.END
            } else holdButton(c.name, c.mods, c.code)
        } + mocButton(btnLabel("[ + сочетание ]")) { comboBuilder() }.apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 11f else 12f) } +
            (if (combos.isNotEmpty()) listOf(mocButton(btnLabel(if (combosEdit) "[ готово ]" else "[ изменить ]")) { combosEdit = !combosEdit; renderCombos() }
                .apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 11f else 12f) }) else emptyList())
        views.chunked(4).forEach { r ->
            combosBox.addView(LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                r.forEachIndexed { i, v -> addView(v, LinearLayout.LayoutParams(0, dp(46), 1f).apply { if (i > 0) leftMargin = dp(6) }) }
                repeat(4 - r.size) { addView(View(this@MainActivity), LinearLayout.LayoutParams(0, dp(46), 1f).apply { leftMargin = dp(6) }) }
            }, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        }
    }

    private fun comboMenu(c: Combo) {
        AlertDialog.Builder(this).setTitle(c.name).setItems(arrayOf("Переименовать", "Удалить")) { _, w ->
            if (w == 0) askText("Имя сочетания", c.name) { n -> c.name = n; saveCombos() }
            else { combos.remove(c); if (combos.isEmpty()) combosEdit = false; saveCombos() }
        }.showThemed()
    }

    /** Конструктор: модификаторы переключателями, клавиша из списка, имя — по желанию. */
    private fun comboBuilder() {
        var mods = 0; var code = 0
        val box = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(dp(20), dp(8), dp(20), 0) }
        val rows = ArrayList<() -> Unit>()
        fun line(label: () -> String, click: () -> Unit) = TextView(this).apply {
            typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f); setPadding(0, dp(10), 0, dp(10))
            val upd = { text = label() }; rows += upd; upd()
            setOnClickListener { click(); rows.forEach { it() } }
        }
        val preview = TextView(this).apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f); setPadding(0, 0, 0, dp(6)) }
        rows += { preview.text = "сочетание: " + comboLabel(mods, code) }
        box.addView(preview)
        for ((l, m) in listOf("Ctrl" to HidLink.CTRL, "Shift" to HidLink.SHIFT, "Alt" to HidLink.ALT, "Win" to HidLink.WIN))
            box.addView(line({ (if (mods and m != 0) "☑ " else "☐ ") + l }) { mods = mods xor m })
        lateinit var keyLine: TextView
        keyLine = line({ "клавиша: " + (HID_KEYS.firstOrNull { it.second == code && code != 0 }?.first ?: "нет (только модификаторы)") + "  ▾" }) {
            val names = listOf("нет (только модификаторы)") + HID_KEYS.map { it.first }
            AlertDialog.Builder(this).setTitle("Клавиша").setItems(names.toTypedArray()) { _, w ->
                code = if (w == 0) 0 else HID_KEYS[w - 1].second; rows.forEach { it() }
            }.showThemed()
        }
        box.addView(keyLine)
        val name = android.widget.EditText(this).apply { hint = "имя (необязательно)"; setSingleLine() }
        box.addView(name)
        rows.forEach { it() }
        AlertDialog.Builder(this).setTitle("Новое сочетание").setView(box).setNegativeButton("Отмена", null)
            .setPositiveButton("Сохранить") { _, _ ->
                if (mods == 0 && code == 0) return@setPositiveButton say("Выберите клавишу или модификатор", err = true)
                combos += Combo(name.text.toString().trim().ifEmpty { comboLabel(mods, code) }, mods, code); saveCombos()
            }.showThemed()
    }

    /* ---------- Вкладка «Библиотека»: тысячи ИК-пультов (Flipper-IRDB) ---------- */

    private var libIndex: LinkedHashMap<String, List<String>>? = null
    private val libBrandCache = HashMap<String, List<Lib.Model>>()
    private var libCat: String? = null            // null — экран «Тип устройства»
    private var libBrand: String? = null          // null — экран «Бренды»
    private var libModels: List<Lib.Model> = emptyList()
    private var libModelIdx = 0
    private var libCands: List<Lib.Candidate> = emptyList()
    private var libCandIdx = 0
    private var libMode = LIB_MATCH               // после бренда: подбор / список моделей / пульт
    private var libFromList = false               // пульт открыт из списка (назад — в список)
    @Volatile private var libLoading = false
    private lateinit var libPanel: View
    private lateinit var libFilter: android.widget.EditText
    private lateinit var libInfo: TextView
    private lateinit var libBody: LinearLayout
    private lateinit var libTop: LinearLayout
    private var mainScroll: ScrollView? = null
    private var libAz: LinearLayout? = null       // липкий алфавит справа (экран брендов)
    private val libSections = LinkedHashMap<String, View>()

    /**
     * Библиотека как у «умных пультов»: Тип устройства → Бренды (поиск, частые, алфавит) →
     * Подбор пульта (жмёте POWER, «да» / «нет», перебор) → пульт со всеми кнопками.
     * Можно и без подбора — понятным списком моделей. Данные — открытая база Flipper-IRDB с сайта.
     */
    private fun buildLibPanel(): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        libTop = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        p.addView(libTop, LinearLayout.LayoutParams(-1, -2))
        libInfo = text("Загрузка библиотеки…", 13f, Term.DIM).apply { typeface = Term.ru; setPadding(dp(2), dp(2), 0, dp(4)) }
        p.addView(libInfo)
        libFilter = android.widget.EditText(this).apply {
            hint = "🔍  поиск"; setTextColor(Term.FG); setHintTextColor(Term.DIM); typeface = Term.ru
            background = Term.boxBg(this@MainActivity); setPadding(dp(14), 0, dp(12), 0); setSingleLine()
            addTextChangedListener(object : android.text.TextWatcher {
                override fun afterTextChanged(e: android.text.Editable?) {}
                override fun beforeTextChanged(c: CharSequence?, a: Int, b: Int, d: Int) {}
                override fun onTextChanged(c: CharSequence?, a: Int, b: Int, d: Int) {
                    if (libCat != null && (libBrand == null || libMode == LIB_LIST)) renderLib()
                }
            })
        }
        p.addView(libFilter, LinearLayout.LayoutParams(-1, dp(48)).apply { topMargin = dp(4) })
        libBody = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        p.addView(libBody, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        p.addView(text("Пульты из открытой базы Flipper-IRDB. Команды уходят через текущий [tx].", 12f, Term.DIM).apply {
            typeface = Term.ru; setPadding(dp(2), dp(14), 0, 0) })
        return p
    }

    /** Липкий алфавит справа экрана: тап или проведение пальцем — прыжок к разделу. */
    private fun attachLibAz(frame: FrameLayout, scroll: ScrollView) {
        mainScroll = scroll
        val az = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(4), dp(6), dp(4), dp(6)); visibility = View.GONE
            background = android.graphics.drawable.GradientDrawable().apply {
                cornerRadius = dp(14).toFloat(); setColor(Term.BG and 0x00FFFFFF or (0xCC shl 24)); setStroke(dp(1), Term.LINE)
            }
        }
        az.setOnTouchListener { v, e ->
            val n = (v as LinearLayout).childCount
            if (n > 0 && (e.action == android.view.MotionEvent.ACTION_DOWN || e.action == android.view.MotionEvent.ACTION_MOVE)) {
                val inner = (e.y - v.paddingTop).coerceIn(0f, (v.height - v.paddingTop - v.paddingBottom - 1).toFloat())
                val i = (inner / ((v.height - v.paddingTop - v.paddingBottom).toFloat() / n)).toInt().coerceIn(0, n - 1)
                val l = (v.getChildAt(i) as TextView).text.toString()
                libSections[l]?.let { libScrollTo(it) }
                if (e.action == android.view.MotionEvent.ACTION_DOWN) v.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
            }
            if (e.action == android.view.MotionEvent.ACTION_UP) v.performClick()
            true
        }
        frame.addView(az, FrameLayout.LayoutParams(-2, -2, Gravity.END or Gravity.TOP).apply {
            rightMargin = dp(2); topMargin = (resources.displayMetrics.heightPixels * 0.30f).toInt() })
        libAz = az
    }

    private fun libScrollTo(v: View) {
        val sc = mainScroll ?: return
        var y = 0; var c: View = v
        while (c !== sc) { y += c.top; c = (c.parent as? View) ?: return }
        sc.scrollTo(0, (y - dp(8)).coerceAtLeast(0))
    }

    private fun libUpdateAz(letters: List<String>) {
        val az = libAz ?: return
        val show = letters.size > 3 && ::libPanel.isInitialized && libPanel.visibility == View.VISIBLE
        az.removeAllViews()
        if (!show) { az.visibility = View.GONE; return }
        val h = resources.displayMetrics.heightPixels
        val each = ((h * 0.60f) / letters.size).toInt().coerceIn(dp(11), dp(20))
        letters.forEach { l ->
            az.addView(TextView(this).apply {
                text = l; typeface = Term.ru; gravity = Gravity.CENTER; includeFontPadding = false
                setTextSize(TypedValue.COMPLEX_UNIT_PX, each * 0.72f); setTextColor(Term.FG)
            }, LinearLayout.LayoutParams(dp(22), each))
        }
        az.visibility = View.VISIBLE
    }

    private fun libHideAz() { libAz?.visibility = View.GONE }

    /** Загрузить index.json один раз (в фоне), закэшировать в памяти. */
    private fun loadLibIndex() {
        if (libIndex != null) { if (::libBody.isInitialized) renderLib(); return }
        if (libLoading) return
        libLoading = true
        if (::libInfo.isInitialized) { libInfo.text = "Загрузка библиотеки…"; libFilter.visibility = View.GONE }
        io.execute {
            val idx = runCatching { Lib.parseIndex(Lib.get(Lib.BASE + "index.json")) }.getOrNull()
            ui.post {
                libLoading = false
                if (idx == null) {
                    if (::libInfo.isInitialized) libInfo.text = "Не удалось загрузить — проверьте интернет"
                    if (::libBody.isInitialized) { libBody.removeAllViews(); libBody.addView(libBtn("[ ⟳ повторить ]") { loadLibIndex() }, LinearLayout.LayoutParams(-1, dp(50))) }
                    say("Библиотека недоступна", err = true)
                } else {
                    libIndex = idx
                    if (libCat != null && libCat !in idx) libCat = null
                    renderLib()
                }
            }
        }
    }

    private fun libSubtitle(): String {
        val c = libCat ?: return "библиотека :: тип устройства"
        val k = Lib.kindOf(c).ru
        val b = libBrand ?: return "библиотека :: $k"
        return when (libMode) {
            LIB_MATCH -> "подбор пульта :: $k :: ${Lib.pretty(b)}"
            LIB_LIST -> "библиотека :: $k :: ${Lib.pretty(b)}"
            else -> "пульт :: ${Lib.pretty(b)} :: ${libModels.getOrNull(libModelIdx)?.name?.let { Lib.pretty(it) } ?: ""}"
        }
    }

    private fun libBtn(label: String, big: Boolean = false, click: () -> Unit) = mocButton(label) { click() }.apply {
        typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (big) (if (clean) 18f else 22f) else if (clean) 13f else 15f)
    }

    /** Шаг назад по библиотеке; false — назад некуда (уже на «Тип устройства»). */
    private fun libBack(): Boolean {
        when {
            libCat == null -> return false
            libBrand == null -> libCat = null
            libMode == LIB_REMOTE && libFromList -> libMode = LIB_LIST
            libMode == LIB_REMOTE -> libMode = LIB_MATCH
            else -> { libBrand = null; libModels = emptyList(); libCands = emptyList() }
        }
        libFilter.setText(""); renderLib(); mainScroll?.scrollTo(0, 0)
        return true
    }

    /** Строка «◀ назад · где мы». */
    private fun libHeader(title: String) {
        libTop.addView(LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
            addView(libBtn("[ ◀ ]") { libBack() }, LinearLayout.LayoutParams(dp(58), dp(44)))
            addView(text(title, 17f, Term.FG).apply {
                typeface = Term.ru; setPadding(dp(12), 0, 0, 0); isSingleLine = true; ellipsize = android.text.TextUtils.TruncateAt.END
            }, LinearLayout.LayoutParams(0, -2, 1f))
        }, LinearLayout.LayoutParams(-1, -2).apply { bottomMargin = dp(8) })
    }

    private fun renderLib() {
        if (!::libBody.isInitialized) return
        libBody.removeAllViews(); libTop.removeAllViews(); libSections.clear()
        val idx = libIndex
        if (idx == null) { libInfo.text = if (libLoading) "Загрузка библиотеки…" else "Нет данных"; libFilter.visibility = View.GONE; libHideAz(); return }
        val cat = libCat
        when {
            cat == null -> renderLibKinds(idx)
            libBrand == null -> renderLibBrands(cat, idx[cat] ?: emptyList())
            libMode == LIB_MATCH -> renderLibMatch()
            libMode == LIB_LIST -> renderLibList()
            else -> renderLibRemote()
        }
        if (cat == null || libBrand != null) libHideAz()
        if (::subtitle.isInitialized && libPanel.visibility == View.VISIBLE) subtitle.text = libSubtitle()
    }

    /* ---------- 1. Тип устройства: плитки ---------- */

    private fun libTile(icon: String, name: String, sub: String, big: Boolean, click: () -> Unit) = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER
        background = Term.boxBg(this@MainActivity); setPadding(dp(4), dp(6), dp(4), dp(6))
        addView(TextView(this@MainActivity).apply { text = icon; gravity = Gravity.CENTER; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (big) 34f else 26f) })
        addView(TextView(this@MainActivity).apply {
            text = name; typeface = Term.ru; gravity = Gravity.CENTER; setTextColor(Term.FG); maxLines = 2
            setTextSize(TypedValue.COMPLEX_UNIT_SP, if (big) 16f else 13f); setPadding(0, dp(4), 0, 0)
        })
        if (sub.isNotEmpty()) addView(TextView(this@MainActivity).apply {
            text = sub; typeface = Term.ru; gravity = Gravity.CENTER; setTextColor(Term.DIM); setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
        })
        isClickable = true
        setOnClickListener { glitch(it); it.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY); click() }
    }

    private fun renderLibKinds(idx: LinkedHashMap<String, List<String>>) {
        libFilter.visibility = View.GONE
        libInfo.text = "Тип устройства"
        // последний подобранный пульт — в одно касание
        val last = getPreferences(MODE_PRIVATE).getString(PREF_LIB_LAST, null)?.split('\t')
        if (last != null && last.size == 3 && idx[last[0]]?.contains(last[1]) == true) {
            libBody.addView(libBtn("[ ↩ ${Lib.pretty(last[1])} · ${Lib.pretty(last[2])} ]") { libOpenBrand(last[0], last[1], last[2]) }.apply {
                isSingleLine = true; ellipsize = android.text.TextUtils.TruncateAt.END
            }, LinearLayout.LayoutParams(-1, dp(48)).apply { bottomMargin = dp(10) })
        }
        val kinds = Lib.kinds(idx.keys)
        fun row(items: List<Lib.Kind>, cols: Int, big: Boolean) {
            items.chunked(cols).forEach { chunk ->
                libBody.addView(LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL; isBaselineAligned = false
                    for (i in 0 until cols) {
                        val k = chunk.getOrNull(i)
                        val v: View = if (k == null) View(this@MainActivity) else {
                            val n = idx[k.cat]?.size ?: 0
                            libTile(k.icon, k.ru, "$n ${plural(n, "бренд", "бренда", "брендов")}", big) {
                                libCat = k.cat; libBrand = null; libFilter.setText(""); renderLib(); mainScroll?.scrollTo(0, 0)
                            }
                        }
                        addView(v, LinearLayout.LayoutParams(0, dp(if (big) 116 else 104), 1f).apply { if (i > 0) leftMargin = dp(8) })
                    }
                }, LinearLayout.LayoutParams(-1, -2).apply { bottomMargin = dp(8) })
            }
        }
        row(kinds.take(4), 2, true)
        row(kinds.drop(4), 3, false)
    }

    private fun plural(n: Int, one: String, few: String, many: String): String {
        val m10 = n % 10; val m100 = n % 100
        return if (m10 == 1 && m100 != 11) one else if (m10 in 2..4 && m100 !in 12..14) few else many
    }

    /* ---------- 2. Бренды: поиск, частые, алфавит ---------- */

    private fun libSection(title: String, key: String) {
        val h = text(title, 14f, Term.FG).apply {
            typeface = Term.ru; setPadding(dp(12), dp(6), dp(12), dp(6))
            background = android.graphics.drawable.GradientDrawable().apply { setColor(Term.FAINT); cornerRadius = dp(6).toFloat() }
        }
        libBody.addView(h, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10); bottomMargin = dp(2); rightMargin = dp(30) })
        libSections[key] = h
    }

    private fun libRow(title: String, sub: String?, click: () -> Unit) {
        libBody.addView(LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; setPadding(dp(12), dp(8), dp(12), dp(8))
            background = Term.boxBg(this@MainActivity); isClickable = true
            setOnClickListener { glitch(it); click() }
            addView(text(title, 16f, Term.FG).apply { typeface = Term.ru; isSingleLine = true; ellipsize = android.text.TextUtils.TruncateAt.END })
            if (!sub.isNullOrEmpty()) addView(text(sub, 12f, Term.DIM).apply { typeface = Term.ru; isSingleLine = true; ellipsize = android.text.TextUtils.TruncateAt.END })
        }, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(5); rightMargin = dp(30) })
    }

    private fun renderLibBrands(cat: String, all: List<String>) {
        val kind = Lib.kindOf(cat)
        libHeader("${kind.icon}  ${kind.ru} · бренды")
        libFilter.visibility = View.VISIBLE; libFilter.hint = "🔍  поиск бренда"
        (libFilter.layoutParams as? LinearLayout.LayoutParams)?.let { it.rightMargin = dp(30); libFilter.layoutParams = it }
        val q = libFilter.text.toString().trim().lowercase()
        val sorted = all.sortedBy { it.lowercase() }
        if (q.isNotEmpty()) {
            val found = sorted.filter { Lib.pretty(it).lowercase().contains(q) || it.lowercase().contains(q) }
            libInfo.text = "Найдено: ${found.size}"
            found.forEach { b -> libRow(Lib.pretty(b), null) { libOpenBrand(cat, b) } }
            if (found.isEmpty()) libBody.addView(text("Нет такого бренда. Попробуйте «Разное» или другой тип устройства.", 13f, Term.DIM).apply { typeface = Term.ru })
            libHideAz(); return
        }
        libInfo.text = "${all.size} ${plural(all.size, "бренд", "бренда", "брендов")} · выберите свой"
        val letters = ArrayList<String>()
        val pop = Lib.popular(all)
        if (pop.isNotEmpty()) {
            libSection("Часто используемые", "★"); letters += "★"
            pop.forEach { b -> libRow(Lib.pretty(b), null) { libOpenBrand(cat, b) } }
        }
        sorted.groupBy { Lib.letter(it) }.toSortedMap(compareBy<String> { if (it == "#") "￿" else it }).forEach { (l, bs) ->
            libSection(if (l == "#") "Другое" else l, l); letters += l
            bs.forEach { b -> libRow(Lib.pretty(b), null) { libOpenBrand(cat, b) } }
        }
        libUpdateAz(letters)
    }

    /** Загрузить файл бренда (кэш в памяти) и начать подбор; [model] — сразу открыть этот пульт. */
    private fun libOpenBrand(cat: String, brand: String, model: String? = null) {
        val key = "$cat/$brand"
        fun open(models: List<Lib.Model>) {
            libCat = cat; libBrand = brand; libModels = models; libCands = Lib.candidates(models); libCandIdx = 0
            libFromList = false; libFilter.setText("")
            val mi = model?.let { n -> models.indexOfFirst { it.name == n } } ?: -1
            if (mi >= 0) { libModelIdx = mi; libMode = LIB_REMOTE }
            else { libModelIdx = 0; libMode = if (libCands.isEmpty()) LIB_LIST else LIB_MATCH }
            renderLib(); mainScroll?.scrollTo(0, 0)
        }
        libBrandCache[key]?.let { open(it); return }
        libInfo.text = "Загрузка ${Lib.pretty(brand)}…"
        io.execute {
            val models = runCatching {
                Lib.parseBrand(Lib.get(Lib.BASE + android.net.Uri.encode(cat) + "/" + android.net.Uri.encode(brand) + ".json"))
            }.getOrNull()
            ui.post {
                if (models == null) { say("Не удалось загрузить ${Lib.pretty(brand)}", err = true); libInfo.text = "Ошибка загрузки — проверьте интернет" }
                else { libBrandCache[key] = models; open(models) }
            }
        }
    }

    /* ---------- 3. Подбор пульта ---------- */

    private fun renderLibMatch() {
        libFilter.visibility = View.GONE
        val kind = Lib.kindOf(libCat ?: "")
        libHeader("Подбор пульта · ${Lib.pretty(libBrand ?: "")}")
        val n = libCands.size
        if (n == 0) { libMode = LIB_LIST; renderLib(); return }
        libCandIdx = libCandIdx.coerceIn(0, n - 1)
        val cand = libCands[libCandIdx]
        libInfo.text = "${kind.icon}  Наведите телефон на ${kind.ru.lowercase()} и нажмите кнопку"
        // ‹  ● 3-й пульт / Всего 12  ›
        libBody.addView(LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
            addView(libBtn("[ ‹ ]") { if (libCandIdx > 0) { libCandIdx--; renderLib() } }.apply { alpha = if (libCandIdx > 0) 1f else 0.35f },
                LinearLayout.LayoutParams(dp(56), dp(48)))
            addView(text("● ${libCandIdx + 1}-й пульт / Всего $n", 16f, Term.FG).apply { typeface = Term.ru; gravity = Gravity.CENTER },
                LinearLayout.LayoutParams(0, -2, 1f))
            addView(libBtn("[ › ]") { libNextCand() }.apply { alpha = if (libCandIdx < n - 1) 1f else 0.35f },
                LinearLayout.LayoutParams(dp(56), dp(48)))
        }, LinearLayout.LayoutParams(-1, -2))
        // карточка с крупной кнопкой проверки
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER_HORIZONTAL
            background = Term.boxBg(this@MainActivity); setPadding(dp(16), dp(26), dp(16), dp(18))
        }
        card.addView(libBtn("[ ${Lib.pretty(cand.test.name).uppercase()} ]", big = true) { libSend(cand.test) }.apply {
            isSingleLine = true; ellipsize = android.text.TextUtils.TruncateAt.END
        }, LinearLayout.LayoutParams(-1, dp(92)).apply { leftMargin = dp(24); rightMargin = dp(24) })
        val extra = Lib.extraTests(cand.best, cand.test)
        if (extra.isNotEmpty()) {
            card.addView(text("или проверьте:", 12f, Term.DIM).apply { typeface = Term.ru; setPadding(0, dp(12), 0, dp(4)) })
            card.addView(LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                extra.forEachIndexed { i, b ->
                    addView(libBtn(Lib.pretty(b.name)) { libSend(b) }.apply { isSingleLine = true; ellipsize = android.text.TextUtils.TruncateAt.END },
                        LinearLayout.LayoutParams(0, dp(44), 1f).apply { if (i > 0) leftMargin = dp(6) })
                }
            }, LinearLayout.LayoutParams(-1, -2))
        }
        val more = cand.models.size - 1
        card.addView(text("модель: ${Lib.pretty(cand.best.name)}" + (if (more > 0) "  (+$more с тем же кодом)" else ""), 12f, Term.DIM).apply {
            typeface = Term.ru; gravity = Gravity.CENTER; setPadding(0, dp(12), 0, 0)
        })
        libBody.addView(card, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
        libBody.addView(text("Устройство реагирует? Выберите ✓ — да, ✕ — нет.", 15f, Term.FG).apply {
            typeface = Term.ru; gravity = Gravity.CENTER; setPadding(0, dp(14), 0, dp(8))
        })
        libBody.addView(LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            addView(libBtn("[ ✕ нет ]", big = true) { libNextCand() }, LinearLayout.LayoutParams(0, dp(60), 1f))
            addView(libBtn("[ ✓ да ]", big = true) { libAccept(cand) }, LinearLayout.LayoutParams(0, dp(60), 1f).apply { leftMargin = dp(10) })
        }, LinearLayout.LayoutParams(-1, -2))
        libBody.addView(text("Нет отклика? Нажмите здесь", 14f, Term.FG).apply {
            typeface = Term.ru; gravity = Gravity.CENTER; setPadding(0, dp(16), 0, dp(4))
            paintFlags = paintFlags or android.graphics.Paint.UNDERLINE_TEXT_FLAG
            setOnClickListener { libNoResponseHelp() }
        })
        libBody.addView(text("все модели ${Lib.pretty(libBrand ?: "")} списком (${libModels.size}) →", 14f, Term.FG).apply {
            typeface = Term.ru; gravity = Gravity.CENTER; setPadding(0, dp(8), 0, dp(4))
            paintFlags = paintFlags or android.graphics.Paint.UNDERLINE_TEXT_FLAG
            setOnClickListener { libMode = LIB_LIST; libFilter.setText(""); renderLib() }
        })
    }

    private fun libNextCand() {
        if (libCandIdx < libCands.size - 1) { libCandIdx++; renderLib() }
        else AlertDialog.Builder(this).setTitle("Пульты закончились")
            .setMessage("Проверены все ${libCands.size} вариантов ${Lib.pretty(libBrand ?: "")}. Можно начать сначала, открыть список моделей или выбрать другой бренд.")
            .setPositiveButton("Сначала") { _, _ -> libCandIdx = 0; renderLib() }
            .setNeutralButton("Список моделей") { _, _ -> libMode = LIB_LIST; renderLib() }
            .setNegativeButton("Другой бренд") { _, _ -> libBack() }
            .showThemed()
    }

    private fun libNoResponseHelp() {
        AlertDialog.Builder(this).setTitle("Нет отклика?")
            .setMessage("1. Направьте телефон (ИК-окошко сверху) прямо на устройство, 1–3 м.\n" +
                "2. Проверьте, что выбран рабочий передатчик [tx] и он подключён.\n" +
                "3. Если ничего не меняется — жмите ✕ и пробуйте следующий пульт.\n" +
                "4. Кондиционеры часто реагируют только на POWER/вкл — пробуйте его.")
            .setPositiveButton("Следующий пульт") { _, _ -> libNextCand() }
            .setNegativeButton("Понятно", null)
            .showThemed()
    }

    private fun libAccept(c: Lib.Candidate) {
        libModelIdx = libModels.indexOf(c.best).coerceAtLeast(0)
        libMode = LIB_REMOTE; libFromList = false
        libSaveLast(); say("> пульт подобран: ${Lib.pretty(c.best.name)}", ok = true)
        renderLib(); mainScroll?.scrollTo(0, 0)
    }

    private fun libSaveLast() {
        val m = libModels.getOrNull(libModelIdx) ?: return
        getPreferences(MODE_PRIVATE).edit().putString(PREF_LIB_LAST, "${libCat}\t${libBrand}\t${m.name}").apply()
    }

    /* ---------- список моделей ---------- */

    private fun renderLibList() {
        libHeader("${Lib.pretty(libBrand ?: "")} · модели")
        libFilter.visibility = View.VISIBLE; libFilter.hint = "🔍  поиск модели"
        (libFilter.layoutParams as? LinearLayout.LayoutParams)?.let { it.rightMargin = 0; libFilter.layoutParams = it }
        val q = libFilter.text.toString().trim().lowercase()
        val list = libModels.withIndex().filter { q.isEmpty() || Lib.pretty(it.value.name).lowercase().contains(q) }
        libInfo.text = "${libModels.size} ${plural(libModels.size, "модель", "модели", "моделей")}" + if (q.isEmpty()) "" else " · найдено ${list.size}"
        if (q.isEmpty() && libCands.isNotEmpty()) libBody.addView(libBtn("[ 🎯 подобрать пульт ]") { libMode = LIB_MATCH; libCandIdx = 0; renderLib() },
            LinearLayout.LayoutParams(-1, dp(48)).apply { bottomMargin = dp(4); rightMargin = dp(30) })
        list.forEach { (i, m) ->
            val protos = m.buttons.map { if (it is Lib.Button.Parsed) it.protocol else "raw" }.distinct().take(2).joinToString(", ")
            libRow("${i + 1}. ${Lib.pretty(m.name)}", "${m.buttons.size} ${plural(m.buttons.size, "кнопка", "кнопки", "кнопок")} · $protos") {
                libModelIdx = i; libMode = LIB_REMOTE; libFromList = true; libSaveLast(); renderLib(); mainScroll?.scrollTo(0, 0)
            }
        }
    }

    /* ---------- пульт: все кнопки + перебор моделей ---------- */

    private fun renderLibRemote() {
        libFilter.visibility = View.GONE
        libModelIdx = libModelIdx.coerceIn(0, (libModels.size - 1).coerceAtLeast(0))
        val m = libModels.getOrNull(libModelIdx) ?: run { libMode = LIB_LIST; renderLib(); return }
        libHeader(Lib.pretty(libBrand ?: ""))
        libInfo.text = "${m.buttons.size} ${plural(m.buttons.size, "кнопка", "кнопки", "кнопок")} · не то? листайте модели ‹ ›"
        libBody.addView(LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
            addView(libBtn("[ ‹ ]") { if (libModelIdx > 0) { libModelIdx--; libSaveLast(); renderLib() } }.apply { alpha = if (libModelIdx > 0) 1f else 0.35f },
                LinearLayout.LayoutParams(dp(56), dp(48)))
            addView(libBtn("${Lib.pretty(m.name)} ▾\n${libModelIdx + 1} / ${libModels.size}") { libPickModel() }.apply {
                isSingleLine = false; maxLines = 2; ellipsize = android.text.TextUtils.TruncateAt.END; setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            }, LinearLayout.LayoutParams(0, dp(56), 1f).apply { leftMargin = dp(6); rightMargin = dp(6) })
            addView(libBtn("[ › ]") { if (libModelIdx < libModels.size - 1) { libModelIdx++; libSaveLast(); renderLib() } }.apply { alpha = if (libModelIdx < libModels.size - 1) 1f else 0.35f },
                LinearLayout.LayoutParams(dp(56), dp(48)))
        }, LinearLayout.LayoutParams(-1, -2))
        if (m.buttons.isNotEmpty()) libBody.addView(libButtons(m), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        libBody.addView(LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            if (libCands.isNotEmpty()) addView(libBtn("[ 🎯 подобрать заново ]") { libMode = LIB_MATCH; libCandIdx = 0; renderLib() }, LinearLayout.LayoutParams(0, dp(46), 1f))
            addView(libBtn("[ ☰ все модели ]") { libMode = LIB_LIST; libFilter.setText(""); renderLib() },
                LinearLayout.LayoutParams(0, dp(46), 1f).apply { if (libCands.isNotEmpty()) leftMargin = dp(6) })
        }, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(12) })
    }

    private fun libPickModel() {
        if (libModels.isEmpty()) return
        AlertDialog.Builder(this).setTitle(Lib.pretty(libBrand ?: "Модель"))
            .setItems(libModels.mapIndexed { i, m -> "${i + 1}. ${Lib.pretty(m.name)}  (${m.buttons.size})" }.toTypedArray()) { _, w ->
                libModelIdx = w.coerceIn(0, libModels.size - 1); libSaveLast(); renderLib()
            }.showThemed()
    }

    private fun libButtons(m: Lib.Model): View {
        val grid = GridLayout(this).apply { columnCount = 3; useDefaultMargins = false }
        m.buttons.forEachIndexed { i, b ->
            val btn = mocButton(Lib.pretty(b.name)) { libSend(b) }.apply {
                typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 12f else 14f)
                isSingleLine = true; ellipsize = android.text.TextUtils.TruncateAt.END
            }
            grid.addView(btn, GridLayout.LayoutParams(GridLayout.spec(i / 3), GridLayout.spec(i % 3, 1f)).apply {
                width = 0; height = dp(52); setMargins(dp(3), dp(3), dp(3), dp(3))
            })
        }
        return grid
    }

    /** Отправить кнопку библиотеки: raw — как есть, parsed — развернуть в тайминги. */
    private fun libSend(b: Lib.Button) {
        val tx = current() ?: return say(noTxMessage(), err = true)
        val pattern: IntArray = when (b) {
            is Lib.Button.Raw -> b.raw
            is Lib.Button.Parsed -> Lib.encode(b.protocol, b.a, b.c)?.first
                ?: return say("Протокол «${b.protocol}» пока не поддерживается", err = true)
        }
        if (pattern.isEmpty()) return say("Пустая команда", err = true)
        say("> tx ${b.name} [sent]")
        io.execute { try { tx.transmit(pattern) } catch (e: Exception) { ui.post { say(e.message ?: "Ошибка передачи", err = true) } } }
    }

    /** Номера пультов коротко: «#1803 +3». */
    private fun projSource(p: Projector) = p.source.split(", ").let { if (it.size > 1) "${it[0]} +${it.size - 1}" else it[0] }

    private fun buildProjPanel(): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        projIdx = getPreferences(MODE_PRIVATE).getInt(PREF_PROJ, 0).coerceIn(0, PROJECTORS.size - 1)
        val chips = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; isBaselineAligned = false }
        val grids = PROJECTORS.map { withExtras(it.keys, it.main) }
        val chipViews = ArrayList<TextView>()
        fun select(i: Int) {
            projIdx = i
            extraToggles.forEach { it() }      // другая марка — «доп.» свёрнуто
            chipViews.forEachIndexed { k, c -> styleTab(c, k == i) }
            grids.forEachIndexed { k, g -> g.visibility = if (k == i) View.VISIBLE else View.GONE }
            subtitle.text = PROJECTORS[i].let { "проектор :: ${it.brand} :: ${projSource(it)}" }
            getPreferences(MODE_PRIVATE).edit().putInt(PREF_PROJ, i).apply()
        }
        PROJECTORS.forEachIndexed { i, pr ->
            val c = tabButton(pr.brand) { select(i) }.apply { setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 13f else 18f) }
            chipViews += c
            chips.addView(c, LinearLayout.LayoutParams(0, dp(36), 1f).apply { if (i > 0) leftMargin = dp(6) })
        }
        p.addView(chips, LinearLayout.LayoutParams(-1, -2))
        p.addView(text("Выключение: нажмите POWER два раза — проектор спрашивает подтверждение.", 13f, Term.DIM)
            .apply { typeface = Term.ru; setPadding(dp(2), dp(8), 0, 0) })
        grids.forEach { p.addView(it, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) }) }
        select(projIdx)
        return p
    }
    private var colorPanel: View? = null

    /**
     * Вкладка «Цвет» (только в первой теме): цвет «люминофора» — надписи, рамки, лог на фоне, крысы.
     * Восемь готовых цветов и ползунок «свой оттенок». Выбор сразу применяется и запоминается.
     */
    private fun buildColorPanel(): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        p.addView(text("> phosphor color", 30f, Term.FG))
        p.addView(text("Цвет первой темы: надписи, рамки кнопок, лог на фоне и крысы. Выбор применяется сразу. " +
            "У зелёного есть фон «Матрица» — бегущий код.", 13f, Term.DIM)
            .apply { typeface = Term.ru; setPadding(0, dp(4), 0, dp(10)) })
        val cur = getPreferences(MODE_PRIVATE).getInt(PREF_COLOR, Term.DEFAULT_COLOR)
        val rgb = Term.rgb
        val grid = GridLayout(this).apply { columnCount = 2; useDefaultMargins = false }
        Term.PHOSPHOR.forEachIndexed { i, (name, c) ->
            val on = c == cur && rgb == null
            val sw = TextView(this).apply {
                text = (if (on) "[x] " else "[ ] ") + name
                typeface = Term.ru
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
                gravity = Gravity.CENTER_VERTICAL
                setPadding(dp(12), 0, dp(8), 0)
                setTextColor(if (on) Color.BLACK else c)
                background = android.graphics.drawable.GradientDrawable().apply {
                    setColor(if (on) c else Color.BLACK); setStroke(dp(1), c)
                }
                setOnClickListener { glitch(it); applyColor(c) }
            }
            grid.addView(sw, GridLayout.LayoutParams(GridLayout.spec(i / 2), GridLayout.spec(i % 2, 1f)).apply {
                width = 0; height = dp(50); setMargins(if (i % 2 == 1) dp(5) else 0, dp(5), if (i % 2 == 0) dp(5) else 0, dp(5))
            })
        }
        p.addView(grid, LinearLayout.LayoutParams(-1, -2))
        rgbFrame?.exempt?.add(grid)       // кнопки цветов — в своих настоящих цветах, без перелива

        // «Матрица»: только для зелёного — фон превращается в бегущий код из фильма
        if (cur == Term.MATRIX_GREEN && rgb == null) {
            val mx = mocButton(if (Term.matrix) "[ MATRIX: ВКЛ ]" else "[ MATRIX ]") {
                getPreferences(MODE_PRIVATE).edit().putBoolean(PREF_MATRIX, !Term.matrix).putString(PREF_TAB, TAB_COLOR).commit()
                recreate()
            }.apply { if (Term.matrix) { setTextColor(Color.BLACK); background = Term.boxBg(this@MainActivity, true) } }
            p.addView(mx, LinearLayout.LayoutParams(-1, dp(54)).apply { topMargin = dp(8) })
        }

        // свой цвет: круг цветов, как на референсе — по кругу оттенок, к центру бледнее.
        // Пока ведёте пальцем — меняется образец, при отпускании цвет применяется.
        p.addView(text("> свой цвет", 24f, Term.FG).apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f); setPadding(0, dp(16), 0, dp(6)) })
        val sample = TextView(this).apply {
            text = "образец"; typeface = Term.ru; gravity = Gravity.CENTER
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f); setTextColor(cur)
            background = android.graphics.drawable.GradientDrawable().apply { setColor(Color.BLACK); setStroke(dp(1), cur) }
        }
        val wheel = ColorWheel(this, cur) { c, final ->
            sample.setTextColor(c); (sample.background as android.graphics.drawable.GradientDrawable).setStroke(dp(1), c)
            if (final) applyColor(c)
        }
        p.addView(wheel, LinearLayout.LayoutParams(dp(240), dp(240)).apply { gravity = Gravity.CENTER_HORIZONTAL })
        p.addView(sample, LinearLayout.LayoutParams(dp(160), dp(36)).apply { gravity = Gravity.CENTER_HORIZONTAL; topMargin = dp(8) })
        rgbFrame?.exempt?.addAll(listOf(wheel, sample))

        // RGB-перелив: кнопка раскрывает графу с переливами (как на картинке палитр)
        val prefs = getPreferences(MODE_PRIVATE)
        val list = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            visibility = if (prefs.getBoolean(PREF_RGB_OPEN, false)) View.VISIBLE else View.GONE
        }
        val rgbBtn = mocButton(rgb?.let { "[ RGB: ${it.first} ]" } ?: "[ RGB ]") {
            val open = list.visibility != View.VISIBLE
            list.visibility = if (open) View.VISIBLE else View.GONE
            prefs.edit().putBoolean(PREF_RGB_OPEN, open).apply()
        }.apply { if (rgb != null) { setTextColor(Color.BLACK); background = Term.boxBg(this@MainActivity, true) } }
        p.addView(rgbBtn, LinearLayout.LayoutParams(-1, dp(54)).apply { topMargin = dp(18) })
        p.addView(list, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6) })
        list.addView(rgbRow("выкл — один цвет", null, rgb == null) { applyRgb(null) })
        Term.RGB.forEach { (name, cols) -> list.addView(rgbRow(name, cols, rgb?.first == name) { applyRgb(name) }) }
        return p
    }

    /** Строка графы переливов: полоса-градиент и имя справа; выбранная — в рамке. */
    private fun rgbRow(name: String, cols: IntArray?, on: Boolean, onClick: () -> Unit): View {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(4), dp(3), dp(4), dp(3))
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(Color.BLACK); setStroke(dp(1), if (on) Color.WHITE else Color.BLACK)
            }
            setOnClickListener { glitch(it); onClick() }
        }
        val bar = View(this).apply {
            background = if (cols != null) android.graphics.drawable.GradientDrawable(android.graphics.drawable.GradientDrawable.Orientation.LEFT_RIGHT, cols)
                else android.graphics.drawable.GradientDrawable().apply { setColor(Color.BLACK); setStroke(dp(1), Color.GRAY) }
        }
        row.addView(bar, LinearLayout.LayoutParams(0, dp(24), 1f))
        val label = TextView(this).apply {
            text = (if (on) "[x] " else "") + name
            typeface = if (cols == null) Term.ru else Term.mono
            setTextSize(TypedValue.COMPLEX_UNIT_SP, if (cols == null) 13f else 17f)
            setTextColor(if (on) Color.WHITE else Color.parseColor("#B8B8B8"))
            isSingleLine = true
        }
        row.addView(label, LinearLayout.LayoutParams(dp(150), -2).apply { leftMargin = dp(10) })
        rgbFrame?.exempt?.add(row)
        return row
    }

    private fun applyRgb(name: String?) {
        getPreferences(MODE_PRIVATE).edit().putString(PREF_RGB, name ?: "").putString(PREF_TAB, TAB_COLOR).commit()
        recreate()
    }

    /** Запомнить цвет и пересоздать экран (без заставки — она только при запуске). Один цвет выключает перелив. */
    private fun applyColor(c: Int) {
        getPreferences(MODE_PRIVATE).edit().putInt(PREF_COLOR, c).putString(PREF_RGB, "").putString(PREF_TAB, TAB_COLOR).commit()
        recreate()
    }

    private var rgbFrame: RgbFrame? = null

    /** Фон окна и цвет значков строки состояния — под оттенок «Чертежа» (на светлой бумаге значки тёмные). */
    private fun paintBars() {
        window.setBackgroundDrawable(android.graphics.drawable.ColorDrawable(Term.BG))
        @Suppress("DEPRECATION")
        window.statusBarColor = Term.BG
        val light = Term.blueprint && Term.FG != Color.WHITE
        if (Build.VERSION.SDK_INT >= 30) window.insetsController?.setSystemBarsAppearance(
            if (light) android.view.WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS else 0,
            android.view.WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS)
        else @Suppress("DEPRECATION") {
            val f = window.decorView.systemUiVisibility
            window.decorView.systemUiVisibility = if (light) f or View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR else f and View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR.inv()
        }
    }

    /**
     * Вкладка «Цвет» в «Чертеже»: ползунок светлоты (белый — синий — чёрный).
     * Пока тянешь — сразу меняется фон, при отпускании оттенок запоминается и применяется ко всему экрану.
     */
    private fun buildShadePanel(): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val prefs = getPreferences(MODE_PRIVATE)
        p.addView(text("> оттенок чертежа", 22f, Term.FG).apply { typeface = Term.ru })
        p.addView(text("Светлее — как светокопия: белая бумага и синие линии. Темнее — ночной чертёж. Ниже — цвет чертежа.", 13f, Term.DIM)
            .apply { typeface = Term.ru; setPadding(0, dp(4), 0, dp(14)) })
        val shade = GradientSlider(this, Blueprint.shadeTrack(), Blueprint.shade, 0.5f, Blueprint.withHue(Color.parseColor("#2F6BD8"), Blueprint.hue),
            Color.WHITE to Color.BLACK) { v, final ->
            if (final) { prefs.edit().putFloat(PREF_BP, v).putString(PREF_TAB, TAB_COLOR).commit(); recreate() }
            else Blueprint.setShade(v)       // фон меняется сразу, кнопки — после отпускания
        }
        p.addView(sliderBox(shade, "светлее", "темнее"), LinearLayout.LayoutParams(-1, -2))
        p.addView(text("> цвет чертежа", 22f, Term.FG).apply { typeface = Term.ru; setPadding(0, dp(16), 0, dp(8)) })
        val hue = GradientSlider(this, Blueprint.hueTrack(), Blueprint.hue / 360f, Blueprint.HUE / 360f, Color.parseColor("#2F6BD8")) { v, final ->
            if (final) { prefs.edit().putFloat(PREF_BP_HUE, v * 360f).putString(PREF_TAB, TAB_COLOR).commit(); recreate() }
            else { Blueprint.setShade(Blueprint.shade, v * 360f); shade.setTrack(Blueprint.shadeTrack()) }
        }
        p.addView(sliderBox(hue, "оттенок", ""), LinearLayout.LayoutParams(-1, -2))
        p.addView(mocButton("[по умолчанию — синий]") {
            prefs.edit().putFloat(PREF_BP, 0.5f).putFloat(PREF_BP_HUE, Blueprint.HUE).putString(PREF_TAB, TAB_COLOR).commit()
            recreate()
        }, LinearLayout.LayoutParams(-1, dp(54)).apply { topMargin = dp(12) })
        return p
    }

    /** Плашка с ползунком и подписями под ним (слева и справа). */
    private fun sliderBox(slider: View, left: String, right: String): View {
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; background = Term.boxBg(this@MainActivity); setPadding(dp(12), dp(14), dp(12), dp(8))
        }
        box.addView(slider, LinearLayout.LayoutParams(-1, dp(60)))
        val labels = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        labels.addView(text(left, 13f, Term.DIM).apply { typeface = Term.ru }, LinearLayout.LayoutParams(0, -2, 1f))
        labels.addView(text(right, 13f, Term.DIM).apply { typeface = Term.ru; gravity = Gravity.END }, LinearLayout.LayoutParams(0, -2, 1f))
        box.addView(labels)
        return box
    }

    /** Вкладка «Цвет» в «Призме»: яркость переливов, прозрачность стекла, сдвиг радуги и цвет фона. Применяется при отпускании. */
    private fun buildPrismPanel(): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val prefs = getPreferences(MODE_PRIVATE)
        p.addView(text("стекло и свет", 22f, Term.FG).apply { typeface = Term.mono; setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f) })
        p.addView(text("Яркость переливов, прозрачность стекла, цвета радуги и цвет фона.", 13f, Term.DIM)
            .apply { typeface = Term.ru; setPadding(0, dp(4), 0, dp(8)) })
        val defaults = floatArrayOf(0.5f, 0.5f, 0f, 0f)
        val iris0 = intArrayOf(Color.parseColor("#8B6CFF"), Color.parseColor("#3FE0FF"), Color.parseColor("#62FFB8"),
            Color.parseColor("#FFE66B"), Color.parseColor("#FF8A5C"), Color.parseColor("#FF5FD8"))
        val tracks = listOf(
            intArrayOf(Color.parseColor("#141020")) + Term.IRIS.take(6),
            intArrayOf(Color.parseColor("#202028"), Color.parseColor("#D8D8E0")),
            IntArray(13) { Color.HSVToColor(floatArrayOf(it * 30f % 360f, 0.6f, 1f)) },
            intArrayOf(Color.parseColor("#07060B")) + IntArray(12) { Color.HSVToColor(floatArrayOf(it * 30f + 30f, 0.75f, 0.22f)) })
        val titles = listOf("яркость" to ("тусклее" to "ярче"), "прозрачность" to ("прозрачнее" to "матовее"),
            "цвета" to ("сдвиг радуги" to ""), "цвет фона" to ("чёрный" to "цветной"))
        titles.forEachIndexed { i, (title, lr) ->
            p.addView(text(title, 16f, Term.FG).apply { typeface = Term.ru; setPadding(dp(2), dp(10), 0, dp(6)) })
            val sl = GradientSlider(this, tracks[i], prefs.getFloat(PREF_PR[i], defaults[i]), defaults[i], iris0[i]) { v, final ->
                if (final) { prefs.edit().putFloat(PREF_PR[i], v).putString(PREF_TAB, TAB_COLOR).commit(); recreate() }
            }
            p.addView(sliderBox(sl, lr.first, lr.second), LinearLayout.LayoutParams(-1, -2))
        }
        p.addView(mocButton("[по умолчанию]") {
            val e = prefs.edit(); PREF_PR.forEachIndexed { i, k -> e.putFloat(k, defaults[i]) }
            e.putString(PREF_TAB, TAB_COLOR).commit(); recreate()
        }, LinearLayout.LayoutParams(-1, dp(54)).apply { topMargin = dp(12) })
        return p
    }


    /** Вкладка «Цвет» в «Тепловизоре»: четыре популярные палитры, своего цвета нет. */
    private fun buildHeatPanel(): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        p.addView(text("> палитра", 30f, Term.FG).apply { typeface = Term.ru; setTextSize(TypedValue.COMPLEX_UNIT_SP, 22f) })
        p.addView(text("Палитра тепловизора: фон, кнопки, рамки обнаружения. Выбор применяется сразу.", 13f, Term.DIM)
            .apply { typeface = Term.ru; setPadding(0, dp(4), 0, dp(10)) })
        val grid = GridLayout(this).apply { columnCount = 2; useDefaultMargins = false }
        Heat.PALETTES.forEachIndexed { i, pal ->
            val b = HeatButton(this, pal, pal === Heat.P).apply {
                setOnClickListener {
                    glitch(it)
                    getPreferences(MODE_PRIVATE).edit().putString(PREF_HEAT, pal.id).putString(PREF_TAB, TAB_COLOR).commit()
                    recreate()
                }
            }
            grid.addView(b, GridLayout.LayoutParams(GridLayout.spec(i / 2), GridLayout.spec(i % 2, 1f)).apply {
                width = 0; height = dp(92); setMargins(if (i % 2 == 1) dp(5) else 0, dp(5), if (i % 2 == 0) dp(5) else 0, dp(5))
            })
        }
        p.addView(grid, LinearLayout.LayoutParams(-1, -2))
        return p
    }

    /** В «Призме» и «Чертеже» — шрифт Manrope и кнопки без квадратных скобок терминала. */
    private val clean get() = Term.prism || Term.blueprint
    private fun btnLabel(s: String) = if (clean) s.removePrefix("[").removeSuffix("]") else s

    private fun mocButton(label: String, onClick: (View) -> Unit) = TextView(this).apply {
        text = label
        typeface = Term.mono
        setTextSize(TypedValue.COMPLEX_UNIT_SP, if (clean) 15f else 24f)
        if (clean) { typeface = Term.ru; text = label.removePrefix("[").removeSuffix("]") }
        setTextColor(Term.FG)
        gravity = Gravity.CENTER
        isSingleLine = true
        background = Term.boxBg(this@MainActivity)
        setOnClickListener { glitch(it); it.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY); onClick(it) }
    }

    private fun buildMocPanel(): View {
        val p = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        p.addView(text("⚠ Результат непредсказуем. Рулетка по очереди шлёт ${rouletteSize} разных ИК-команд " +
            "(${ROULETTE_ADDR.size} адресов NEC × 256 команд). Доска может сменить источник или громкость, открыть меню, " +
            "заблокировать экран или кнопки, выключиться — или не отреагировать вовсе. Сначала попробуйте вкладку MocTec: " +
            "там точный код выключения. Если доска заблокировала экран или кнопки, дойдите здесь кнопками ◀ / ▶| " +
            "до кода 04FB 3AC5 (№ 59) и отправьте его ещё раз — это переключатель блокировки.\n\n" +
            "1. Встаньте в 1–3 м и направьте телефон на нижнюю рамку доски.\n" +
            "2. «старт» — коды идут быстро, около 5 в секунду. Как только доска отреагирует — «пауза».\n" +
            "3. Кнопкой «◀» отправляйте последние коды по одному, пока доска снова не отреагирует.\n" +
            "4. «сработало» запомнит код.", 14f, Term.DIM).apply {
            typeface = Term.ru
            // в «Призме» текст лежит на стеклянной плашке — иначе теряется на фоне призмы
            if (Term.prism || Term.thermal || Term.blueprint) { background = Term.boxBg(this@MainActivity); setTextColor(Term.FG); setPadding(dp(14), dp(12), dp(14), dp(12)) }
        })
        // код и счётчик — тоже на стекле в «Призме»
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            if (Term.prism || Term.thermal || Term.blueprint) { background = Term.boxBg(this@MainActivity); setPadding(0, 0, 0, dp(4)) }
        }
        p.addView(box, LinearLayout.LayoutParams(-1, -2).apply { if (Term.prism || Term.thermal || Term.blueprint) topMargin = dp(10) })
        mocCode = text("", if (clean) 34f else 52f, Term.FG).apply {
            gravity = Gravity.CENTER; setShadowLayer(dp(8).toFloat(), 0f, 0f, if (Term.thermal) Heat.GLOW else Term.FG); setPadding(0, dp(14), 0, 0)
        }
        box.addView(mocCode, LinearLayout.LayoutParams(-1, -2))
        mocInfo = text("", 18f, Term.DIM).apply { gravity = Gravity.CENTER }
        box.addView(mocInfo, LinearLayout.LayoutParams(-1, -2))
        mocRecent = text("", 16f, Term.DIM).apply { gravity = Gravity.CENTER; setPadding(0, dp(2), 0, dp(10)) }
        box.addView(mocRecent, LinearLayout.LayoutParams(-1, -2))

        fun row(vararg views: View) = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            views.forEachIndexed { i, v -> addView(v, LinearLayout.LayoutParams(0, dp(58), 1f).apply { if (i > 0) leftMargin = dp(8) }) }
        }
        mocPlay = mocButton("[▶ старт]") { if (mocRun) mocPause() else mocStart() }
        p.addView(row(mocButton("[◀]") { mocStep(-1) }, mocPlay, mocButton("[▶|]") { mocStep(+1) }),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })   // отступ от блока с кодом
        p.addView(row(mocButton("[⟳ ещё раз]") { mocStep(0) }, mocButton("[✓ сработало]") { mocMark() }),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        p.addView(row(mocButton("[с начала]") { mocPause(); mocIdx = 0; mocSent.clear(); mocRender() }),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        mocFound = text("", 18f, Term.FG).apply { typeface = Term.ru; gravity = Gravity.CENTER; setPadding(0, dp(12), 0, 0) }
        p.addView(mocFound, LinearLayout.LayoutParams(-1, -2))
        val prefs = getPreferences(MODE_PRIVATE)
        mocIdx = prefs.getInt("moc_idx", 0).coerceIn(0, rouletteSize - 1)
        prefs.getString("moc_found", null)?.let { mocFound.text = "> найден: $it" }
        mocRender()
        return p
    }

    private fun mocRender() {
        val c = mocCodeOf(mocIdx)
        mocCode.text = "%04X %04X".format(c ushr 16, c and 0xFFFF)
        mocInfo.text = "адрес %04X · команда 0x%02X · %d / %d".format(ROULETTE_ADDR[mocIdx / 256], mocIdx and 0xFF, mocIdx + 1, rouletteSize)
        mocRecent.text = if (mocSent.isEmpty()) "ещё ничего не отправлено"
            else "последние: " + mocSent.joinToString("  ") { "%04X·%02X".format(ROULETTE_ADDR[it / 256], it and 0xFF) }
        getPreferences(MODE_PRIVATE).edit().putInt("moc_idx", mocIdx).apply()
    }

    private fun mocSend(idx: Int, tx: IrTransmitter) {
        tx.transmit(Nec.withGap(Nec.frame(mocCodeOf(idx))))
        ui.post {
            mocSent.addLast(idx); while (mocSent.size > 4) mocSent.removeFirst()
            mocRender()
        }
    }

    private fun mocStart() {
        val tx = current() ?: return say(noTxMessage(), err = true)
        if (mocIdx >= rouletteSize) mocIdx = 0
        mocRun = true
        mocPlay.text = btnLabel("[|| пауза]")
        say("> рулетка: старт с 0x%08X".format(mocCodeOf(mocIdx)))
        bgStart("Рулетка: подбор кода")
        io.execute {
            try {
                val last = rouletteSize - 1
                while (mocRun && mocIdx <= last) {
                    val i = mocIdx
                    mocSend(i, tx)
                    Thread.sleep(110)                 // кадр NEC ~70 мс + пауза: около 5 кодов в секунду
                    if (!mocRun) break
                    if (i < last) mocIdx = i + 1 else { mocRun = false }
                }
            } catch (e: Exception) {
                ui.post { say(e.message ?: "Ошибка передачи", err = true) }
            }
            ui.post {
                mocRun = false
                mocPlay.text = btnLabel("[▶ старт]")
                if (mocIdx >= rouletteSize - 1) say("> рулетка закончена: все $rouletteSize команд отправлены")
                mocRender()
                bgEnd()
            }
        }
    }

    private fun mocPause() {
        mocRun = false
        mocPlay.text = btnLabel("[▶ старт]")
        say("> пауза на коде 0x%08X".format(mocCodeOf(mocIdx)))
    }

    /** Отправить соседний (−1 / +1) или текущий (0) код один раз. */
    private fun mocStep(delta: Int) {
        if (mocRun) mocPause()
        val tx = current() ?: return say(noTxMessage(), err = true)
        mocIdx = (mocIdx + delta).coerceIn(0, rouletteSize - 1)
        mocRender()
        val i = mocIdx
        io.execute { try { mocSend(i, tx) } catch (e: Exception) { ui.post { say(e.message ?: "Ошибка передачи", err = true) } } }
        say("> tx рулетка 0x%08X [sent]".format(mocCodeOf(i)))
    }

    private fun mocMark() {
        if (mocRun) mocPause()
        val code = "0x%08X".format(mocCodeOf(mocIdx))
        getPreferences(MODE_PRIVATE).edit().putString("moc_found", code).apply()
        mocFound.text = "> найден: $code"
        say("код $code сохранён — пришлите его разработчику", ok = true)
    }

    private fun glitch(v: View) {
        v.animate().cancel()
        v.translationX = dp(4).toFloat()
        v.animate().translationX(-dp(3).toFloat()).setDuration(40).withEndAction {
            v.animate().translationX(0f).setDuration(60).start()
        }.start()
    }

    private fun onKeyTouch(v: KeyView, e: MotionEvent, label: String, code: Long): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                v.setDown(true)
                // крысы убегают от пальца
                val at = IntArray(2).also { bg.getLocationOnScreen(it) }
                bg.scare(e.rawX - at[0], e.rawY - at[1])
                v.animate().scaleX(0.97f).scaleY(0.97f).setDuration(60).start()
                v.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                press(label, code)
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                v.setDown(false)
                v.animate().scaleX(1f).scaleY(1f).setDuration(120).start()
                held = 0
                if (e.actionMasked == MotionEvent.ACTION_UP) v.performClick()
            }
        }
        return true
    }

    /**
     * Проверка при запуске: есть ли в телефоне встроенный ИК-порт.
     * Нет порта и нет другого передатчика — объясняем, что делать, и ведём в гид или в «Проверку».
     */
    private fun checkIrPort() {
        if (builtin.available) { say("ir port: найден", ok = true); return }
        val other = usbIr ?: AudioIr.adapterOutput(audio)?.let { audio2 }
        if (other != null) {
            say("ИК-порта нет, есть ${other.title}")
            return
        }
        say("ИК-порт не найден", err = true)
        AlertDialog.Builder(this)
            .setTitle("> ИК-порт не найден")
            .setMessage("В этом телефоне нет встроенного ИК-порта, поэтому krisa не может управлять доской сама.\n\n" +
                "Подключите USB-C ИК-передатчик (на Xiaomi включите OTG) или звуковой ИК-адаптер в разъём наушников, " +
                "затем выберите его кнопкой [tx].")
            .setPositiveButton("OK", null)
            .setNeutralButton("Как подключить") { _, _ -> showHelp("need") }
            .setNegativeButton("Проверка") { _, _ -> diagnostics() }
            .showThemed()
    }

    /** «Как пользоваться»: тот же гид, что в веб-версии, из assets/guide. */
    private fun showHelp(section: String? = null) {
        val d = android.app.Dialog(this, android.R.style.Theme_Black_NoTitleBar_Fullscreen)
        val web = android.webkit.WebView(this).apply {
            setBackgroundColor(Color.BLACK)
            settings.javaScriptEnabled = true
            // Ссылки на сайты и файлы (apk/ipa) открываем в браузере телефона, разделы гида — здесь же.
            webViewClient = object : android.webkit.WebViewClient() {
                override fun shouldOverrideUrlLoading(v: android.webkit.WebView, r: android.webkit.WebResourceRequest): Boolean {
                    val u = r.url
                    if (u.scheme == "http" || u.scheme == "https") { openExternal(u); return true }
                    return false
                }
            }
            setDownloadListener { url, _, _, _, _ -> openExternal(android.net.Uri.parse(url)) }
            loadUrl("file:///android_asset/guide/index.html" + (section?.let { "#$it" } ?: ""))
        }
        d.setContentView(web)
        d.setOnKeyListener { _, code, ev ->
            if (code == android.view.KeyEvent.KEYCODE_BACK && ev.action == android.view.KeyEvent.ACTION_UP && web.canGoBack()) { web.goBack(); true } else false
        }
        d.show()
    }

    private fun openExternal(u: android.net.Uri) {
        try { startActivity(Intent(Intent.ACTION_VIEW, u)) }
        catch (e: android.content.ActivityNotFoundException) { say("Нет браузера, чтобы открыть ссылку", err = true) }
    }

    private fun chooseTheme() {
        val ids = arrayOf("terminal", "prism", "thermal", "blueprint")
        val names = arrayOf("Терминал — чёрно-белый, пиксельный", "Призма — переливающееся стекло", "Тепловизор — кадр тепловизора, 10 палитр",
            "Чертёж — синий blueprint, схема на фоне")
        val cur = ids.indexOf(themeId).coerceAtLeast(0)
        AlertDialog.Builder(this)
            .setTitle("Тема оформления")
            .setSingleChoiceItems(names, cur) { d, which ->
                d.dismiss()
                if (which != cur) {
                    getPreferences(MODE_PRIVATE).edit().putString(PREF_THEME, ids[which]).commit()
                    recreate()   // пересоздать экран в новой теме
                }
            }
            .showThemed()
    }

    private fun chooseMode() {
        val modes = Mode.values()
        val labels = modes.map {
            when (it) {
                Mode.AUTO -> "Авто (USB-C, если подключён)"
                Mode.BUILTIN -> "Встроенный ИК-порт" + if (builtin.available) "" else " — нет"
                Mode.USB -> "USB-C передатчик" + if (usbIr != null) " — подключён" else " — не найден"
                Mode.AUDIO2 -> "Звуковой адаптер, 2 светодиода"
                Mode.AUDIO1 -> "Звуковой адаптер, 1 светодиод"
            }
        }.toTypedArray()
        AlertDialog.Builder(this, android.R.style.Theme_DeviceDefault_Dialog_Alert)
            .setTitle("Чем передавать сигнал")
            .setSingleChoiceItems(labels, mode.ordinal) { d, which ->
                mode = modes[which]
                getPreferences(MODE_PRIVATE).edit().putString(PREF_MODE, mode.name).apply()
                renderMode()
                if (mode == Mode.AUTO || mode == Mode.USB) findUsb(null)
                d.dismiss()
            }
            .setNeutralButton("Проверка") { _, _ -> diagnostics() }
            .setNegativeButton("Тема") { _, _ -> chooseTheme() }
            .showThemed()
    }

    /** Что телефон видит: встроенный ИК-порт, USB-устройства, звуковые выходы. */
    private fun diagnostics() {
        val sb = StringBuilder()
        val ir = getSystemService(CONSUMER_IR_SERVICE) as android.hardware.ConsumerIrManager?
        sb.append("Встроенный ИК-порт: ")
        when {
            ir == null -> sb.append("нет (сервис недоступен)")
            !ir.hasIrEmitter() -> sb.append("нет")
            else -> {
                sb.append("есть")
                runCatching { ir.carrierFrequencies }.getOrNull()?.takeIf { it.isNotEmpty() }?.let { r ->
                    sb.append(", частоты ").append(r.joinToString { "${it.minFrequency / 1000}–${it.maxFrequency / 1000} кГц" })
                }
            }
        }
        sb.append("\n\nUSB-устройства:")
        val devices = usb.deviceList.values.toList()
        if (devices.isEmpty()) sb.append("\n  ничего не подключено.\n  На Xiaomi/Redmi/POCO включите OTG: Настройки → Доп. настройки → OTG (само выключается через 10 мин).")
        devices.forEach { d ->
            sb.append("\n• ").append(d.productName ?: d.deviceName)
            sb.append("\n  %04X:%04X".format(d.vendorId, d.productId))
            sb.append(when {
                UsbIr.supports(d) -> if (d.deviceName == usbIrDevice) " — ИК-передатчик, подключён" else " — ИК-передатчик"
                (0 until d.interfaceCount).any { d.getInterface(it).interfaceClass == android.hardware.usb.UsbConstants.USB_CLASS_AUDIO } ->
                    " — звуковое устройство (режим «Звуковой адаптер»)"
                UsbIr.canTry(d) -> " — неизвестное, можно попробовать"
                else -> ""
            })
        }
        sb.append("\n\nЗвуковой выход для адаптера: ")
        sb.append(AudioIr.adapterOutput(audio)?.let { (it.productName?.toString()?.ifBlank { null } ?: "наушники/USB") } ?: "нет")

        val tryable = devices.filter { !UsbIr.supports(it) && UsbIr.canTry(it) }
        val b = AlertDialog.Builder(this, android.R.style.Theme_DeviceDefault_Dialog_Alert)
            .setTitle("Проверка передатчиков")
            .setMessage(sb.toString())
            .setPositiveButton("OK", null)
        if (tryable.isNotEmpty()) b.setNeutralButton("Попробовать USB") { _, _ ->
            val d = tryable.first()
            mode = Mode.USB
            getPreferences(MODE_PRIVATE).edit().putString(PREF_MODE, mode.name).apply()
            useUsb(d)
        }
        b.showThemed()
    }

    private fun renderMode() {
        val tx = current()
        modeLine.text = when {
            tx != null -> tx.title + if (mode == Mode.AUTO) " · авто" else ""
            else -> noTxMessage()
        }
        modeLine.text = "> " + modeLine.text
        modeLine.setTextColor(if (tx != null) Term.FG else Term.DIM)
        if (tx == null) glitch(modeLine)
    }

    private fun say(msg: String, ok: Boolean = false, err: Boolean = false) {
        status.type(if (err) "!! $msg" else if (ok) "> $msg [ok]" else msg)
        status.setTextColor(if (err || ok) Term.FG else Term.DIM)
        if (err) glitch(status)
    }

    private fun text(s: String, sp: Float, color: Int) = TextView(this).apply {
        text = s
        setTextSize(TypedValue.COMPLEX_UNIT_SP, sp)
        setTextColor(color)
        typeface = Term.mono
    }

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()

    /**
     * Диалоги — в цветах текущей темы: фон, рамка, текст и «кружочки» выбора берутся из выбранного цвета,
     * палитры тепловизора, оттенка чертежа или фона призмы (стили в XML знают только цвета по умолчанию).
     */
    private fun AlertDialog.Builder.showThemed(): AlertDialog = show().also { themeDialog(it) }

    private fun themeDialog(d: AlertDialog) {
        val stroke = if (Term.thermal) Heat.YELLOW else if (Term.blueprint) Term.FG else if (Term.prism) Term.IRIS[0] else Term.LINE
        d.window?.setBackgroundDrawable(android.graphics.drawable.InsetDrawable(GradientDrawable().apply {
            setColor(Term.BG); setStroke(dp(1), stroke)
            if (Term.prism) cornerRadius = dp(18).toFloat()
        }, dp(16)))
        val fg = android.content.res.ColorStateList.valueOf(Term.FG)
        fun recolor(v: View) {
            when (v) {
                is android.widget.CheckedTextView -> { v.setTextColor(Term.FG); v.checkMarkTintList = fg }
                is android.widget.EditText -> { v.setTextColor(Term.FG); v.setHintTextColor(Term.DIM); v.backgroundTintList = fg }
                is android.widget.CompoundButton -> { v.setTextColor(Term.FG); v.buttonTintList = fg }
                is TextView -> v.setTextColor(Term.FG)
                is ViewGroup -> {
                    for (i in 0 until v.childCount) recolor(v.getChildAt(i))
                    // строки списка создаются позже, при показе — красим их по мере появления
                    if (v is android.widget.AbsListView) v.setOnHierarchyChangeListener(object : ViewGroup.OnHierarchyChangeListener {
                        override fun onChildViewAdded(parent: View?, child: View?) { child?.let { recolor(it) } }
                        override fun onChildViewRemoved(parent: View?, child: View?) {}
                    })
                }
            }
        }
        d.window?.decorView?.let { recolor(it) }
        for (b in listOf(AlertDialog.BUTTON_POSITIVE, AlertDialog.BUTTON_NEGATIVE, AlertDialog.BUTTON_NEUTRAL)) d.getButton(b)?.setTextColor(Term.FG)
    }

    @Suppress("DEPRECATION")
    private fun Intent.usbDevice(): UsbDevice? =
        if (Build.VERSION.SDK_INT >= 33) getParcelableExtra(UsbManager.EXTRA_DEVICE, UsbDevice::class.java)
        else getParcelableExtra(UsbManager.EXTRA_DEVICE)

    companion object {
        private const val PREF_MODE = "tx_mode"
        private const val PREF_THEME = "theme"
        private const val PREF_COLOR = "term_color"
        private const val PREF_MATRIX = "matrix"
        private const val PREF_RGB = "rgb"
        private const val PREF_RGB_OPEN = "rgb_open"
        private const val PREF_HEAT = "heat"
        private const val PREF_BP = "bp_shade"
        private const val PREF_BP_HUE = "bp_hue"
        /** Ползунки «Призмы»: яркость, прозрачность, сдвиг радуги, цвет фона. */
        private val PREF_PR = arrayOf("pr_bright", "pr_frost", "pr_hue", "pr_bg")
        private const val PREF_TAB = "tab"
        private const val TAB_IRBIS = "irbis"
        private const val TAB_BOARDS = "boards"
        private const val TAB_AC = "ac"
        private const val TAB_SCRIPTS = "scripts"
        private const val PREF_SCRIPTS = "scripts"
        private const val PREF_SCRIPT_CUR = "script_cur"
        private const val PREF_FOUND = "irbis_found"
        private const val PREF_NOTIF_ASKED = "notif_asked"
        private const val PREF_SCAN_ADDR = "scan_addr"
        private const val PREF_SCAN_CMD = "scan_cmd"
        private const val PREF_SCAN_SKIP = "scan_skip"
        private const val PREF_SCAN_PACE = "scan_pace"
        private const val IRBIS_ADDR = 0x807F
        /** Темп авто-сканера, мс между командами. */
        private val SCAN_PACE = longArrayOf(500, 1000, 2000)
        private const val PREF_MACROS_SEEDED = "macros_seeded"
        private const val PREF_BOARD = "board_brand"
        private const val PREF_AC = "ac_state"
        private const val TAB_MOC = "moc"
        private const val TAB_ROULETTE = "roulette"
        private const val TAB_COLOR = "color"
        private const val TAB_PROJ = "proj"
        private const val TAB_TOUCH = "touch"
        private const val TAB_LIB = "lib"
        private const val LIB_MATCH = 0
        private const val LIB_LIST = 1
        private const val LIB_REMOTE = 2
        private const val PREF_LIB_LAST = "lib_last"
        private const val TAB_SHOW = "show"
        private const val REQ_BT = 38
        private const val FLASH_URL = "https://im-kulibyaka.github.io/vsluh/irbis/flash/"
        private const val SHOW_URL = "https://im-kulibyaka.github.io/vsluh/irbis/show/"
        private const val PAD_URL = "https://im-kulibyaka.github.io/vsluh/irbis/pad/"
        private const val SP_URL = "https://im-kulibyaka.github.io/vsluh/irbis/sp/"
        private const val TOUCH_URL = "https://im-kulibyaka.github.io/vsluh/irbis/touch/"
        private const val REQ_FILE = 73
        private const val SHORT_URL = "https://clck.ru/3XGzyf"   // российский сокращатель (Яндекс) — работает без VPN
        private const val PREF_PROJ = "proj_brand"
        private const val ACTION_PERMISSION = "ru.irbis.remote.USB_PERMISSION"
        private const val ACTION_FLASH_PERM = "ru.irbis.remote.USB_FLASH_PERMISSION"
    }
}

/** Ограничивает ширину контента и центрирует его — на планшете/в альбомной ориентации не растягивается во всю ширину. */
class MaxWidthFrame(c: android.content.Context, private val maxPx: Int) : android.widget.FrameLayout(c) {
    override fun onMeasure(ws: Int, hs: Int) {
        val avail = MeasureSpec.getSize(ws)
        if (maxPx in 1 until avail) {
            super.onMeasure(MeasureSpec.makeMeasureSpec(maxPx, MeasureSpec.EXACTLY), hs)
            setMeasuredDimension(avail, measuredHeight)   // сам во всю ширину, ребёнок (layout_gravity=center) — по центру
        } else super.onMeasure(ws, hs)
    }
}
