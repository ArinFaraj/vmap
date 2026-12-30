package dev.vmap.phone_test

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Debug
import android.os.PowerManager
import android.os.Process
import android.os.SystemClock
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class MainActivity : FlutterActivity() {
    companion object {
        private var opened = 0
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        opened++
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        askForFastestScreen()
    }

    private fun askForFastestScreen() {
        @Suppress("DEPRECATION")
        val display = windowManager.defaultDisplay
        val now = display.mode
        val best = display.supportedModes
            .filter { it.physicalWidth == now.physicalWidth && it.physicalHeight == now.physicalHeight }
            .maxByOrNull { it.refreshRate } ?: return
        window.attributes = window.attributes.apply { preferredDisplayModeId = best.modeId }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "phone").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "about" -> result.success(about())
                    "memory" -> Thread {
                        val answer = runCatching { memory() }
                        runOnUiThread { answer.fold(result::success) { result.error("failed", "$it", null) } }
                    }.start()
                    "heat" -> result.success(heat())
                    "ended" -> result.success(ended())
                    "log" -> result.success(log(Process.myPid(), call.arguments as Int))
                    "share" -> {
                        val send = Intent(Intent.ACTION_SEND).setType("text/plain")
                            .putExtra(Intent.EXTRA_TEXT, call.arguments as String)
                        startActivity(Intent.createChooser(send, null))
                        result.success(null)
                    }
                    "close" -> {
                        finishAndRemoveTask()
                        Process.killProcess(Process.myPid())
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("failed", "$e", null)
            }
        }
    }

    private fun about() = mapOf(
        "folder" to filesDir.path,
        "shared" to getExternalFilesDir(null)?.path,
        "tour" to intent?.getStringExtra("tour"),
        "model" to "${Build.MANUFACTURER} ${Build.MODEL}",
        "chip" to if (Build.VERSION.SDK_INT >= 31) "${Build.SOC_MANUFACTURER} ${Build.SOC_MODEL}" else Build.HARDWARE,
        "android" to "${Build.VERSION.RELEASE} (API ${Build.VERSION.SDK_INT})",
        "opened" to opened,
        "startedMsAgo" to SystemClock.elapsedRealtime() - Process.getStartElapsedRealtime(),
        "renderer" to renderer(),
    )

    private fun renderer(): String? {
        val log = ProcessBuilder("logcat", "-d", "--pid=${Process.myPid()}").redirectErrorStream(true).start()
        return log.inputStream.bufferedReader().useLines { lines ->
            lines.mapNotNull { Regex("Using the (.*) rendering backend(?: \\((.*)\\))?").find(it) }
                .lastOrNull()?.groupValues?.drop(1)?.filter { it.isNotEmpty() }?.joinToString(" ")
        }
    }

    private fun memory(): Map<String, Int?> {
        val own = Debug.MemoryInfo().also(Debug::getMemoryInfo)
        val asked = (getSystemService(ACTIVITY_SERVICE) as ActivityManager)
            .getProcessMemoryInfo(intArrayOf(Process.myPid())).firstOrNull()
        fun graphics(info: Debug.MemoryInfo?) = info?.getMemoryStat("summary.graphics")?.toIntOrNull() ?: 0
        return mapOf(
            "all" to own.totalPss / 1024,
            "graphics" to graphics(own) / 1024,
            "graphicsBefore" to graphics(asked) / 1024,
        )
    }

    private fun heat(): Map<String, Any?> {
        val battery = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val power = getSystemService(POWER_SERVICE) as PowerManager
        return mapOf(
            "battery" to battery?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0)?.div(10.0),
            "charge" to battery?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1),
            "plugged" to ((battery?.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) ?: 0) != 0),
            "status" to if (Build.VERSION.SDK_INT >= 29) power.currentThermalStatus else null,
            "saving" to power.isPowerSaveMode,
        )
    }

    /// The last lines process [pid] of this app logged as a warning or worse.
    private fun log(pid: Int, lines: Int): List<String> = runCatching {
        ProcessBuilder("logcat", "-d", "-v", "tag", "--pid=$pid", "*:W").redirectErrorStream(true).start()
            .inputStream.bufferedReader().readLines()
            .filterNot { it.startsWith("---") || it.isBlank() }.takeLast(lines).map { it.take(240) }
    }.getOrDefault(emptyList())

    private fun ended(): List<List<String>> {
        if (Build.VERSION.SDK_INT < 30) return emptyList()
        val clock = SimpleDateFormat("d MMM HH:mm:ss", Locale.US)
        return (getSystemService(ACTIVITY_SERVICE) as ActivityManager)
            .getHistoricalProcessExitReasons(packageName, 0, 12).map { end ->
                val reason = when (end.reason) {
                    1 -> "it ended itself"
                    2 -> "signal ${end.status}"
                    3 -> "low memory"
                    4 -> "crash"
                    5 -> "native crash"
                    6 -> "not responding"
                    10, 11 -> "closed by the user"
                    else -> "reason ${end.reason}"
                }
                val head = listOfNotNull(
                    "$reason at ${clock.format(Date(end.timestamp))}",
                    end.description,
                    "${end.pss / 1024} MB",
                ).joinToString(", ")
                listOf(head) + if (end.reason in 3..6) traceOf(end) + log(end.pid, 15) else emptyList()
            }
    }

    private fun traceOf(end: ApplicationExitInfo): List<String> = runCatching {
        val trace = end.traceInputStream?.use { it.readBytes() } ?: return emptyList()
        if (end.reason == 5) Tombstone.read(trace)
        else trace.decodeToString().lines().dropWhile { !it.startsWith("\"main\"") }.take(16)
            .map { it.trim().take(200) }
    }.getOrElse { listOf("The trace can't be read: $it") }
}
