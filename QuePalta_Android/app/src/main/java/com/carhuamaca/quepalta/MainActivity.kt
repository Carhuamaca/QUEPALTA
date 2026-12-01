package com.carhuamaca.quepalta

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.activity.ComponentActivity
import com.google.zxing.client.android.CaptureActivity
import com.journeyapps.barcodescanner.ScanContract
import com.journeyapps.barcodescanner.ScanOptions
import org.json.JSONObject

class MainActivity : ComponentActivity() {
    private lateinit var webView: WebView

    private val qrLauncher = registerForActivityResult(ScanContract()) { result ->
        val code = result.contents.orEmpty()
        webView.evaluateJavascript(
            "window.onNativeQrResult && window.onNativeQrResult(${JSONObject.quote(code)})",
            null
        )
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = Color.rgb(16, 43, 53)
        window.navigationBarColor = Color.rgb(16, 43, 53)
        window.decorView.setBackgroundColor(Color.rgb(16, 43, 53))

        webView = WebView(this)
        webView.setBackgroundColor(Color.rgb(247, 248, 244))
        webView.settings.javaScriptEnabled = true
        webView.settings.domStorageEnabled = true
        webView.settings.allowFileAccess = true
        webView.settings.allowContentAccess = false
        webView.settings.javaScriptCanOpenWindowsAutomatically = false
        webView.webViewClient = WebViewClient()
        webView.webChromeClient = WebChromeClient()
        webView.addJavascriptInterface(AndroidBridge(), "QuePaltaAndroid")
        setContentView(webView)
        webView.loadUrl("file:///android_asset/index.html")
    }

    inner class AndroidBridge {
        @JavascriptInterface
        fun scanQr() {
            runOnUiThread {
                val options = ScanOptions()
                    .setDesiredBarcodeFormats(ScanOptions.QR_CODE)
                    .setPrompt("Enfoca el código QR de Que Palta")
                    .setBeepEnabled(true)
                    .setOrientationLocked(false)
                    .setCaptureActivity(CaptureActivity::class.java)
                qrLauncher.launch(options)
            }
        }

        @JavascriptInterface
        fun shareText(text: String) {
            runOnUiThread {
                val intent = Intent(Intent.ACTION_SEND).apply {
                    type = "text/plain"
                    putExtra(Intent.EXTRA_TEXT, text)
                }
                startActivity(Intent.createChooser(intent, "Compartir desde Que Palta"))
            }
        }

        @JavascriptInterface
        fun copyText(text: String) {
            val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            clipboard.setPrimaryClip(ClipData.newPlainText("Que Palta", text))
        }
    }

    @Suppress("DEPRECATION")
    override fun onBackPressed() {
        webView.evaluateJavascript(
            "window.handleAndroidBack ? window.handleAndroidBack() : false"
        ) { handled ->
            if (handled != "true") finish()
        }
    }
}
