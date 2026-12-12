package ru.vsluh.kontrol

import android.content.Context
import android.graphics.Rect
import org.json.JSONObject
import java.io.OutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.SecureRandom

/** Настройки: код связи, сервер, область. */
object Store {
    private const val ABC = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
    private fun p(c: Context) = c.getSharedPreferences("k", Context.MODE_PRIVATE)

    fun newCode(): String {
        val r = SecureRandom()
        val s = (1..8).map { ABC[r.nextInt(ABC.length)] }.joinToString("")
        return s.substring(0, 4) + "-" + s.substring(4)
    }

    fun code(c: Context): String {
        p(c).getString("code", null)?.let { return it }
        return newCode().also { setCode(c, it) }
    }
    fun setCode(c: Context, v: String) = p(c).edit().putString("code", v).apply()

    const val DEFAULT_SERVER = "https://ppng.io"
    fun server(c: Context): String = p(c).getString("pipe", null) ?: DEFAULT_SERVER
    fun setServer(c: Context, v: String) = p(c).edit().putString("pipe", v.trim().trimEnd('/')).apply()

    fun area(c: Context): Rect? {
        val s = p(c).getString("area", null) ?: return null
        val a = s.split(",").map { it.toInt() }
        return Rect(a[0], a[1], a[2], a[3])
    }
    fun setArea(c: Context, r: Rect?) =
        p(c).edit().putString("area", r?.let { "${it.left},${it.top},${it.right},${it.bottom}" }).apply()

    /** Скрытые зоны: прямоугольники экрана, которые Claude не видит и не трогает. */
    fun masks(c: Context): List<Rect> = (p(c).getString("masks", "") ?: "").split(";").filter { it.isNotBlank() }.map {
        val a = it.split(",").map { v -> v.toInt() }; Rect(a[0], a[1], a[2], a[3])
    }
    fun setMasks(c: Context, m: List<Rect>) =
        p(c).edit().putString("masks", m.joinToString(";") { "${it.left},${it.top},${it.right},${it.bottom}" }).apply()

    fun menuPos(c: Context): IntArray = intArrayOf(p(c).getInt("mx", 0), p(c).getInt("my", 300))
    fun setMenuPos(c: Context, x: Int, y: Int) = p(c).edit().putInt("mx", x).putInt("my", y).apply()

    fun command(c: Context) = "/controle " + code(c)
}

/**
 * Связь с Claude через piping-server (HTTP-«труба» между двумя клиентами).
 *  …-c  команды Claude → телефон: телефон ждёт GET-запросом, Claude отправляет POST.
 *  …-v  трансляция телефон → Claude: один бесконечный POST, в нём идут записи
 *       "K <длина meta> <длина jpeg>\n" + meta(JSON) + jpeg (длина jpeg 0 — только событие).
 */
class Relay(
    server: String,
    code: String,
    private val onCmd: (JSONObject) -> Unit,
    private val onState: (Boolean, String) -> Unit,
) {
    private val base = server.trimEnd('/') + "/"
    private val topic = "vsluh-k-" + code.replace("-", "").lowercase()
    @Volatile private var running = true
    @Volatile private var cmdConn: HttpURLConnection? = null
    @Volatile private var upConn: HttpURLConnection? = null

    private val lock = Object()
    private val events = ArrayDeque<JSONObject>()
    private var frame: Pair<JSONObject, ByteArray>? = null

    fun start() {
        Thread({ cmdLoop() }, "relay-cmd").apply { isDaemon = true }.start()
        Thread({ upLoop() }, "relay-up").apply { isDaemon = true }.start()
    }

    fun stop() {
        running = false
        try { cmdConn?.disconnect() } catch (_: Exception) {}
        try { upConn?.disconnect() } catch (_: Exception) {}
        synchronized(lock) { lock.notifyAll() }
    }

    /** Событие для Claude: ответ на команду, сообщение пользователя, состояние. */
    fun send(o: JSONObject) = synchronized(lock) {
        events.addLast(o); while (events.size > 100) events.removeFirst(); lock.notifyAll()
    }

    /** Кадр трансляции: хранится только самый свежий. */
    fun sendFrame(meta: JSONObject, jpeg: ByteArray) = synchronized(lock) { frame = meta to jpeg; lock.notifyAll() }

    private fun cmdLoop() {
        while (running) {
            try {
                val c = URL("$base$topic-c").openConnection() as HttpURLConnection
                cmdConn = c
                c.connectTimeout = 15000
                c.readTimeout = 90000 // нет команд 90 с — переподключаемся
                c.connect()
                onState(true, "на связи, ждём Claude")
                val code = c.responseCode // ждёт, пока Claude не отправит команду
                val body = (if (code in 200..299) c.inputStream else c.errorStream)?.use { it.readBytes() }?.toString(Charsets.UTF_8) ?: ""
                c.disconnect()
                if (code !in 200..299) throw RuntimeException("HTTP $code")
                body.lineSequence().map { it.trim() }.filter { it.startsWith("{") }.forEach {
                    try { onCmd(JSONObject(it)) } catch (_: Exception) {}
                }
                continue
            } catch (e: java.net.SocketTimeoutException) {
                continue
            } catch (e: Exception) {
                if (running) onState(false, "нет связи: " + (e.message ?: e.javaClass.simpleName))
            }
            if (running) try { Thread.sleep(3000) } catch (_: InterruptedException) {}
        }
    }

    private fun upLoop() {
        while (running) {
            try {
                val c = URL("$base$topic-v").openConnection() as HttpURLConnection
                upConn = c
                c.requestMethod = "POST"
                c.doOutput = true
                c.connectTimeout = 15000
                c.setRequestProperty("Content-Type", "application/octet-stream")
                c.setChunkedStreamingMode(32768)
                val out = c.outputStream
                write(out, JSONObject().put("t", "hi"), null)
                while (running) {
                    var evs: List<JSONObject>
                    var fr: Pair<JSONObject, ByteArray>?
                    synchronized(lock) {
                        if (events.isEmpty() && frame == null) lock.wait(5000)
                        evs = events.toList(); events.clear()
                        fr = frame; frame = null
                    }
                    if (evs.isEmpty() && fr == null) write(out, JSONObject().put("t", "ka"), null) // поддержание связи
                    evs.forEach { write(out, it, null) }
                    fr?.let { write(out, it.first, it.second) }
                }
            } catch (_: Exception) {
            }
            try { upConn?.disconnect() } catch (_: Exception) {}
            if (running) try { Thread.sleep(1500) } catch (_: InterruptedException) {}
        }
    }

    private fun write(out: OutputStream, meta: JSONObject, jpeg: ByteArray?) {
        meta.put("ts", System.currentTimeMillis())
        val m = meta.toString().toByteArray(Charsets.UTF_8)
        out.write("K ${m.size} ${jpeg?.size ?: 0}\n".toByteArray())
        out.write(m)
        jpeg?.let { out.write(it) }
        out.flush()
    }
}
