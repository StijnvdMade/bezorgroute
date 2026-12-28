package nl.routehelper.bezorgroute

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Opens Google Maps explicitly, avoiding an accidental browser-based route. */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "bezorgroute/maps")
            .setMethodCallHandler { call, result ->
                if (call.method != "open") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val url = call.argument<String>("url")
                if (url.isNullOrBlank()) {
                    result.error("MISSING_URL", "Geen route URL ontvangen", null)
                    return@setMethodCallHandler
                }
                try {
                    val mapsIntent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                        setPackage("com.google.android.apps.maps")
                    }
                    startActivity(mapsIntent)
                    result.success(true)
                } catch (notInstalled: ActivityNotFoundException) {
                    result.error("NO_MAPS_APP", "Google Maps niet geïnstalleerd of uitgeschakeld", null)
                } catch (e: Exception) {
                    result.error("MAPS_ERROR", e.message, null)
                }
            }
    }
}
