package ru.vsluh.kontrol

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.util.DisplayMetrics
import android.view.WindowManager

/**
 * Захват экрана для Android 8–10, где спец. возможности не умеют делать снимок.
 * Использует системную «Запись экрана» (MediaProjection): Android один раз спрашивает разрешение.
 */
class CapService : Service() {

    companion object {
        @Volatile var inst: CapService? = null
        const val CH = "cap"

        /** Запросить разрешение на запись экрана (показывает системное окно). */
        fun request(c: Context) {
            c.startActivity(Intent(c, ProjectionActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
    }

    private var projection: MediaProjection? = null
    private var display: VirtualDisplay? = null
    private var reader: ImageReader? = null
    private val thread = HandlerThread("cap").apply { start() }
    @Volatile private var last: Bitmap? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(CH, "Эфир для Claude", NotificationManager.IMPORTANCE_LOW))
        val n = Notification.Builder(this, CH)
            .setContentTitle("Контроль: эфир области")
            .setContentText("Claude видит только выбранную область")
            .setSmallIcon(android.R.drawable.ic_menu_view)
            .build()
        if (Build.VERSION.SDK_INT >= 29) startForeground(1, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        else startForeground(1, n)

        val code = intent?.getIntExtra("code", 0) ?: 0
        val data: Intent? = if (Build.VERSION.SDK_INT >= 33) intent?.getParcelableExtra("data", Intent::class.java)
        else @Suppress("DEPRECATION") intent?.getParcelableExtra("data")
        if (data == null) { stopSelf(); return START_NOT_STICKY }
        start(code, data)
        return START_NOT_STICKY
    }

    private fun start(code: Int, data: Intent) {
        stopCapture()
        val mpm = getSystemService(MediaProjectionManager::class.java)
        val p = mpm.getMediaProjection(code, data) ?: return
        projection = p
        val m = DisplayMetrics()
        @Suppress("DEPRECATION")
        (getSystemService(WINDOW_SERVICE) as WindowManager).defaultDisplay.getRealMetrics(m)
        val r = ImageReader.newInstance(m.widthPixels, m.heightPixels, PixelFormat.RGBA_8888, 2)
        reader = r
        val h = Handler(thread.looper)
        r.setOnImageAvailableListener({ ir ->
            val img = try { ir.acquireLatestImage() } catch (_: Exception) { null } ?: return@setOnImageAvailableListener
            try {
                val pl = img.planes[0]
                val rowPad = pl.rowStride - pl.pixelStride * img.width
                val b = Bitmap.createBitmap(img.width + rowPad / pl.pixelStride, img.height, Bitmap.Config.ARGB_8888)
                b.copyPixelsFromBuffer(pl.buffer)
                last = if (rowPad > 0) Bitmap.createBitmap(b, 0, 0, img.width, img.height) else b
            } catch (_: Exception) {
            } finally { img.close() }
        }, h)
        p.registerCallback(object : MediaProjection.Callback() {
            override fun onStop() { stopCapture(); stopSelf() }
        }, h)
        display = p.createVirtualDisplay("kontrol", m.widthPixels, m.heightPixels, m.densityDpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR, r.surface, null, h)
        inst = this
    }

    /** Последний кадр всего экрана. */
    fun grab(): Bitmap? = last

    private fun stopCapture() {
        inst = null
        try { display?.release() } catch (_: Exception) {}
        try { reader?.close() } catch (_: Exception) {}
        try { projection?.stop() } catch (_: Exception) {}
        display = null; reader = null; projection = null; last = null
    }

    override fun onDestroy() { stopCapture(); thread.quitSafely(); super.onDestroy() }
}

/** Прозрачное окно: системный вопрос «Начать запись экрана?» и запуск CapService. */
class ProjectionActivity : Activity() {
    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        val mpm = getSystemService(MediaProjectionManager::class.java)
        try { startActivityForResult(mpm.createScreenCaptureIntent(), 1) } catch (_: Exception) { finish() }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (resultCode == RESULT_OK && data != null) {
            startForegroundService(Intent(this, CapService::class.java).putExtra("code", resultCode).putExtra("data", data))
        }
        finish()
    }
}
