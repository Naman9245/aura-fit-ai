package com.naman9245.aurafit

import android.Manifest
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognizerIntent
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private var speechResult: MethodChannel.Result? = null
    private var fileResult: MethodChannel.Result? = null

    /** What a tap on the home-screen widget asked for, until the app takes it. */
    private var widgetAction: String? = null
    private var widgetChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The app starts with the launch screen's dot in the same place, so
        // the launch screen just goes, once the app is surely on the screen.
        // Android's own farewell fades the dot out and back in again.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { it.postDelayed(it::remove, 60) }
        }
        // Only a fresh tap: not the same intent again after the app was
        // recreated, or reopened from the recent apps.
        if (savedInstanceState == null) takeWidgetIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (takeWidgetIntent(intent)) widgetChannel?.invokeMethod("actionWaiting", null)
    }

    private fun takeWidgetIntent(intent: Intent?): Boolean {
        if (intent == null || (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) {
            return false
        }
        val action = when (intent.action) {
            TodayWidget.ACTION_WATER -> "water"
            TodayWidget.ACTION_LOG -> "log"
            else -> return false
        }
        widgetAction = action
        // Taken: the activity's intent no longer asks for it.
        setIntent(Intent(intent).setAction(Intent.ACTION_MAIN))
        return true
    }

    private fun canCountSteps(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.ACTIVITY_RECOGNITION,
            ) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == STEPS_PERMISSION) {
            permissionResult?.success(canCountSteps())
            permissionResult = null
        }
    }

    @Deprecated("Activity results still arrive here for FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == SPEECH_REQUEST) {
            val heard = if (resultCode == RESULT_OK) {
                data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
            } else {
                null
            }
            speechResult?.success(
                mapOf("status" to if (heard == null) "cancelled" else "heard", "text" to (heard ?: "")),
            )
            speechResult = null
        }
        if (requestCode == FILE_REQUEST) {
            val uri = if (resultCode == RESULT_OK) data?.data else null
            val pending = fileResult
            fileResult = null
            if (pending == null) return
            if (uri == null) {
                pending.success(null)
                return
            }
            val main = Handler(Looper.getMainLooper())
            // Read off the main thread; a backup can be a few megabytes.
            Thread {
                try {
                    val text = contentResolver.openInputStream(uri)?.use { input ->
                        val bytes = input.readBytes()
                        if (bytes.size > MAX_BACKUP_BYTES) null else String(bytes, Charsets.UTF_8)
                    }
                    main.post {
                        if (text == null) {
                            pending.error("too_big", "The file is too big", null)
                        } else {
                            pending.success(text)
                        }
                    }
                } catch (e: Exception) {
                    main.post { pending.error("unreadable", e.javaClass.simpleName, null) }
                }
            }.start()
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The home-screen widget: the day's numbers in, and taps out.
        widgetChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.naman9245.aurafit/widget",
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        try {
                            TodayWidget.save(this@MainActivity, call.arguments as? Map<*, *>)
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("widget_failed", e.javaClass.simpleName, null)
                        }
                    }
                    "takeAction" -> {
                        result.success(widgetAction)
                        widgetAction = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
        // Restoring a backup: the phone's own file picker, which needs no
        // storage permission, and the picked file read as text.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.naman9245.aurafit/files",
        ).setMethodCallHandler { call, result ->
            if (call.method != "pickText") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                // Exports arrive as JSON, or as plain files from chat apps.
                type = "*/*"
                putExtra(
                    Intent.EXTRA_MIME_TYPES,
                    arrayOf("application/json", "text/plain", "application/octet-stream"),
                )
            }
            fileResult?.success(null)
            fileResult = result
            try {
                @Suppress("DEPRECATION")
                startActivityForResult(intent, FILE_REQUEST)
            } catch (e: Exception) {
                fileResult = null
                result.error("no_picker", e.javaClass.simpleName, null)
            }
        }
        // Speaking a meal: the phone's own speech recognizer, which asks for
        // the microphone itself, so the app needs no microphone permission.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.naman9245.aurafit/speech",
        ).setMethodCallHandler { call, result ->
            if (call.method != "listen") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(
                    RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                    RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
                )
                // English as spoken in India, which also takes Hinglish.
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-IN")
                putExtra(RecognizerIntent.EXTRA_PROMPT, call.argument<String>("prompt"))
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            }
            if (intent.resolveActivity(packageManager) == null) {
                result.success(mapOf("status" to "unavailable"))
                return@setMethodCallHandler
            }
            // One at a time: a second tap while listening ends the first.
            speechResult?.success(mapOf("status" to "cancelled"))
            speechResult = result
            try {
                @Suppress("DEPRECATION")
                startActivityForResult(intent, SPEECH_REQUEST)
            } catch (e: Exception) {
                speechResult = null
                result.success(mapOf("status" to "unavailable"))
            }
        }
        // The phone's step sensor: whether it's there and allowed, asking to
        // use it, readings every 15 minutes, and a day's steps.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.naman9245.aurafit/steps",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(
                    mapOf(
                        "available" to StepCounter.available(this),
                        "allowed" to canCountSteps(),
                    ),
                )
                "requestPermission" -> {
                    if (canCountSteps()) {
                        result.success(true)
                    } else {
                        permissionResult = result
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.ACTIVITY_RECOGNITION),
                            STEPS_PERMISSION,
                        )
                    }
                }
                "start" -> {
                    StepCounter.schedule(this)
                    try {
                        PlaySteps.subscribe(this)
                    } catch (e: Exception) {
                        // No Play services: the sensor readings still count.
                    }
                    result.success(true)
                }
                "stop" -> {
                    StepCounter.forget(this)
                    try {
                        PlaySteps.unsubscribe(this)
                    } catch (e: Exception) {
                        // No Play services: it was never recording.
                    }
                    result.success(null)
                }
                "stepsBetween" -> {
                    val start = call.argument<Number>("start")!!.toLong()
                    val end = call.argument<Number>("end")!!.toLong()
                    val main = Handler(Looper.getMainLooper())
                    // The sensor can take a moment to answer: off the main
                    // thread, with the answer sent back on it.
                    Thread {
                        val steps = try {
                            stepsBetween(this, start, end)
                        } catch (e: Exception) {
                            null
                        }
                        main.post { result.success(steps) }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.naman9245.aurafit/share",
        ).setMethodCallHandler { call, result ->
            if (call.method != "shareFiles") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                val files = call.argument<List<Map<String, String>>>("files").orEmpty()
                val dir = File(cacheDir, "exports").apply { mkdirs() }
                val uris = ArrayList(
                    files.map { item ->
                        val name = File(item["name"] ?: "export.txt").name
                        val out = File(dir, name).apply {
                            writeText(item["content"] ?: "", Charsets.UTF_8)
                        }
                        FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            out,
                        )
                    },
                )
                val intent = Intent(Intent.ACTION_SEND_MULTIPLE).apply {
                    type = "*/*"
                    putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
                    putExtra(Intent.EXTRA_SUBJECT, "AURA FIT AI data export")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    if (uris.isNotEmpty()) {
                        val clip = ClipData.newRawUri("export", uris.first())
                        uris.drop(1).forEach { clip.addItem(ClipData.Item(it)) }
                        clipData = clip
                    }
                }
                startActivity(Intent.createChooser(intent, "Export my data"))
                result.success(true)
            } catch (e: Exception) {
                result.error("share_failed", e.javaClass.simpleName, null)
            }
        }
    }

    private companion object {
        const val STEPS_PERMISSION = 42
        const val SPEECH_REQUEST = 43
        const val FILE_REQUEST = 44
        const val MAX_BACKUP_BYTES = 50 * 1024 * 1024
    }
}
