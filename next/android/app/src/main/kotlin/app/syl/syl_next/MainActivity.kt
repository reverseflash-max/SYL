package app.syl.syl_next

import android.content.Intent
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
            Intent.ACTION_SEND -> intent.getStringExtra(Intent.EXTRA_TEXT)
            Intent.ACTION_PROCESS_TEXT -> intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)?.toString()
            else -> null
        }?.take(20000)
    }
}
