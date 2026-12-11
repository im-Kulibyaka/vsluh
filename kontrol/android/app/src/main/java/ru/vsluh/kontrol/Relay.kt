package ru.vsluh.kontrol

import android.content.Context
import android.graphics.Rect
import android.util.Base64
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.security.SecureRandom
import java.util.concurrent.Executors
import java.util.zip.Deflater

/** Настройки: код связи, сервер, область, отмеченные кнопки. */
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

    fun server(c: Context): String = p(c).getString("server", null) ?: "https://ntfy.sh"
    fun setServer(c: Context, v: String) = p(c).edit().putString("server", v.trim().trimEnd('/')).apply()

    fun area(c: Context): Rect? {
        val s = p(c).getString("area", null) ?: return null
        val a = s.split(",").map { it.toInt() }
        return Rect(a[0], a[1], a[2], a[3])
    }
    fun setArea(c: Context, r: Rect?) =
        p(c).edit().putString("area", r?.let { "${it.left},${it.top},${it.right},${it.bottom}" }).apply()

    /** Отмеченные пользователем кнопки: точки в координатах экрана. */
    fun markers(c: Context): MutableList<IntArray> {
        val s = p(c).getString("markers", null) ?: return mutableListOf()
        val a = JSONArray(s)
        return (0 until a.length()).map { val o = a.getJSONArray(it); intArrayOf(o.getInt(0), o.getInt(1)) }.toMutableList()
    }
    fun setMarkers(c: Context, m: List<IntArray>) {
        val a = JSONArray(); m.forEach { a.put(JSONArray().put(it[0]).put(it[1])) }
        p(c).edit().putString("markers", a.toString()).apply()
    }

    fun menuPos(c: Context): IntArray = intArrayOf(p(c).getInt("mx", 0), p(c).getInt("my", 300))
    fun setMenuPos(c: Context, x: Int, y: Int) = p(c).edit().putInt("mx", x).putInt("my", y).apply()

    fun command(c: Context) = "/controle " + code(c)
}

/**
 * Связь с Claude через ntfy (простой HTTP pub/sub).
 * Тема "…-c": команды от Claude к телефону. Тема "…-u": ответы и снимки от телефона.
 */
class Relay(
    server: String,
    code: String,
    private val onCmd: (JSONObject) -> Unit,
    private val onState: (Boolean, String) -> Unit,
) {
    private val base = server.trimEnd('/') + "/"
    private val topic = "vsluh-k-" + code.replace("-", "").lowercase()
    private val cmdTopic = "$topic-c"
    private val upTopic = "$topic-u"
    @Volatile private var running = true
    @Volatile private var conn: HttpURLConnection? = null
    private var since = (System.currentTimeMillis() / 1000).toString()
    private val pub = Executors.newSingleThreadExecutor()

    fun start() {
        Thread({ loop() }, "relay").apply { isDaemon = true }.start()
    }

    fun stop() {
        running = false
        try { conn?.disconnect() } catch (_: Exception) {}
        pub.shutdown()
    }

    private fun loop() {
        while (running) {
            try {
                val c = URL("$base$cmdTopic/json?since=$since").openConnection() as HttpURLConnection
                conn = c
                c.connectTimeout = 15000
                c.readTimeout = 100000 // сервер шлёт keepalive каждые ~45 с
                if (c.responseCode != 200) throw RuntimeException("HTTP " + c.responseCode)
                onState(true, "на связи")
                BufferedReader(InputStreamReader(c.inputStream, Charsets.UTF_8)).use { r ->
                    while (running) {
                        val line = r.readLine() ?: break
                        if (line.isBlank()) continue
                        val ev = JSONObject(line)
                        if (ev.optString("event") != "message") continue
                        since = ev.getString("id")
                        val msg = ev.optString("message")
                        try { onCmd(JSONObject(msg)) } catch (_: Exception) {}
                    }
                }
            } catch (e: Exception) {
                if (running) onState(false, "нет связи: " + (e.message ?: e.javaClass.simpleName))
            }
            if (running) try { Thread.sleep(3000) } catch (_: InterruptedException) {}
        }
    }

    /** Текстовое сообщение (JSON) для Claude. */
    fun send(o: JSONObject) = post(o.toString().toByteArray(Charsets.UTF_8), null, null)

    /** Снимок области. Описание (meta) сжато и лежит в тексте того же сообщения — одна отправка вместо двух. */
    fun sendShot(jpeg: ByteArray, meta: JSONObject) {
        val packed = pack(meta)
        post(jpeg, "shot-" + meta.optString("sid") + ".jpg", "K1:$packed")
    }

    private fun pack(o: JSONObject): String {
        var json = o.toString()
        var b = deflate(json)
        // Заголовок не больше ~3.5 КБ: если элементов слишком много — убираем лишние.
        while (b.length > 3500 && o.optJSONArray("els")?.let { it.length() > 0 } == true) {
            val els = o.getJSONArray("els")
            val keep = JSONArray()
            for (i in 0 until els.length() * 2 / 3) keep.put(els.get(i))
            o.put("els", keep); o.put("cut", true)
            json = o.toString(); b = deflate(json)
        }
        return b
    }

    private fun deflate(s: String): String {
        val d = Deflater(9); d.setInput(s.toByteArray(Charsets.UTF_8)); d.finish()
        val buf = ByteArray(65536); val n = d.deflate(buf); d.end()
        return Base64.encodeToString(buf, 0, n, Base64.NO_WRAP)
    }

    private fun post(body: ByteArray, filename: String?, message: String?) {
        pub.execute {
            for (attempt in 0..2) {
                try {
                    val c = URL("$base$upTopic").openConnection() as HttpURLConnection
                    c.requestMethod = if (filename != null) "PUT" else "POST"
                    c.doOutput = true
                    c.connectTimeout = 15000; c.readTimeout = 30000
                    if (filename != null) c.setRequestProperty("Filename", filename)
                    if (message != null) c.setRequestProperty("X-Message", message)
                    c.setFixedLengthStreamingMode(body.size)
                    c.outputStream.use { it.write(body) }
                    val code = c.responseCode
                    c.disconnect()
                    if (code in 200..299) return@execute
                    if (code == 429) onState(true, "сервер просит подождать (лимит)")
                } catch (_: Exception) {}
                try { Thread.sleep(1500L * (attempt + 1)) } catch (_: InterruptedException) {}
            }
        }
    }
}
