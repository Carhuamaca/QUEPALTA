package com.carhuamaca.quepalta

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.Base64
import android.webkit.JavascriptInterface
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebChromeClient
import android.view.View
import androidx.activity.ComponentActivity
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.webkit.WebViewAssetLoader
import androidx.webkit.WebViewClientCompat
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import androidx.work.workDataOf
import com.google.zxing.BarcodeFormat
import com.google.zxing.MultiFormatWriter
import com.journeyapps.barcodescanner.CaptureActivity
import com.journeyapps.barcodescanner.ScanContract
import com.journeyapps.barcodescanner.ScanOptions
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.util.Calendar
import java.util.concurrent.TimeUnit

class MainActivity : ComponentActivity() {
    private lateinit var webView: WebView
    private val assetLoader by lazy {
        WebViewAssetLoader.Builder()
            .addPathHandler("/assets/", WebViewAssetLoader.AssetsPathHandler(this))
            .build()
    }
    private val qrLauncher = registerForActivityResult(ScanContract()) { result ->
        val value = result.contents.orEmpty()
        webView.evaluateJavascript(
            "window.onNativeQrResult && window.onNativeQrResult(${JSONObject.quote(value)})",
            null
        )
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = Color.rgb(16, 43, 53)
        window.navigationBarColor = Color.rgb(16, 43, 53)
        window.decorView.setBackgroundColor(Color.rgb(16, 43, 53))
        webView = WebView(this).apply {
            setBackgroundColor(Color.rgb(247, 248, 244))
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            settings.databaseEnabled = true
            settings.allowFileAccess = false
            settings.allowContentAccess = false
            settings.javaScriptCanOpenWindowsAutomatically = false
            settings.mixedContentMode = android.webkit.WebSettings.MIXED_CONTENT_NEVER_ALLOW
            settings.safeBrowsingEnabled = true
            webChromeClient = WebChromeClient()
            addJavascriptInterface(AndroidBridge(), "QuePaltaAndroid")
            webViewClient = object : WebViewClientCompat() {
                override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? =
                    assetLoader.shouldInterceptRequest(request.url)
                override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                    val uri = request.url
                    if (uri.scheme == "https" && uri.host == "appassets.androidplatform.net") return false
                    openExternal(uri.toString())
                    return true
                }
                override fun onRenderProcessGone(view: WebView, detail: android.webkit.RenderProcessGoneDetail): Boolean {
                    view.stopLoading()
                    view.destroy()
                    recreate()
                    return true
                }
            }
        }
        webView.setLayerType(View.LAYER_TYPE_HARDWARE, null)
        setContentView(webView)
        webView.loadUrl("https://appassets.androidplatform.net/assets/index.html")
    }

    private fun openExternal(url: String) {
        if (url.startsWith("mailto:")) {
            runCatching { startActivity(Intent(Intent.ACTION_SENDTO, Uri.parse(url))) }
            return
        }
        if (!url.startsWith("https://")) return
        runCatching { startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
    }

    inner class AndroidBridge {
        @JavascriptInterface fun scanQr() {
            runOnUiThread {
                val options = ScanOptions().setDesiredBarcodeFormats(ScanOptions.QR_CODE)
                    .setPrompt("Enfoca el código QR oficial de Que Palta")
                    .setBeepEnabled(true).setOrientationLocked(false)
                    .setCaptureActivity(CaptureActivity::class.java)
                qrLauncher.launch(options)
            }
        }
        @JavascriptInterface fun shareText(value: String) {
            runOnUiThread {
                val intent = Intent(Intent.ACTION_SEND).apply {
                    type = "text/plain"
                    putExtra(Intent.EXTRA_TEXT, value)
                }
                startActivity(Intent.createChooser(intent, "Compartir desde Que Palta"))
            }
        }
        @JavascriptInterface fun copyText(value: String) {
            runOnUiThread {
                val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                clipboard.setPrimaryClip(ClipData.newPlainText("Que Palta", value))
            }
        }
        @JavascriptInterface fun openUrl(url: String) { runOnUiThread { openExternal(url) } }
        @JavascriptInterface fun generateQr(value: String) {
            runOnUiThread {
                runCatching {
                    val matrix = MultiFormatWriter().encode(value, BarcodeFormat.QR_CODE, 640, 640)
                    val bitmap = Bitmap.createBitmap(640, 640, Bitmap.Config.ARGB_8888)
                    for (y in 0 until 640) for (x in 0 until 640) {
                        bitmap.setPixel(x, y, if (matrix[x, y]) Color.BLACK else Color.WHITE)
                    }
                    val out = ByteArrayOutputStream()
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
                    val encoded = Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
                    webView.evaluateJavascript(
                        "window.onNativeQrGenerated && window.onNativeQrGenerated('data:image/png;base64,$encoded')", null
                    )
                    bitmap.recycle()
                }
            }
        }
        @JavascriptInterface fun scheduleDailyReminder(hour: Int, minute: Int) {
            runOnUiThread {
                if (Build.VERSION.SDK_INT >= 33 &&
                    ContextCompat.checkSelfPermission(this@MainActivity, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                ) ActivityCompat.requestPermissions(this@MainActivity, arrayOf(Manifest.permission.POST_NOTIFICATIONS), 390)
                DailyReminderWorker.schedule(this@MainActivity, hour.coerceIn(0, 23), minute.coerceIn(0, 59))
            }
        }
        @JavascriptInterface fun cancelDailyReminder() { DailyReminderWorker.cancel(this@MainActivity) }
    }

    @Suppress("DEPRECATION")
    override fun onBackPressed() {
        if (!::webView.isInitialized) { super.onBackPressed(); return }
        webView.evaluateJavascript("window.handleAndroidBack ? window.handleAndroidBack() : false") {
            if (it != "true") finish()
        }
    }
}

class DailyReminderWorker(context: Context, params: WorkerParameters) : Worker(context, params) {
    override fun doWork(): Result {
        val hour = inputData.getInt("hour", 18)
        val minute = inputData.getInt("minute", 0)
        val allowed = Build.VERSION.SDK_INT < 33 ||
            ContextCompat.checkSelfPermission(applicationContext, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        if (allowed) {
            val manager = applicationContext.getSystemService(NotificationManager::class.java)
            if (Build.VERSION.SDK_INT >= 26) manager.createNotificationChannel(
                NotificationChannel(CHANNEL_ID, "Recordatorios Que Palta", NotificationManager.IMPORTANCE_DEFAULT)
            )
            val pending = PendingIntent.getActivity(
                applicationContext, 391, Intent(applicationContext, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val notification = NotificationCompat.Builder(applicationContext, CHANNEL_ID)
                .setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle("¿Una misión para hoy?")
                .setContentText("Un pequeño paso puede ayudarte a sentirte parte del campus.")
                .setContentIntent(pending).setAutoCancel(true).build()
            NotificationManagerCompat.from(applicationContext).notify(NOTIFICATION_ID, notification)
        }
        schedule(applicationContext, hour, minute)
        return Result.success()
    }
    companion object {
        private const val WORK_NAME = "quepalta-daily-reminder"
        private const val CHANNEL_ID = "quepalta-reminders"
        private const val NOTIFICATION_ID = 301
        fun schedule(context: Context, hour: Int, minute: Int) {
            val target = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
            }
            val request = OneTimeWorkRequestBuilder<DailyReminderWorker>()
                .setInitialDelay((target.timeInMillis - System.currentTimeMillis()).coerceAtLeast(1_000), TimeUnit.MILLISECONDS)
                .setInputData(workDataOf("hour" to hour, "minute" to minute)).build()
            WorkManager.getInstance(context).enqueueUniqueWork(WORK_NAME, ExistingWorkPolicy.REPLACE, request)
        }
        fun cancel(context: Context) { WorkManager.getInstance(context).cancelUniqueWork(WORK_NAME) }
    }
}