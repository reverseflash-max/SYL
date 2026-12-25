package app.syl.syl_next

import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Takes text sent from other apps, by Share or from the text selection menu. */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var waiting: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        waiting = textFrom(intent)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "syl/share").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "take") {
                    result.success(waiting)
                    waiting = null
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        textFrom(intent)?.let { channel?.invokeMethod("text", it) }
    }

    private fun textFrom(intent: Intent?): String? {
        // Reopened from the recent apps list: that text was dealt with already.
        if (intent == null || intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        return when (intent.action) {
            Intent.ACTION_SEND -> intent.getStringExtra(Intent.EXTRA_TEXT) ?: fileFrom(intent)
            Intent.ACTION_PROCESS_TEXT -> intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)?.toString()
            else -> null
        }?.take(200000)
    }

    /** A text file shared from a chat or the Files app, such as a list of characters. */
    private fun fileFrom(intent: Intent): String? = try {
        @Suppress("DEPRECATION")
        val uri = intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
        // Only what another app hands over, never a path into this app's own files.
        if (uri?.scheme != ContentResolver.SCHEME_CONTENT || uri.authority?.startsWith(packageName) == true) null
        else contentResolver.openInputStream(uri)?.use { s ->
            val bytes = ByteArray(400000)
            var n = 0
            while (n < bytes.size) {
                val got = s.read(bytes, n, bytes.size - n)
                if (got < 0) break
                n += got
            }
            String(bytes, 0, n, Charsets.UTF_8)
        }
    } catch (e: Exception) {
        null
    }
}
