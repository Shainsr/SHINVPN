package io.shainvpn.client

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.core.content.FileProvider
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.codescanner.GmsBarcodeScannerOptions
import com.google.mlkit.vision.codescanner.GmsBarcodeScanning
import dev.amirzr.flutter_v2ray_client.v2ray.core.V2rayCoreManager
import dev.amirzr.flutter_v2ray_client.v2ray.utils.AppConfigs
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

// FlutterFragmentActivity برای پشتیبانی از قفل بیومتریک (local_auth) لازم است.
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val CHANNEL = "io.shainvpn.client/quick_controls"
        const val ACTION_QUICK_TOGGLE_VPN = "io.shainvpn.client.ACTION_QUICK_TOGGLE_VPN"
        const val ACTION_SAFE_DISCONNECT_VPN = "io.shainvpn.client.ACTION_SAFE_DISCONNECT_VPN"
        const val PREFS_NAME = "FlutterSharedPreferences"
        var activeChannel: MethodChannel? = null
        var pendingAction: String? = null
        var pendingFileImport: String? = null
    }

    private val disconnectReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == ACTION_SAFE_DISCONNECT_VPN) {
                val ch = activeChannel
                if (ch != null) {
                    ch.invokeMethod("safeDisconnectVpn", null)
                } else {
                    pendingAction = "safeDisconnect"
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableHighRefreshRate()
        val filter = IntentFilter(ACTION_SAFE_DISCONNECT_VPN)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(disconnectReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(disconnectReceiver, filter)
        }
        handleIncomingIntent(intent)
    }

    private fun enableHighRefreshRate() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                val currentDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    display
                } else {
                    @Suppress("DEPRECATION")
                    windowManager.defaultDisplay
                }
                val modes = currentDisplay?.supportedModes ?: return
                val maxMode = modes.maxByOrNull { it.refreshRate } ?: return
                val params = window.attributes
                if (params.preferredDisplayModeId != maxMode.modeId) {
                    params.preferredDisplayModeId = maxMode.modeId
                    window.attributes = params
                }
            } catch (_: Exception) {}
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent)
    }

    private fun handleIncomingIntent(intent: Intent?) {
        if (intent == null) return
        // باز کردن فایل کانفیگ/اشتراک با «Open with SHIN»
        if (intent.action == Intent.ACTION_VIEW && intent.data != null) {
            try {
                contentResolver.openInputStream(intent.data!!)?.use { stream ->
                    pendingFileImport = stream.bufferedReader().use { it.readText() }
                }
            } catch (_: Exception) {}
            return
        }
        if (intent.action == ACTION_SAFE_DISCONNECT_VPN ||
            intent.getBooleanExtra("safe_disconnect_vpn", false)
        ) {
            intent.removeExtra("safe_disconnect_vpn")
            val ch = activeChannel
            if (ch != null) {
                ch.invokeMethod("safeDisconnectVpn", null)
            } else {
                pendingAction = "safeDisconnect"
            }
            return
        }
        if (intent.action == ACTION_QUICK_TOGGLE_VPN ||
            intent.getBooleanExtra("quick_toggle_vpn", false)
        ) {
            intent.removeExtra("quick_toggle_vpn")
            val ch = activeChannel
            if (ch != null) {
                ch.invokeMethod("quickToggleVpn", null)
            } else {
                pendingAction = "toggleVpn"
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        activeChannel = channel

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "setConnectionState" -> {
                    val connected = call.argument<Boolean>("connected") ?: false
                    val status = call.argument<String>("status")
                        ?: if (connected) "CONNECTED" else "DISCONNECTED"
                    saveNativeConnectionState(this, connected, status)
                    VpnHomeWidgetProvider.updateAllWidgets(this)
                    VpnQuickSettingsTileService.requestTileSync(this)
                    result.success(true)
                }
                "consumePendingAction" -> {
                    val act = pendingAction
                    pendingAction = null
                    result.success(act)
                }
                "getLaunchableApps" -> {
                    result.success(getInstalledLaunchableApps())
                }
                "installApk" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrEmpty()) {
                        result.error("INVALID_PATH", "APK path is empty", null)
                    } else {
                        result.success(installApkFile(path))
                    }
                }
                "scanQrCode" -> {
                    startQrScanner(result)
                }
                "takePendingFileImport" -> {
                    val text = pendingFileImport
                    pendingFileImport = null
                    result.success(text)
                }
                "getPluginConnectionState" -> {
                    // منبع حقیقت وضعیت: مستقیم از static های پلاگین خوانده می‌شود
                    // (مستقل از EventChannel و broadcast)
                    result.success(readPluginVpnState())
                }
                "openVpnSettings" -> {
                    try {
                        val i = Intent(Settings.ACTION_VPN_SETTINGS)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(i)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("OPEN_FAILED", e.message ?: "failed", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * وضعیت واقعی سرویس VPN — از دو منبع خوانده می‌شود:
     * ۱) V2rayCoreManager.V2RAY_STATE: مستقیماً هنگام start/stop هسته ست می‌شود
     * ۲) AppConfigs.V2RAY_STATE: از broadcast وضعیت سرویس به‌روز می‌شود
     * اگر هرکدام CONNECTED بود یعنی هسته واقعاً در حال اجراست.
     */
    private fun readPluginVpnState(): String {
        return try {
            val cfg = AppConfigs.V2RAY_STATE
            val cm = V2rayCoreManager.getInstance().V2RAY_STATE
            when {
                cfg == AppConfigs.V2RAY_STATES.V2RAY_CONNECTED ||
                cm == AppConfigs.V2RAY_STATES.V2RAY_CONNECTED -> "CONNECTED"

                cfg == AppConfigs.V2RAY_STATES.V2RAY_CONNECTING ||
                cm == AppConfigs.V2RAY_STATES.V2RAY_CONNECTING -> "CONNECTING"

                else -> "DISCONNECTED"
            }
        } catch (_: Exception) {
            "DISCONNECTED"
        }
    }

    private fun startQrScanner(result: MethodChannel.Result) {
        try {
            val options = GmsBarcodeScannerOptions.Builder()
                .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
                .enableAutoZoom()
                .build()
            val scanner = GmsBarcodeScanning.getClient(this, options)
            scanner.startScan()
                .addOnSuccessListener { barcode ->
                    result.success(barcode.rawValue)
                }
                .addOnCanceledListener {
                    result.success(null)
                }
                .addOnFailureListener { e ->
                    result.error("SCAN_FAILED", e.message ?: "QR scan failed", null)
                }
        } catch (e: Exception) {
            result.error("SCAN_UNAVAILABLE", e.message ?: "Scanner unavailable", null)
        }
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(disconnectReceiver)
        } catch (_: Exception) {}
        if (activeChannel != null) {
            activeChannel = null
        }
        super.onDestroy()
    }

    private fun saveNativeConnectionState(context: Context, connected: Boolean, status: String) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean("flutter.bg_vpn_connected", connected)
            .putString("flutter.bg_vpn_status", status)
            .apply()
    }

    private fun getInstalledLaunchableApps(): List<Any> {
        val pm = packageManager
        val mainIntent = Intent(Intent.ACTION_MAIN, null).apply {
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        val resolveInfos = pm.queryIntentActivities(mainIntent, 0)
        val list = ArrayList<HashMap<String, String>>()
        val seen = HashSet<String>()

        for (ri in resolveInfos) {
            val pkg = ri.activityInfo?.packageName ?: continue
            if (pkg == packageName || !seen.add(pkg)) continue
            val label = ri.loadLabel(pm)?.toString() ?: pkg
            val map = HashMap<String, String>()
            map["name"] = label
            map["package"] = pkg
            list.add(map)
        }

        list.sortBy { it["name"]?.lowercase(Locale.ROOT) }
        return list
    }

    private fun installApkFile(path: String): String {
        val file = File(path)
        if (!file.exists()) return "missing"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (!packageManager.canRequestPackageInstalls()) {
                val permIntent = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName")
                ).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(permIntent)
                return "permission"
            }
        }

        val uri = FileProvider.getUriForFile(
            this,
            "$packageName.fileprovider",
            file
        )
        val installIntent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(installIntent)
        return "ok"
    }
}
