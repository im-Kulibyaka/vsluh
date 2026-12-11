package ru.irbis.remote

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanFilter
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelUuid
import android.os.SystemClock
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import java.util.UUID
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Донгл krisa37 HID (ESP32-S3 в USB доски = клавиатура и мышь): связь по Bluetooth LE.
 * Протокол — в firmware/krisa37-hid/krisa37-hid.ino. Операции GATT идут строго по одной (очередь).
 */
@SuppressLint("MissingPermission")   // разрешения запрашивает MainActivity до connect()
class HidLink(private val c: Context, private val token: ByteArray, private val onState: (State, String?) -> Unit) {
    enum class State { OFF, SCANNING, CONNECTING, READY, USB_OFF, DENIED }

    companion object {
        val SERVICE: UUID = UUID.fromString("6b7e0001-3a1f-4c7e-9d2a-6b72697361a0")
        val RX: UUID = UUID.fromString("6b7e0002-3a1f-4c7e-9d2a-6b72697361a0")
        val INFO: UUID = UUID.fromString("6b7e0003-3a1f-4c7e-9d2a-6b72697361a0")
        val CCCD: UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")
        const val CTRL = 0x01; const val SHIFT = 0x02; const val ALT = 0x04; const val WIN = 0x08

        /** Разрезать текст на куски ≤ [max] байт UTF-8, не разрывая символы. */
        fun chunks(text: String, max: Int = 18): List<ByteArray> {
            val out = ArrayList<ByteArray>(); val cur = java.io.ByteArrayOutputStream()
            var i = 0
            while (i < text.length) {
                val cp = text.codePointAt(i); val b = String(Character.toChars(cp)).toByteArray(Charsets.UTF_8)
                if (cur.size() + b.size > max) { out += cur.toByteArray(); cur.reset() }
                cur.write(b); i += Character.charCount(cp)
            }
            if (cur.size() > 0) out += cur.toByteArray()
            return out
        }
    }

    private val ui = Handler(Looper.getMainLooper())
    private val bt = (c.getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager).adapter
    private var gatt: BluetoothGatt? = null
    private var rx: BluetoothGattCharacteristic? = null
    private var scanning = false
    var state = State.OFF; private set
    /** Адрес донгла: найденный последним — к нему подключаемся сразу, без поиска. */
    var address: String? = null

    val bluetoothOn get() = bt?.isEnabled == true

    private fun set(s: State, msg: String? = null) { state = s; ui.post { onState(s, msg) } }

    /** Подключаемся к запомненному донглу: не ответит — забываем и ищем заново (например, плату поменяли). */
    private var fromSaved = false
    /** Запомненный донгл не ответил и забыт — MainActivity стирает его из настроек. */
    var onForget: (() -> Unit)? = null
    /** Рядом несколько донглов — выбрать (адрес → подпись); null — подключиться к первому. */
    var onChoose: ((List<Pair<BluetoothDevice, String>>) -> Unit)? = null

    fun connect() {
        if (bt == null) return set(State.OFF, "в телефоне нет Bluetooth")
        if (!bt.isEnabled) return set(State.OFF, "включите Bluetooth")
        disconnect(quiet = true)
        val a = address
        if (a != null) { fromSaved = true; open(bt.getRemoteDevice(a)) } else { fromSaved = false; scan() }
    }

    /** Забыть запомненный донгл (следующее «подключить» — поиск). */
    fun forget() { address = null; fromSaved = false; onForget?.invoke() }

    private val found = LinkedHashMap<String, Pair<BluetoothDevice, Int>>()

    private val scanCb = object : ScanCallback() {
        override fun onScanResult(type: Int, r: ScanResult) {
            if (!scanning) return
            val first = found.isEmpty()
            found[r.device.address] = r.device to r.rssi
            if (first) ui.postDelayed(pick, 2500)          // ещё 2,5 с ждём — вдруг рядом несколько донглов
        }
        override fun onScanFailed(code: Int) { scanning = false; set(State.OFF, "поиск не удался ($code)") }
    }

    private val pick = Runnable {
        if (!scanning) return@Runnable
        stopScan()
        val list = found.values.sortedByDescending { it.second }
        if (list.size > 1 && onChoose != null) {
            set(State.OFF)
            onChoose?.invoke(list.map { (d, rssi) -> d to "krisa37 HID · ${d.address.takeLast(5)} · сигнал $rssi dBm" })
        } else list.firstOrNull()?.first?.let { choose(it) }
    }

    /** Подключиться к выбранному донглу и запомнить его. */
    fun choose(d: BluetoothDevice) { fromSaved = false; address = d.address; open(d) }

    private val scanTimeout = Runnable { if (scanning && found.isEmpty()) { stopScan(); set(State.OFF, "донгл не найден — он прошит и подключён к питанию?") } }

    private fun scan() {
        val sc = bt.bluetoothLeScanner ?: return set(State.OFF, "включите Bluetooth")
        found.clear(); ui.removeCallbacks(pick); ui.removeCallbacks(scanTimeout)
        scanning = true; set(State.SCANNING)
        sc.startScan(listOf(ScanFilter.Builder().setServiceUuid(ParcelUuid(SERVICE)).build()),
            ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build(), scanCb)
        ui.postDelayed(scanTimeout, 12000)
    }

    /** Подключение не удалось: запомненный донгл — забыть и искать; найденный — сообщить. */
    private fun failed(msg: String) {
        ui.removeCallbacks(connectTimeout)
        gatt?.let { runCatching { it.disconnect(); it.close() } }
        gatt = null; rx = null; ops.clear(); busy = false
        if (fromSaved) { forget(); scan() } else set(State.OFF, msg)
    }

    private val connectTimeout = Runnable { if (state == State.CONNECTING) failed("донгл не отвечает — нажмите на нём RST и попробуйте ещё раз") }

    private fun stopScan() { if (scanning) { scanning = false; runCatching { bt.bluetoothLeScanner?.stopScan(scanCb) } } }

    private fun open(d: BluetoothDevice) {
        set(State.CONNECTING)
        ui.removeCallbacks(connectTimeout); ui.postDelayed(connectTimeout, 8000)
        gatt = if (Build.VERSION.SDK_INT >= 23) d.connectGatt(c, false, cb, BluetoothDevice.TRANSPORT_LE) else d.connectGatt(c, false, cb)
    }

    fun disconnect(quiet: Boolean = false) {
        stopScan()
        ui.removeCallbacks(connectTimeout); ui.removeCallbacks(pick); ui.removeCallbacks(scanTimeout)
        ops.clear(); busy = false
        gatt?.let { runCatching { it.disconnect(); it.close() } }
        gatt = null; rx = null
        if (!quiet) set(State.OFF)
    }

    /* ---------- очередь операций GATT ---------- */

    private val ops = ArrayDeque<() -> Boolean>()
    @Volatile private var busy = false

    private fun enqueue(op: () -> Boolean) { synchronized(ops) { ops.addLast(op) }; ui.post { pump() } }

    private fun pump() {
        if (busy) return
        while (true) {
            val op = synchronized(ops) { ops.removeFirstOrNull() } ?: return
            if (op()) { busy = true; ui.postDelayed(watchdog, 1500); return }
        }
    }

    /** Если ответ на операцию потерялся — не встаём навсегда. */
    private val watchdog = Runnable { busy = false; pump() }
    private fun done() { ui.removeCallbacks(watchdog); busy = false; ui.post { pump() } }

    @Suppress("DEPRECATION")
    private fun write(ch: BluetoothGattCharacteristic, v: ByteArray, withResponse: Boolean): Boolean {
        val g = gatt ?: return false
        val type = if (withResponse) BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT else BluetoothGattCharacteristic.WRITE_TYPE_NO_RESPONSE
        return if (Build.VERSION.SDK_INT >= 33) g.writeCharacteristic(ch, v, type) == android.bluetooth.BluetoothStatusCodes.SUCCESS
        else { ch.writeType = type; ch.value = v; g.writeCharacteristic(ch) }
    }

    /** Отправить пакет донглу (если подключены и привязаны). */
    fun send(p: ByteArray, withResponse: Boolean = false): Boolean {
        val ch = rx ?: return false
        if (state != State.READY && state != State.USB_OFF && p[0] != 0x10.toByte()) return false
        enqueue { write(ch, p, withResponse) }
        return true
    }

    /* ---------- колбэки ---------- */

    private val cb = object : BluetoothGattCallback() {
        override fun onConnectionStateChange(g: BluetoothGatt, status: Int, newState: Int) {
            if (newState == BluetoothProfile.STATE_CONNECTED) ui.post { g.discoverServices() }
            else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                ui.post {
                    if (gatt === g) {
                        if (otaOn) finishOta(otaSent >= otaTotal)   // плата перезагрузилась после прошивки — это успех
                        if (state == State.CONNECTING) failed("не удалось подключиться (код $status)")
                        else { runCatching { g.close() }; gatt = null; rx = null; ops.clear(); busy = false; set(State.OFF, if (status != 0) "связь потеряна" else null) }
                    }
                }
            }
        }

        @Suppress("DEPRECATION")
        override fun onServicesDiscovered(g: BluetoothGatt, status: Int) {
            val s = g.getService(SERVICE) ?: return ui.post { disconnect(); set(State.OFF, "это не донгл krisa37 HID") }.let { }
            runCatching { g.requestMtu(247) }        // крупнее пакеты — для прошивки по воздуху
            rx = s.getCharacteristic(RX)
            val info = s.getCharacteristic(INFO)
            if (info != null) {
                g.setCharacteristicNotification(info, true)
                info.getDescriptor(CCCD)?.let { d ->
                    enqueue {
                        if (Build.VERSION.SDK_INT >= 33) g.writeDescriptor(d, BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE) == android.bluetooth.BluetoothStatusCodes.SUCCESS
                        else { d.value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE; g.writeDescriptor(d) }
                    }
                }
            }
            send(byteArrayOf(0x10) + token, withResponse = true)                      // привязка
            if (info != null) enqueue { g.readCharacteristic(info) }
        }

        override fun onCharacteristicWrite(g: BluetoothGatt, ch: BluetoothGattCharacteristic, status: Int) = done()
        override fun onDescriptorWrite(g: BluetoothGatt, d: BluetoothGattDescriptor, status: Int) = done()
        override fun onMtuChanged(g: BluetoothGatt, m: Int, status: Int) { if (status == BluetoothGatt.GATT_SUCCESS) mtu = m }

        @Deprecated("Deprecated in Java")
        @Suppress("DEPRECATION")
        override fun onCharacteristicRead(g: BluetoothGatt, ch: BluetoothGattCharacteristic, status: Int) { info(ch.value); done() }
        override fun onCharacteristicRead(g: BluetoothGatt, ch: BluetoothGattCharacteristic, value: ByteArray, status: Int) { info(value); done() }

        @Deprecated("Deprecated in Java")
        @Suppress("DEPRECATION")
        override fun onCharacteristicChanged(g: BluetoothGatt, ch: BluetoothGattCharacteristic) { info(ch.value) }
        override fun onCharacteristicChanged(g: BluetoothGatt, ch: BluetoothGattCharacteristic, value: ByteArray) { info(value) }
    }

    /** Светодиод донгла: true — один синий (C3), false — цветной (S3), null — прошивка старая или ещё не ответила. */
    var ledMono: Boolean? = null; private set
    /** Wi-Fi на донгле (прошивка «сеть»): «off» / «ap» / «sta» / «» (старая прошивка), и IP, если есть. */
    var wifiMode: String = ""; private set
    var wifiIp: String = ""; private set
    /** Имя mDNS (krisa37.local), если прошивка его сообщает — удобнее, чем IP. */
    var wifiHost: String = ""; private set
    /** Вызывается после разбора INFO — чтобы обновить статус Wi-Fi и т.п. в интерфейсе. */
    var onInfoExtra: (() -> Unit)? = null
    /** На плате сохранён скрипт автозапуска. */
    var hasScript = false; private set

    /** Донгл на ESP32-C3: к доске он подключается по Bluetooth, а не по USB (прошивка-скетч BLE-HID). */
    var c3 = false; private set
    /** Реальный чип платы по INFO: true — ESP32-C3, false — ESP32-S3. Для выбора образа OTA. */
    var chipC3 = false; private set
    /** Согласованный MTU (по умолчанию 23). Нужен ≥247 для быстрой прошивки по воздуху. */
    @Volatile private var mtu = 23

    /** «krisa37-hid 1.0 usb=1 auth=ok» (у ESP32-C3 — «krisa37-hid-c3 …», usb=1 — доска подключена по Bluetooth) */
    private fun info(v: ByteArray?) {
        val s = v?.toString(Charsets.UTF_8) ?: return
        c3 = "hid-c3" in s
        chipC3 = "chip=c3" in s
        ui.removeCallbacks(connectTimeout)
        if ("led=mono" in s) ledMono = true else if ("led=rgb" in s) ledMono = false
        if ("scr=1" in s) hasScript = true else if ("scr=0" in s) hasScript = false
        if ("ota=ok" in s) finishOta(true) else if ("ota=err" in s) finishOta(false)
        wifiMode = Regex("wifi=(\\S+)").find(s)?.groupValues?.get(1) ?: ""
        wifiIp = Regex("\\bip=(\\S+)").find(s)?.groupValues?.get(1)?.takeIf { it != "…" } ?: ""
        wifiHost = Regex("host=(\\S+)").find(s)?.groupValues?.get(1) ?: ""
        onInfoExtra?.invoke()
        set(when {
            "auth=denied" in s -> State.DENIED
            "auth=ok" in s && "usb=0" in s -> State.USB_OFF
            "auth=ok" in s -> State.READY
            else -> State.CONNECTING
        })
    }

    /* ---------- команды ---------- */

    private var mx = 0f; private var my = 0f; private var wheel = 0f
    private var lastMove = 0L

    /** Сдвиг курсора: копим и шлём не чаще раза в 15 мс, большие сдвиги — несколькими пакетами. */
    fun move(dx: Float, dy: Float) { mx += dx; my += dy; flushSoon() }
    fun scroll(steps: Float) { wheel += steps; flushSoon() }

    private val flusher = Runnable { flush() }
    private fun flushSoon() {
        val wait = 15 - (SystemClock.uptimeMillis() - lastMove)
        ui.removeCallbacks(flusher)
        if (wait <= 0) flush() else ui.postDelayed(flusher, wait)
    }

    private fun flush() {
        lastMove = SystemClock.uptimeMillis()
        var x = mx.toInt(); var y = my.toInt(); var w = wheel.toInt()
        mx -= x; my -= y; wheel -= w
        while (x != 0 || y != 0 || w != 0) {
            val sx = x.coerceIn(-127, 127); val sy = y.coerceIn(-127, 127); val sw = w.coerceIn(-127, 127)
            send(byteArrayOf(0x01, sx.toByte(), sy.toByte(), sw.toByte(), 0))
            x -= sx; y -= sy; w -= sw
        }
    }

    fun click(mask: Int, count: Int = 1) = send(byteArrayOf(0x03, mask.toByte(), count.toByte()))
    fun buttons(mask: Int) = send(byteArrayOf(0x02, mask.toByte()))
    fun key(mods: Int, code: Int) = send(byteArrayOf(0x04, mods.toByte(), code.toByte()))
    /** Зажать (держится до [keyUp]); code 0 — только модификаторы. Нужна прошивка 1.2 (C3 — 1.1). */
    fun keyDown(mods: Int, code: Int) = send(byteArrayOf(0x05, mods.toByte(), code.toByte()))
    fun keyUp(mods: Int, code: Int) = send(byteArrayOf(0x06, mods.toByte(), code.toByte()))
    /** Светодиод: mode 0 авто, 1 цвет, 2 дыхание, 3 радуга, 4 выкл. Нужна прошивка 1.3 (C3 — 1.2). */
    fun led(mode: Int, r: Int, g: Int, b: Int, bright: Int) =
        send(byteArrayOf(0x08, mode.toByte(), r.toByte(), g.toByte(), b.toByte(), bright.toByte()))

    /** Отпустить всё зажатое (клавиши и кнопки мыши). */
    fun releaseAll() = send(byteArrayOf(0x06))

    /** Записать скрипт на плату: начать → куски ≤18 байт → сохранить (auto — автозапуск). Прошивка 1.5 (C3 1.3). */
    fun uploadScript(bytecode: ByteArray, auto: Boolean) {
        send(byteArrayOf(0x20))
        var i = 0
        while (i < bytecode.size) {
            val end = minOf(i + 18, bytecode.size)
            send(byteArrayOf(0x21) + bytecode.copyOfRange(i, end)); i = end
        }
        send(byteArrayOf(0x22, if (auto) 1 else 0))
    }
    /** Медиа-клавиша ТВ/телефона (16-бит Consumer usage). Прошивка 1.6 (C3 1.4). */
    fun consumer(usage: Int) = send(byteArrayOf(0x09, (usage and 0xFF).toByte(), ((usage shr 8) and 0xFF).toByte()))
    fun runStored() = send(byteArrayOf(0x23))
    fun clearScript() = send(byteArrayOf(0x24))

    /** Wi-Fi на донгле (прошивка «сеть», 1.9): mode 0 выкл, 1 своя точка (AP), 2 домашняя сеть (STA).
     *  Для STA — имя и пароль сети; для AP имя/пароль можно оставить пустыми (возьмёт свои). */
    fun wifi(mode: Int, ssid: String = "", pass: String = ""): Boolean {
        val s = ssid.toByteArray(Charsets.UTF_8); val p = pass.toByteArray(Charsets.UTF_8)
        val out = ArrayList<Byte>()
        out.add(0x40); out.add((mode and 0xFF).toByte())
        out.add((s.size and 0xFF).toByte()); s.forEach { out.add(it) }
        out.add((p.size and 0xFF).toByte()); p.forEach { out.add(it) }
        return send(out.toByteArray())
    }

    /** Сменить данные опознавания платы (прошивка 2.0): как её видит компьютер по USB и телефон по Bluetooth.
     *  Пустые строки и vid/pid=0 — заводские значения. Применяется после авто-перезагрузки платы. */
    fun identity(product: String, manufacturer: String, serial: String, bleName: String, vid: Int, pid: Int): Boolean {
        val out = ArrayList<Byte>()
        out.add(0x41)
        out.add((vid and 0xFF).toByte()); out.add(((vid shr 8) and 0xFF).toByte())
        out.add((pid and 0xFF).toByte()); out.add(((pid shr 8) and 0xFF).toByte())
        for (str in listOf(product, manufacturer, serial, bleName)) {
            val b = str.toByteArray(Charsets.UTF_8)
            out.add((b.size and 0xFF).toByte()); b.forEach { out.add(it) }
        }
        return send(out.toByteArray())
    }
    fun identityReset(): Boolean = identity("", "", "", "", 0, 0)

    /* ---------- игровой пульт (0x0A) ---------- */
    private var pBtn = 0; private var pHat = 0
    private var pLx = 0; private var pLy = 0; private var pRx = 0; private var pRy = 0
    private var padLast = 0L
    private val padFlusher = Runnable { padSend() }

    /** Игровой пульт: 16 кнопок (маска), стики −127..127, hat 0 центр/1 вверх…8 влево-вверх. Прошивка 1.7 (C3 1.5).
     *  Нажатия кнопок и hat шлём сразу, движение стиков — не чаще раза в 25 мс (чтобы не забить канал). */
    fun gamepad(buttons: Int, lx: Int, ly: Int, rx: Int, ry: Int, hat: Int) {
        val now = buttons != pBtn || hat != pHat
        pBtn = buttons; pHat = hat; pLx = lx; pLy = ly; pRx = rx; pRy = ry
        ui.removeCallbacks(padFlusher)
        if (now) padSend()
        else {
            val wait = 25 - (SystemClock.uptimeMillis() - padLast)
            if (wait <= 0) padSend() else ui.postDelayed(padFlusher, wait)
        }
    }
    private fun padSend() {
        padLast = SystemClock.uptimeMillis()
        send(byteArrayOf(0x0A, (pBtn and 0xFF).toByte(), ((pBtn shr 8) and 0xFF).toByte(),
            pLx.coerceIn(-127, 127).toByte(), pLy.coerceIn(-127, 127).toByte(),
            pRx.coerceIn(-127, 127).toByte(), pRy.coerceIn(-127, 127).toByte(), (pHat and 0xFF).toByte()))
    }
    /** Вернуть пульт в нейтраль (всё отпущено). */
    fun gamepadNeutral() { ui.removeCallbacks(padFlusher); pBtn = 0; pHat = 0; pLx = 0; pLy = 0; pRx = 0; pRy = 0; padSend() }
    fun text(t: String): Boolean { var ok = true; chunks(t).forEach { ok = send(byteArrayOf(0x07) + it) && ok }; return ok }

    /* ---------- прошивка по воздуху (OTA, пакеты 0x30..0x33) ---------- */

    @Volatile var otaOn = false; private set
    private var otaProg: ((Int, Int) -> Unit)? = null
    private var otaDone: ((Boolean) -> Unit)? = null
    private var otaTotal = 0
    @Volatile private var otaSent = 0

    private val otaTimeout = Runnable { if (otaOn) finishOta(false) }

    /** Залить образ прошивки (app-раздел) на плату по Bluetooth. onProgress(отправлено, всего), onDone(успех). */
    fun otaFlash(image: ByteArray, onProgress: (Int, Int) -> Unit, onDone: (Boolean) -> Unit) {
        if (rx == null || (state != State.READY && state != State.USB_OFF) || otaOn) { onDone(false); return }
        otaOn = true; otaProg = onProgress; otaDone = onDone; otaTotal = image.size; otaSent = 0
        val sz = image.size
        send(byteArrayOf(0x30, (sz and 0xFF).toByte(), ((sz shr 8) and 0xFF).toByte(),
            ((sz shr 16) and 0xFF).toByte(), ((sz shr 24) and 0xFF).toByte()), withResponse = true)
        val chunkMax = (mtu - 4).coerceIn(18, 240)
        var i = 0
        while (i < image.size) {
            val end = minOf(i + chunkMax, image.size)
            val pkt = ByteArray(end - i + 1); pkt[0] = 0x31
            System.arraycopy(image, i, pkt, 1, end - i)
            val n = end - i
            val ch = rx ?: break
            enqueue {
                val ok = write(ch, pkt, true)
                if (ok) { otaSent += n; ui.post { if (otaOn) otaProg?.invoke(otaSent, otaTotal) } }
                ok
            }
            i = end
        }
        send(byteArrayOf(0x32), withResponse = true)
        ui.removeCallbacks(otaTimeout); ui.postDelayed(otaTimeout, 180000)
    }

    private fun finishOta(ok: Boolean) {
        if (!otaOn) return
        otaOn = false; ui.removeCallbacks(otaTimeout)
        synchronized(ops) { ops.clear() }
        val cb = otaDone; otaDone = null; otaProg = null
        ui.post { cb?.invoke(ok) }
    }

    /** Прервать прошивку (например, пользователь отменил). */
    fun otaCancel() { if (otaOn) { runCatching { send(byteArrayOf(0x33)) }; finishOta(false) } }
}

/**
 * Поле-тачпад: один палец — курсор, касание — клик, два пальца — правый клик и прокрутка,
 * долгое нажатие и движение — перетаскивание.
 */
class TouchpadView(c: Context, private val sens: () -> Float, private val link: () -> HidLink?, private val drawMode: () -> Boolean = { false }, private val strong: Boolean = false) : View(c) {
    private val d = c.resources.displayMetrics.density
    private val frame = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = d }
    private val dot = Paint(Paint.ANTI_ALIAS_FLAG)
    private val fill = Paint()
    private val box = RectF()
    private val slop = 8 * d

    private var lastX = 0f; private var lastY = 0f; private var lastT = 0L
    private var downX = 0f; private var downY = 0f; private var downT = 0L
    private var maxPointers = 1; private var moved = false; private var dragging = false
    private var drawing = false
    private var scrollY = 0f

    private val longPress = Runnable {
        if (!moved && maxPointers == 1) { dragging = true; link()?.buttons(1); performHapticFeedback(HapticFeedbackConstants.LONG_PRESS); invalidate() }
    }

    override fun onDraw(cv: Canvas) {
        val sw = if (strong) 2f * d else d
        frame.strokeWidth = sw
        box.set(sw, sw, width - sw, height - sw)
        // на весь экран поле должно быть видно на фоне: заметная заливка и более яркая сетка-«текстура»
        fill.color = if (dragging || drawing) Term.FG else if (strong) Term.FAINT else Term.BG
        fill.alpha = if (dragging || drawing) 60 else if (strong) 255 else 150
        cv.drawRoundRect(box, 12 * d, 12 * d, fill)
        dot.color = Term.DIM; dot.alpha = if (strong) 150 else 110
        val step = (if (strong) 26 else 22) * d
        val r = (if (strong) 1.7f else 1.3f) * d
        var y = step / 2
        while (y < height) { var x = step / 2; while (x < width) { cv.drawCircle(x, y, r, dot); x += step }; y += step }
        frame.color = if (dragging || drawing) Term.FG else if (strong) Term.FG else Term.LINE
        cv.drawRoundRect(box, 12 * d, 12 * d, frame)
    }

    override fun onTouchEvent(e: MotionEvent): Boolean {
        parent?.requestDisallowInterceptTouchEvent(true)
        val l = link()
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                downX = e.x; downY = e.y; downT = e.eventTime; lastX = e.x; lastY = e.y; lastT = e.eventTime
                maxPointers = 1; moved = false; dragging = false; drawing = false; scrollY = 0f
                if (drawMode()) { drawing = true; l?.buttons(1); performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY); invalidate() }
                else postDelayed(longPress, 500)
            }
            MotionEvent.ACTION_POINTER_DOWN -> {
                maxPointers = maxOf(maxPointers, e.pointerCount); removeCallbacks(longPress)
                lastY = avgY(e)
            }
            MotionEvent.ACTION_MOVE -> {
                if (drawing) {
                    // рисование: ведём курсор с зажатой левой кнопкой сразу, без порога
                    val dx = e.x - lastX; val dy = e.y - lastY; val dt = maxOf(1L, e.eventTime - lastT)
                    val speed = hypot(dx, dy) / d / dt
                    val k = sens() * (0.8f + min(speed * 1.6f, 2.4f)) / d * 1.6f
                    l?.move(dx * k, dy * k)
                    lastX = e.x; lastY = e.y; lastT = e.eventTime
                    return true
                }
                if (e.pointerCount >= 2) {
                    val y = avgY(e); scrollY += y - lastY; lastY = y
                    if (abs(scrollY) > 2 * slop) moved = true
                    val step = 14 * d
                    if (abs(scrollY) >= step) { val n = (scrollY / step).toInt(); l?.scroll(-n.toFloat()); scrollY -= n * step }
                    return true
                }
                val dx = e.x - lastX; val dy = e.y - lastY; val dt = maxOf(1L, e.eventTime - lastT)
                if (!moved && hypot(e.x - downX, e.y - downY) > slop) { moved = true; if (!dragging) removeCallbacks(longPress) }
                if (moved) {
                    val speed = hypot(dx, dy) / d / dt                 // dp за мс
                    val k = sens() * (0.8f + min(speed * 1.6f, 2.4f)) / d * 1.6f
                    l?.move(dx * k, dy * k)
                }
                lastX = e.x; lastY = e.y; lastT = e.eventTime
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                removeCallbacks(longPress)
                if (drawing) { l?.buttons(0); drawing = false; invalidate() }
                else if (dragging) { l?.buttons(0); dragging = false; invalidate() }
                else if (e.actionMasked == MotionEvent.ACTION_UP && !moved && e.eventTime - downT < 300) {
                    l?.click(if (maxPointers >= 2) 2 else 1)
                    performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                }
            }
        }
        return true
    }

    private fun avgY(e: MotionEvent): Float { var s = 0f; for (i in 0 until e.pointerCount) s += e.getY(i); return s / e.pointerCount }

    override fun onMeasure(w: Int, h: Int) {
        val width = MeasureSpec.getSize(w)
        // в панели высота по ширине (0.62), на весь экран (точный размер от веса) — занимаем всё
        val height = if (MeasureSpec.getMode(h) == MeasureSpec.EXACTLY) MeasureSpec.getSize(h) else (width * 0.62f).roundToInt()
        setMeasuredDimension(width, height)
    }
}
