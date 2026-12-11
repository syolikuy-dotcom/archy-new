package com.lunarellys.music

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.AudioAttributes
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaRecorder
import android.media.audiofx.BassBoost
import android.media.audiofx.Equalizer
import android.media.audiofx.LoudnessEnhancer
import android.media.audiofx.PresetReverb
import android.media.audiofx.Virtualizer
import android.media.audiofx.Visualizer
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Bundle
import android.os.Debug
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.provider.MediaStore
import android.provider.Settings
import android.util.Base64
import android.view.WindowManager
import android.webkit.WebView
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileReader
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.log10
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.roundToInt
import kotlin.math.sqrt

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val CHANNEL = "com.lunarellys.music/permissions"
        private const val REQ_NOTIFICATION = 4101
        private const val REQ_BLUETOOTH = 4102
        private const val REQ_MICROPHONE = 4103
        private const val REQ_MEDIA_AUDIO = 4105
        private const val REQ_PICK_PHOTO = 4106
        private const val NOTIF_CHANNEL_UPDATES = "archys_updates_high"
        private const val NOTIF_CHANNEL_SOCIAL = "archys_social_high"
        const val EXTRA_NOTIF_ID = "archys_notif_id"
        const val EXTRA_NOTIF_TYPE = "archys_notif_type"
        const val EXTRA_NOTIF_URL = "archys_notif_url"
        const val EXTRA_NOTIF_ROOM = "archys_notif_room"

        private val APP_ICON_ALIASES = mapOf(
            "bawaan" to "com.lunarellys.music.IconBawaan",
            "malam" to "com.lunarellys.music.IconMalam",
            "kaca" to "com.lunarellys.music.IconKaca",
            "emas" to "com.lunarellys.music.IconEmas",
            "hutan" to "com.lunarellys.music.IconHutan",
            "samudra" to "com.lunarellys.music.IconSamudra",
            "senja" to "com.lunarellys.music.IconSenja",
            "piringan" to "com.lunarellys.music.IconPiringan",
            "neon" to "com.lunarellys.music.IconNeon",
            "gema" to "com.lunarellys.music.IconGema",
            "bintang" to "com.lunarellys.music.IconBintang",
            "aurora" to "com.lunarellys.music.IconAurora",
            "sakura" to "com.lunarellys.music.IconSakura",
            "mono" to "com.lunarellys.music.IconMono",
            "kopi" to "com.lunarellys.music.IconKopi",
            "ruby" to "com.lunarellys.music.IconRuby",
            "zamrud" to "com.lunarellys.music.IconZamrud",
            "siber" to "com.lunarellys.music.IconSiber",
            "pastel" to "com.lunarellys.music.IconPastel",
            "baja" to "com.lunarellys.music.IconBaja"
        )

        @Volatile
        private var sharedOverlayController: DynamicIslandOverlayController? = null

        private fun getOverlayController(activity: MainActivity): DynamicIslandOverlayController {
            return sharedOverlayController ?: synchronized(this) {
                sharedOverlayController ?: DynamicIslandOverlayController(activity.applicationContext)
                    .also { sharedOverlayController = it }
            }
        }
    }

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingPhotoResult: MethodChannel.Result? = null
    private var pendingRequestCode: Int = 0
    private var methodChannel: MethodChannel? = null

    private var activeAudioSessionId: Int = 0
    private var equalizer: Equalizer? = null
    private var bassBoost: BassBoost? = null
    private var virtualizer: Virtualizer? = null
    private var loudnessEnhancer: LoudnessEnhancer? = null
    private var presetReverb: PresetReverb? = null
    private var visualizer: Visualizer? = null
    private var currentReverbPreset: Int = 0
    private var bitPerfectPreferred: Boolean = false
    private var bitPerfectMixerApplied: Boolean = false
    private var stopOnAppCloseEnabled: Boolean = false
    private var pendingWidgetOpenPlayer: Boolean = false
    private var pendingNotificationPayload: Map<String, Any?>? = null
    private var audioDeviceCallback: AudioDeviceCallback? = null
    private var playbackWakeLock: PowerManager.WakeLock? = null
    private var playbackWifiLock: WifiManager.WifiLock? = null

    private val micRunning = AtomicBoolean(false)
    private var micRecord: AudioRecord? = null
    private var micThread: Thread? = null
    @Volatile
    private var lastMicSample: Map<String, Any> = emptyMap()

    private fun isDebuggableBuild(): Boolean {
        return (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
    }

    private fun enforceReleaseIntegrityAsync() {
        if (isDebuggableBuild()) return
        val thread = Thread {
            try {
                if (Debug.isDebuggerConnected() || Debug.waitingForDebugger()) {
                    runOnUiThread {
                        try { finishAndRemoveTask() } catch (_: Exception) {}
                        Process.killProcess(Process.myPid())
                    }
                    return@Thread
                }
                BufferedReader(FileReader("/proc/self/status")).use { reader ->
                    var line: String?
                    while (reader.readLine().also { line = it } != null) {
                        val cur = line ?: continue
                        if (cur.startsWith("TracerPid:")) {
                            val pid = cur.substringAfter(':').trim().toIntOrNull() ?: 0
                            if (pid > 0) {
                                runOnUiThread {
                                    try { finishAndRemoveTask() } catch (_: Exception) {}
                                    Process.killProcess(Process.myPid())
                                }
                                return@Thread
                            }
                            break
                        }
                    }
                }
                BufferedReader(FileReader("/proc/self/maps")).use { reader ->
                    var line: String?
                    while (reader.readLine().also { line = it } != null) {
                        val lower = line?.lowercase() ?: continue
                        if (lower.contains("frida") || lower.contains("xposedbridge")) {
                            runOnUiThread {
                                try { finishAndRemoveTask() } catch (_: Exception) {}
                                Process.killProcess(Process.myPid())
                            }
                            return@Thread
                        }
                    }
                }
            } catch (_: Exception) {}
        }
        thread.isDaemon = true
        thread.start()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        try {
            WebView.setWebContentsDebuggingEnabled(isDebuggableBuild())
        } catch (_: Exception) {}
        enforceReleaseIntegrityAsync()
        ArchysMusicWidgetHelper.installStoreHooks(applicationContext)
        ensureNotificationChannels()
        pendingWidgetOpenPlayer =
            intent?.getBooleanExtra(ArchysMusicWidgetHelper.EXTRA_OPEN_PLAYER, false) == true
        pendingNotificationPayload = extractNotificationPayload(intent)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val lp = window.attributes
            lp.layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            window.attributes = lp
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.getBooleanExtra(ArchysMusicWidgetHelper.EXTRA_OPEN_PLAYER, false)) {
            if (methodChannel != null) {
                runOnUiThread {
                    methodChannel?.invokeMethod("onDynamicIslandAction", "open")
                }
            } else {
                pendingWidgetOpenPlayer = true
            }
        }
        val notifPayload = extractNotificationPayload(intent)
        if (notifPayload != null) {
            if (methodChannel != null) {
                runOnUiThread {
                    methodChannel?.invokeMethod("onNotificationAction", notifPayload)
                }
            } else {
                pendingNotificationPayload = notifPayload
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        ArchysMusicWidgetHelper.installStoreHooks(applicationContext)
        ensureNotificationChannels()
        val overlay = getOverlayController(this)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = channel
        registerAudioDeviceMonitor()
        ArchysTaskMonitorService.onTaskRemovedCallback = {
            if (stopOnAppCloseEnabled) {
                runOnUiThread {
                    try {
                        methodChannel?.invokeMethod("onAppTaskRemoved", null)
                    } catch (_: Exception) {}
                    try {
                        getOverlayController(this).hideNow()
                    } catch (_: Exception) {}
                    stopNativeMicMonitor()
                    releaseAudioFx()
                    setPlaybackWakeLock(false)
                }
            }
        }

        if (pendingWidgetOpenPlayer) {
            pendingWidgetOpenPlayer = false
            window.decorView.post {
                methodChannel?.invokeMethod("onDynamicIslandAction", "open")
            }
        }
        val initialNotif = pendingNotificationPayload
        if (initialNotif != null) {
            pendingNotificationPayload = null
            window.decorView.post {
                methodChannel?.invokeMethod("onNotificationAction", initialNotif)
            }
        }

        overlay.onActionListener = { action, seekMs ->
            runOnUiThread {
                val payload = if (action == "seek" && seekMs != null) {
                    "seek:$seekMs"
                } else {
                    action
                }
                methodChannel?.invokeMethod("onDynamicIslandAction", payload)
            }
        }

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "checkStatuses" -> result.success(collectStatuses())

                "requestNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                        result.success(true)
                    } else if (isPermissionGranted(Manifest.permission.POST_NOTIFICATIONS)) {
                        result.success(true)
                    } else {
                        requestSinglePermission(
                            Manifest.permission.POST_NOTIFICATIONS,
                            REQ_NOTIFICATION,
                            result
                        )
                    }
                }

                "requestBluetoothPermission" -> {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                        result.success(true)
                    } else if (isPermissionGranted(Manifest.permission.BLUETOOTH_CONNECT)) {
                        result.success(true)
                    } else {
                        requestSinglePermission(
                            Manifest.permission.BLUETOOTH_CONNECT,
                            REQ_BLUETOOTH,
                            result
                        )
                    }
                }

                "requestMicrophonePermission" -> {
                    if (isPermissionGranted(Manifest.permission.RECORD_AUDIO)) {
                        result.success(true)
                    } else {
                        requestSinglePermission(
                            Manifest.permission.RECORD_AUDIO,
                            REQ_MICROPHONE,
                            result
                        )
                    }
                }

                "requestMediaAudioPermission" -> {
                    val perm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        Manifest.permission.READ_MEDIA_AUDIO
                    } else {
                        Manifest.permission.READ_EXTERNAL_STORAGE
                    }
                    if (isPermissionGranted(perm)) {
                        result.success(true)
                    } else {
                        requestSinglePermission(
                            perm,
                            REQ_MEDIA_AUDIO,
                            result
                        )
                    }
                }

                "requestOverlayPermission" -> {
                    if (overlay.canDrawOverlays()) {
                        result.success(true)
                        return@setMethodCallHandler
                    }
                    try {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName")
                            )
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.parse("package:$packageName")
                            }
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        try {
                            val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.parse("package:$packageName")
                            }
                            startActivity(fallback)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }

                "requestBatteryOptimizationExemption" -> {
                    try {
                        if (isBatteryOptimizationIgnored()) {
                            result.success(true)
                            return@setMethodCallHandler
                        }
                        val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                            data = Uri.parse("package:$packageName")
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        try {
                            startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }

                "openNotificationSettings" -> {
                    try {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            }
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.parse("package:$packageName")
                            }
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "openAppSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            data = Uri.parse("package:$packageName")
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "updateDynamicIsland", "updatePlaybackAndLyrics" -> {
                    val args = call.arguments as? Map<*, *>
                    if (args != null) {
                        val prev = ArchysMediaOverlayStore.state
                        val accentNum = (args["accentColor"] as? Number)?.toLong()
                        val accentInt = accentNum?.toInt() ?: prev.accentColor
                        val trackId = (args["trackId"] as? String)?.trim()?.take(64) ?: prev.trackId
                        val rawLyrics = args["lyrics"] as? List<*>
                        val parsedLyrics = if (rawLyrics != null) {
                            rawLyrics.take(500).mapNotNull { entry ->
                                val m = entry as? Map<*, *> ?: return@mapNotNull null
                                val text = (m["text"] as? String)?.trim()?.take(240).orEmpty()
                                if (text.isEmpty()) return@mapNotNull null
                                val timeMs = (m["timeMs"] as? Number)?.toInt()?.coerceIn(0, 86_400_000)
                                val sec = (m["secondary"] as? String)?.trim()?.take(240)?.takeIf { it.isNotEmpty() }
                                LyricLineData(timeMs = timeMs, text = text, secondary = sec)
                            }
                        } else if (trackId != prev.trackId) {
                            emptyList()
                        } else {
                            prev.lyrics
                        }

                        val rawArtUrl = (args["artUrl"] as? String)?.trim()?.take(500) ?: ""
                        val safeArtUrl = if (rawArtUrl.startsWith("https://") || rawArtUrl.startsWith("http://")) {
                            rawArtUrl
                        } else {
                            ""
                        }

                        ArchysMediaOverlayStore.updateState(
                            ArchysPlaybackState(
                                enabled = args["enabled"] as? Boolean ?: prev.enabled,
                                alwaysVisible = args["alwaysVisible"] as? Boolean ?: prev.alwaysVisible,
                                systemOverlayEnabled =
                                    args["systemOverlayEnabled"] as? Boolean ?: prev.systemOverlayEnabled,
                                positionMode = (args["positionMode"] as? String)?.take(24) ?: prev.positionMode,
                                lockScreenLyricsEnabled =
                                    args["lockScreenLyricsEnabled"] as? Boolean ?: prev.lockScreenLyricsEnabled,
                                presetKey = (args["presetKey"] as? String)?.take(24) ?: prev.presetKey,
                                islandScale = ((args["islandScale"] as? Number)?.toFloat() ?: prev.islandScale)
                                    .coerceIn(0.6f, 1.8f),
                                islandYOffset = ((args["islandYOffset"] as? Number)?.toFloat() ?: prev.islandYOffset)
                                    .coerceIn(-200f, 200f),
                                showLyrics = args["showLyrics"] as? Boolean ?: prev.showLyrics,
                                hasTrack = args["hasTrack"] as? Boolean ?: false,
                                trackId = trackId,
                                title = ((args["title"] as? String)?.trim()?.take(200)?.ifBlank { "Archys" }) ?: "Archys",
                                artist = (args["artist"] as? String)?.trim()?.take(200) ?: "",
                                artUrl = safeArtUrl,
                                isPlaying = args["isPlaying"] as? Boolean ?: false,
                                positionMs = ((args["positionMs"] as? Number)?.toLong() ?: prev.positionMs)
                                    .coerceIn(0L, 86_400_000L),
                                durationMs = ((args["durationMs"] as? Number)?.toLong() ?: prev.durationMs)
                                    .coerceIn(0L, 86_400_000L),
                                syncedAtElapsedMs = android.os.SystemClock.elapsedRealtime(),
                                lyricsOffsetMs = ((args["lyricsOffsetMs"] as? Number)?.toInt() ?: prev.lyricsOffsetMs)
                                    .coerceIn(-30_000, 30_000),
                                accentColor = accentInt,
                                lyrics = parsedLyrics
                            )
                        )
                    }
                    result.success(true)
                }

                "requestPinHomeWidget" -> {
                    val args = call.arguments as? Map<*, *>
                    val rawSize = (args?.get("size") as? String)?.trim() ?: "4x2"
                    val sizeKey = if (rawSize in setOf("4x2", "2x2", "4x1", "2x4", "1x1")) rawSize else "4x2"
                    result.success(ArchysMusicWidgetHelper.requestPinWidget(this, sizeKey))
                }

                "setAppIcon" -> {
                    val args = call.arguments as? Map<*, *>
                    val requestedKey = (args?.get("key") as? String)?.trim()?.lowercase() ?: "malam"
                    if (!APP_ICON_ALIASES.containsKey(requestedKey)) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val targetCls = APP_ICON_ALIASES[requestedKey]!!
                    try {
                        val pm = packageManager
                        for ((_, clsName) in APP_ICON_ALIASES) {
                            val newState = if (clsName == targetCls) {
                                PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                            } else {
                                PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                            }
                            pm.setComponentEnabledSetting(
                                ComponentName(this, clsName),
                                newState,
                                PackageManager.DONT_KILL_APP
                            )
                        }
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "openLockScreenPreview" -> {
                    overlay.launchLockScreenActivity(preview = true)
                    result.success(true)
                }

                "hideSystemDynamicIsland" -> {
                    overlay.hideNow()
                    result.success(true)
                }

                "setHighRefreshRate" -> {
                    val args = call.arguments as? Map<*, *>
                    val enabled = args?.get("enabled") as? Boolean ?: true
                    applyHighRefreshRate(enabled)
                    result.success(true)
                }

                "getAudioOutputInfo" -> {
                    result.success(collectAudioOutputInfo())
                }

                "getNetworkType" -> {
                    result.success(detectNetworkType())
                }

                "setBitPerfectUsbDac" -> {
                    val args = call.arguments as? Map<*, *>
                    val enabled = args?.get("enabled") as? Boolean ?: false
                    val precision = (args?.get("precision") as? String)?.trim()?.lowercase() ?: "16bit"
                    bitPerfectPreferred = enabled
                    bitPerfectMixerApplied = applyBitPerfectUsbDac(enabled, precision)
                    result.success(collectAudioOutputInfo())
                }

                "applyAudioFx" -> {
                    val args = call.arguments as? Map<*, *>
                    if (args == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val sessionId = (args["sessionId"] as? Number)?.toInt() ?: 0
                    val enabled = args["enabled"] as? Boolean ?: false
                    val bandsRaw = (args["bandsDb"] as? List<*>)
                        ?.take(16)
                        ?.mapNotNull { (it as? Number)?.toDouble()?.coerceIn(-15.0, 15.0) }
                        ?: emptyList()
                    val bassLevel = ((args["bassBoost"] as? Number)?.toDouble() ?: 0.0).coerceIn(0.0, 1.0)
                    val virtualizerLevel = ((args["virtualizer"] as? Number)?.toDouble() ?: 0.0).coerceIn(0.0, 1.0)
                    val preampDb = ((args["preampDb"] as? Number)?.toDouble() ?: 0.0).coerceIn(0.0, 12.0)
                    val reverbPreset = ((args["reverbPreset"] as? Number)?.toInt() ?: 0).coerceIn(0, 6)
                    val bypassForBitPerfect = args["bypassForBitPerfect"] as? Boolean ?: false
                    val ok = applyNativeAudioFx(
                        sessionId = sessionId,
                        enabled = enabled && !bypassForBitPerfect,
                        bandsDb = bandsRaw,
                        bassLevel = bassLevel,
                        virtualizerLevel = virtualizerLevel,
                        preampDb = preampDb,
                        reverbPreset = reverbPreset
                    )
                    result.success(ok)
                }

                "getAudioFxInfo" -> {
                    result.success(collectAudioFxInfo())
                }

                "setKeepScreenOn" -> {
                    val args = call.arguments as? Map<*, *>
                    val enabled = args?.get("enabled") as? Boolean ?: false
                    runOnUiThread {
                        try {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                        } catch (_: Exception) {}
                    }
                    result.success(true)
                }

                "setStopOnAppClose" -> {
                    val args = call.arguments as? Map<*, *>
                    stopOnAppCloseEnabled = args?.get("enabled") as? Boolean ?: false
                    ArchysTaskMonitorService.stopOnCloseEnabled = stopOnAppCloseEnabled
                    try {
                        val svcIntent = Intent(this, ArchysTaskMonitorService::class.java)
                        if (stopOnAppCloseEnabled) {
                            startService(svcIntent)
                        } else {
                            stopService(svcIntent)
                        }
                    } catch (_: Exception) {}
                    result.success(true)
                }

                "setPlaybackWakeLock" -> {
                    val args = call.arguments as? Map<*, *>
                    val enabled = args?.get("enabled") as? Boolean ?: false
                    setPlaybackWakeLock(enabled)
                    result.success(true)
                }

                "startMicMonitor" -> {
                    result.success(startNativeMicMonitor())
                }

                "sampleMicAnalysis" -> {
                    result.success(sampleNativeMicAnalysis())
                }

                "stopMicMonitor" -> {
                    stopNativeMicMonitor()
                    result.success(true)
                }

                "scanLocalAudio" -> {
                    if (!isMediaAudioGranted()) {
                        result.success(emptyList<Map<String, Any?>>())
                        return@setMethodCallHandler
                    }
                    Thread {
                        val tracks = queryLocalAudioTracks()
                        runOnUiThread { result.success(tracks) }
                    }.start()
                }

                "moveToBackground" -> {
                    val moved = try {
                        moveTaskToBack(true)
                    } catch (_: Exception) {
                        false
                    }
                    result.success(moved)
                }

                "showSystemNotification" -> {
                    val args = call.arguments as? Map<*, *>
                    if (args == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val ok = showOsSystemNotification(args)
                    result.success(ok)
                }

                "cancelSystemNotification" -> {
                    val args = call.arguments as? Map<*, *>
                    val notifIntId = (args?.get("id") as? Number)?.toInt() ?: 0
                    if (notifIntId != 0) {
                        try {
                            NotificationManagerCompat.from(this).cancel(notifIntId)
                        } catch (_: Exception) {}
                    }
                    result.success(true)
                }

                "pickProfilePhoto" -> {
                    pendingPhotoResult?.success(null)
                    pendingPhotoResult = result
                    try {
                        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                            type = "image/*"
                            addCategory(Intent.CATEGORY_OPENABLE)
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(
                            Intent.createChooser(intent, "Pilih foto profil"),
                            REQ_PICK_PHOTO
                        )
                    } catch (_: Exception) {
                        pendingPhotoResult?.success(null)
                        pendingPhotoResult = null
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onStart() {
        super.onStart()
        getOverlayController(this).setAppForeground(true)
    }

    override fun onResume() {
        super.onResume()
        getOverlayController(this).setAppForeground(true)
    }

    override fun onStop() {
        super.onStop()
        getOverlayController(this).setAppForeground(false)
    }

    override fun onDestroy() {
        stopNativeMicMonitor()
        unregisterAudioDeviceMonitor()
        if (isFinishing) {
            if (stopOnAppCloseEnabled) {
                try {
                    methodChannel?.invokeMethod("onAppTaskRemoved", null)
                } catch (_: Exception) {}
                try {
                    getOverlayController(this).hideNow()
                } catch (_: Exception) {}
            }
            ArchysTaskMonitorService.onTaskRemovedCallback = null
            releaseAudioFx()
            setPlaybackWakeLock(false)
            sharedOverlayController?.onActionListener = null
        }
        methodChannel = null
        super.onDestroy()
    }

    private fun requestSinglePermission(
        permission: String,
        requestCode: Int,
        result: MethodChannel.Result
    ) {
        pendingPermissionResult?.success(false)
        pendingPermissionResult = result
        pendingRequestCode = requestCode
        ActivityCompat.requestPermissions(this, arrayOf(permission), requestCode)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == pendingRequestCode && pendingPermissionResult != null) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
            pendingRequestCode = 0
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_PHOTO) {
            val callback = pendingPhotoResult
            pendingPhotoResult = null
            if (callback == null) return
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                callback.success(null)
                return
            }
            Thread {
                val encoded = encodeScaledPhotoDataUrl(uri)
                runOnUiThread { callback.success(encoded) }
            }.start()
        }
    }

    private fun encodeScaledPhotoDataUrl(uri: Uri): String? {
        return try {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            contentResolver.openInputStream(uri)?.use { stream ->
                BitmapFactory.decodeStream(stream, null, bounds)
            }
            var sampleSize = 1
            val maxDim = maxOf(bounds.outWidth, bounds.outHeight)
            while (maxDim / sampleSize > 640) {
                sampleSize *= 2
            }
            val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
            val bitmap = contentResolver.openInputStream(uri)?.use { stream ->
                BitmapFactory.decodeStream(stream, null, decodeOpts)
            } ?: return null

            val side = minOf(bitmap.width, bitmap.height).coerceAtLeast(1)
            val x = ((bitmap.width - side) / 2).coerceAtLeast(0)
            val y = ((bitmap.height - side) / 2).coerceAtLeast(0)
            val squared = Bitmap.createBitmap(bitmap, x, y, side, side)
            if (squared !== bitmap) bitmap.recycle()

            val targetSize = minOf(side, 320).coerceAtLeast(64)
            val scaled = if (squared.width != targetSize) {
                val s = Bitmap.createScaledBitmap(squared, targetSize, targetSize, true)
                if (s !== squared) squared.recycle()
                s
            } else {
                squared
            }

            val baos = ByteArrayOutputStream()
            scaled.compress(Bitmap.CompressFormat.JPEG, 80, baos)
            scaled.recycle()
            val b64 = Base64.encodeToString(baos.toByteArray(), Base64.NO_WRAP)
            "data:image/jpeg;base64,$b64"
        } catch (_: Exception) {
            null
        }
    }

    private fun isPermissionGranted(permission: String): Boolean {
        return ContextCompat.checkSelfPermission(this, permission) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun isBatteryOptimizationIgnored(): Boolean {
        val pm = getSystemService(POWER_SERVICE) as? PowerManager ?: return true
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun setPlaybackWakeLock(enabled: Boolean) {
        try {
            if (enabled) {
                val pm = applicationContext.getSystemService(Context.POWER_SERVICE) as? PowerManager
                if (pm != null) {
                    val wl = playbackWakeLock ?: pm.newWakeLock(
                        PowerManager.PARTIAL_WAKE_LOCK,
                        "Archys::PlaybackWakeLock"
                    ).apply {
                        setReferenceCounted(false)
                    }.also { playbackWakeLock = it }
                    wl.acquire(6 * 60 * 60 * 1000L)
                }
                val wm = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
                if (wm != null) {
                    @Suppress("DEPRECATION")
                    val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        WifiManager.WIFI_MODE_FULL_LOW_LATENCY
                    } else {
                        WifiManager.WIFI_MODE_FULL_HIGH_PERF
                    }
                    val wifiLock = playbackWifiLock ?: wm.createWifiLock(
                        mode,
                        "Archys::PlaybackWifiLock"
                    ).apply {
                        setReferenceCounted(false)
                    }.also { playbackWifiLock = it }
                    wifiLock.acquire()
                }
            } else {
                playbackWakeLock?.let { wl ->
                    if (wl.isHeld) wl.release()
                }
                playbackWifiLock?.let { wfl ->
                    if (wfl.isHeld) wfl.release()
                }
            }
        } catch (_: Exception) {}
    }

    private fun applyHighRefreshRate(enabled: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        try {
            val disp = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay
            } ?: return
            val lp = window.attributes
            if (!enabled) {
                lp.preferredDisplayModeId = 0
                window.attributes = lp
                return
            }
            val current = disp.mode
            val modes = disp.supportedModes
            val sameRes = modes.filter {
                it.physicalWidth == current.physicalWidth &&
                    it.physicalHeight == current.physicalHeight
            }
            val best = (if (sameRes.isNotEmpty()) sameRes else modes.toList())
                .maxByOrNull { it.refreshRate }
            if (best != null) {
                lp.preferredDisplayModeId = best.modeId
                window.attributes = lp
            }
        } catch (_: Exception) {
        }
    }

    private fun isMediaAudioGranted(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            isPermissionGranted(Manifest.permission.READ_MEDIA_AUDIO)
        } else {
            isPermissionGranted(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
    }

    private fun isUsbDeviceType(type: Int): Boolean {
        if (type == AudioDeviceInfo.TYPE_USB_DEVICE || type == AudioDeviceInfo.TYPE_USB_ACCESSORY) {
            return true
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            type == AudioDeviceInfo.TYPE_USB_HEADSET
        ) {
            return true
        }
        return false
    }

    private fun deviceTypeLabel(type: Int): String {
        return when {
            isUsbDeviceType(type) -> "USB DAC"
            type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "Bluetooth"
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                (type == AudioDeviceInfo.TYPE_BLE_HEADSET ||
                    type == AudioDeviceInfo.TYPE_BLE_SPEAKER) -> "Bluetooth LE Audio"
            type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
                type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "Kabel 3.5mm"
            type == AudioDeviceInfo.TYPE_HDMI ||
                type == AudioDeviceInfo.TYPE_HDMI_ARC -> "HDMI Audio"
            type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "Speaker Perangkat"
            type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> "Earpiece"
            else -> "Perangkat Audio"
        }
    }

    private fun collectAudioOutputInfo(): Map<String, Any> {
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        if (am == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            return mapOf(
                "activeDeviceName" to "Speaker Perangkat",
                "activeDeviceType" to "speaker",
                "usbDacConnected" to false,
                "bitPerfectSupported" to (Build.VERSION.SDK_INT >= 34),
                "bitPerfectActive" to false,
                "maxSampleRateHz" to 48000,
                "maxBitDepth" to 16,
                "devices" to emptyList<Map<String, Any>>()
            )
        }

        val outputs = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        val deviceList = mutableListOf<Map<String, Any>>()
        var usbDevice: AudioDeviceInfo? = null
        var btDevice: AudioDeviceInfo? = null
        var wiredDevice: AudioDeviceInfo? = null
        var speakerDevice: AudioDeviceInfo? = null
        var bestSampleRate = 48000
        var bestBitDepth = 16

        for (d in outputs) {
            if (d.type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE ||
                d.type == AudioDeviceInfo.TYPE_TELEPHONY
            ) {
                continue
            }
            val isUsb = isUsbDeviceType(d.type)
            val rates = d.sampleRates.toList()
            val devMaxRate = rates.maxOrNull() ?: 48000
            val encodings = d.encodings.toList()
            val devBitDepth = when {
                encodings.contains(AudioFormat.ENCODING_PCM_32BIT) -> 32
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    encodings.contains(AudioFormat.ENCODING_PCM_24BIT_PACKED) -> 24
                encodings.contains(AudioFormat.ENCODING_PCM_FLOAT) -> 32
                else -> 16
            }
            if (isUsb && usbDevice == null) usbDevice = d
            if ((d.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                    (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                        d.type == AudioDeviceInfo.TYPE_BLE_HEADSET)) &&
                btDevice == null
            ) {
                btDevice = d
            }
            if ((d.type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
                    d.type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES) &&
                wiredDevice == null
            ) {
                wiredDevice = d
            }
            if (d.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER && speakerDevice == null) {
                speakerDevice = d
            }

            if (isUsb || (usbDevice == null && devMaxRate > bestSampleRate)) {
                bestSampleRate = devMaxRate
                bestBitDepth = maxOf(bestBitDepth, devBitDepth)
            }

            val rawName = d.productName?.toString()?.trim().orEmpty()
            val label = if (rawName.isNotEmpty() && !rawName.equals(Build.MODEL, ignoreCase = true)) {
                rawName
            } else {
                deviceTypeLabel(d.type)
            }
            deviceList.add(
                mapOf(
                    "id" to d.id,
                    "name" to label,
                    "kind" to deviceTypeLabel(d.type),
                    "isUsbDac" to isUsb,
                    "maxSampleRateHz" to devMaxRate,
                    "maxBitDepth" to devBitDepth,
                )
            )
        }

        val active = usbDevice ?: wiredDevice ?: btDevice ?: speakerDevice
        val activeName = active?.let {
            val raw = it.productName?.toString()?.trim().orEmpty()
            if (raw.isNotEmpty() && !raw.equals(Build.MODEL, ignoreCase = true)) {
                raw
            } else {
                deviceTypeLabel(it.type)
            }
        } ?: "Speaker Perangkat"
        val activeKind = active?.let { deviceTypeLabel(it.type) } ?: "Speaker Perangkat"
        val usbConnected = usbDevice != null
        val bitPerfectSupported = Build.VERSION.SDK_INT >= 34 && usbConnected
        val bitPerfectActive = usbConnected && bitPerfectPreferred && (bitPerfectMixerApplied || Build.VERSION.SDK_INT >= 34)

        return mapOf(
            "activeDeviceName" to activeName,
            "activeDeviceType" to activeKind,
            "usbDacConnected" to usbConnected,
            "bitPerfectSupported" to bitPerfectSupported,
            "bitPerfectActive" to bitPerfectActive,
            "maxSampleRateHz" to bestSampleRate,
            "maxBitDepth" to bestBitDepth,
            "devices" to deviceList
        )
    }

    private fun detectNetworkType(): String {
        return try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
                ?: return "wifi"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val active = cm.activeNetwork ?: return "none"
                val caps = cm.getNetworkCapabilities(active) ?: return "none"
                when {
                    caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
                        caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "wifi"
                    caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "cellular"
                    else -> "wifi"
                }
            } else {
                @Suppress("DEPRECATION")
                val info = cm.activeNetworkInfo
                if (info == null || !info.isConnected) {
                    "none"
                } else if (info.type == ConnectivityManager.TYPE_MOBILE) {
                    "cellular"
                } else {
                    "wifi"
                }
            }
        } catch (_: Exception) {
            "wifi"
        }
    }

    private fun applyBitPerfectUsbDac(enabled: Boolean, precision: String = "16bit"): Boolean {
        if (Build.VERSION.SDK_INT < 34) return false
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return false
        return try {
            val outputs = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            val usb = outputs.firstOrNull { isUsbDeviceType(it.type) } ?: return false
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build()

            if (!enabled) {
                val clearMethod = am.javaClass.getMethod(
                    "clearPreferredMixerAttributes",
                    AudioAttributes::class.java,
                    AudioDeviceInfo::class.java
                )
                clearMethod.invoke(am, attrs, usb)
                return false
            }

            val getSupportedMethod = am.javaClass.getMethod(
                "getSupportedMixerAttributes",
                AudioDeviceInfo::class.java
            )
            val supportedList = getSupportedMethod.invoke(am, usb) as? List<*> ?: return false
            val mixerAttrClass = Class.forName("android.media.AudioMixerAttributes")
            val getMixerBehavior = mixerAttrClass.getMethod("getMixerBehavior")
            val bitPerfectConst = try {
                mixerAttrClass.getField("MIXER_BEHAVIOR_BIT_PERFECT").getInt(null)
            } catch (_: Exception) {
                1
            }

            var chosen: Any? = null
            var bestScore = -1L
            val getFormatMethod = mixerAttrClass.getMethod("getFormat")
            val preferredEncoding = when (precision) {
                "32bit" -> AudioFormat.ENCODING_PCM_FLOAT
                "24bit" -> AudioFormat.ENCODING_PCM_24BIT_PACKED
                else -> AudioFormat.ENCODING_PCM_16BIT
            }
            for (candidate in supportedList) {
                if (candidate == null) continue
                val behavior = (getMixerBehavior.invoke(candidate) as? Number)?.toInt() ?: 0
                if (behavior == bitPerfectConst) {
                    val fmt = getFormatMethod.invoke(candidate) as? AudioFormat
                    val rate = (fmt?.sampleRate ?: 48000).toLong()
                    val enc = fmt?.encoding ?: AudioFormat.ENCODING_INVALID
                    val encBonus = when {
                        enc == preferredEncoding -> 1_000_000L
                        precision == "32bit" && enc == AudioFormat.ENCODING_PCM_32BIT -> 900_000L
                        else -> 0L
                    }
                    val score = encBonus + rate
                    if (chosen == null || score > bestScore) {
                        chosen = candidate
                        bestScore = score
                    }
                }
            }
            if (chosen == null) return false

            val setPrefMethod = am.javaClass.getMethod(
                "setPreferredMixerAttributes",
                AudioAttributes::class.java,
                AudioDeviceInfo::class.java,
                mixerAttrClass
            )
            val applied = setPrefMethod.invoke(am, attrs, usb, chosen) as? Boolean ?: false
            applied
        } catch (_: Exception) {
            false
        }
    }

    private fun registerAudioDeviceMonitor() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        unregisterAudioDeviceMonitor()
        val cb = object : AudioDeviceCallback() {
            override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>) {
                val hasBt = addedDevices.any { d ->
                    d.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                        d.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
                        (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                            (d.type == AudioDeviceInfo.TYPE_BLE_HEADSET ||
                                d.type == AudioDeviceInfo.TYPE_BLE_SPEAKER))
                }
                runOnUiThread {
                    methodChannel?.invokeMethod("onAudioDevicesChanged", null)
                    if (hasBt) {
                        methodChannel?.invokeMethod("onBluetoothConnected", null)
                    }
                }
            }

            override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>) {
                runOnUiThread {
                    methodChannel?.invokeMethod("onAudioDevicesChanged", null)
                }
            }
        }
        audioDeviceCallback = cb
        try {
            am.registerAudioDeviceCallback(cb, Handler(Looper.getMainLooper()))
        } catch (_: Exception) {
            audioDeviceCallback = null
        }
    }

    private fun unregisterAudioDeviceMonitor() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        val cb = audioDeviceCallback ?: return
        audioDeviceCallback = null
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        try {
            am.unregisterAudioDeviceCallback(cb)
        } catch (_: Exception) {}
    }

    private fun releaseAudioFx() {
        try {
            visualizer?.setEnabled(false)
            visualizer?.release()
        } catch (_: Exception) {}
        visualizer = null
        try {
            presetReverb?.release()
        } catch (_: Exception) {}
        presetReverb = null
        try {
            equalizer?.release()
        } catch (_: Exception) {}
        equalizer = null
        try {
            bassBoost?.release()
        } catch (_: Exception) {}
        bassBoost = null
        try {
            virtualizer?.release()
        } catch (_: Exception) {}
        virtualizer = null
        try {
            loudnessEnhancer?.release()
        } catch (_: Exception) {}
        loudnessEnhancer = null
        activeAudioSessionId = 0
    }

    private fun mapReverbPreset(code: Int): Short {
        return when (code) {
            1 -> PresetReverb.PRESET_SMALLROOM
            2 -> PresetReverb.PRESET_MEDIUMROOM
            3 -> PresetReverb.PRESET_LARGEROOM
            4 -> PresetReverb.PRESET_MEDIUMHALL
            5 -> PresetReverb.PRESET_LARGEHALL
            6 -> PresetReverb.PRESET_PLATE
            else -> PresetReverb.PRESET_NONE
        }
    }

    private fun applyNativeAudioFx(
        sessionId: Int,
        enabled: Boolean,
        bandsDb: List<Double>,
        bassLevel: Double,
        virtualizerLevel: Double,
        preampDb: Double,
        reverbPreset: Int = 0
    ): Boolean {
        if (sessionId <= 0) return false
        currentReverbPreset = reverbPreset.coerceIn(0, 6)
        return try {
            if (activeAudioSessionId != sessionId) {
                releaseAudioFx()
                activeAudioSessionId = sessionId
                equalizer = try {
                    Equalizer(0, sessionId)
                } catch (_: Exception) {
                    null
                }
                bassBoost = try {
                    BassBoost(0, sessionId)
                } catch (_: Exception) {
                    null
                }
                virtualizer = try {
                    Virtualizer(0, sessionId)
                } catch (_: Exception) {
                    null
                }
                loudnessEnhancer = try {
                    LoudnessEnhancer(sessionId)
                } catch (_: Exception) {
                    null
                }
                presetReverb = try {
                    PresetReverb(0, sessionId)
                } catch (_: Exception) {
                    null
                }
                visualizer = try {
                    Visualizer(sessionId).apply {
                        setCaptureSize(Visualizer.getCaptureSizeRange()[1].coerceAtMost(512))
                        setEnabled(true)
                    }
                } catch (_: Exception) {
                    null
                }
            }

            equalizer?.let { eq ->
                eq.setEnabled(enabled)
                if (enabled && bandsDb.isNotEmpty()) {
                    val range = eq.bandLevelRange
                    val minMb = range[0].toInt()
                    val maxMb = range[1].toInt()
                    val numBands = eq.numberOfBands.toInt()
                    for (b in 0 until numBands) {
                        val db = bandsDb.getOrElse(b) { bandsDb.last() }
                        val targetMb = (db * 100.0).toInt().coerceIn(minMb, maxMb)
                        eq.setBandLevel(b.toShort(), targetMb.toShort())
                    }
                }
            }

            bassBoost?.let { bb ->
                val active = enabled && bassLevel > 0.01
                bb.setEnabled(active)
                if (active && bb.strengthSupported) {
                    val strength = (bassLevel.coerceIn(0.0, 1.0) * 1000.0).toInt().toShort()
                    bb.setStrength(strength)
                }
            }

            virtualizer?.let { virt ->
                val active = enabled && virtualizerLevel > 0.01
                virt.setEnabled(active)
                if (active && virt.strengthSupported) {
                    val strength = (virtualizerLevel.coerceIn(0.0, 1.0) * 1000.0).toInt().toShort()
                    virt.setStrength(strength)
                }
            }

            loudnessEnhancer?.let { le ->
                val active = preampDb > 0.05
                le.setEnabled(active)
                if (active) {
                    val gainMb = (preampDb.coerceIn(0.0, 12.0) * 100.0).toInt()
                    le.setTargetGain(gainMb)
                }
            }

            presetReverb?.let { rev ->
                val targetPreset = if (enabled && currentReverbPreset > 0) {
                    mapReverbPreset(currentReverbPreset)
                } else {
                    PresetReverb.PRESET_NONE
                }
                rev.preset = targetPreset
                rev.setEnabled(enabled && currentReverbPreset > 0)
            }

            true
        } catch (_: Exception) {
            false
        }
    }

    private fun collectAudioFxInfo(): Map<String, Any> {
        val eq = equalizer
        val numBands = eq?.numberOfBands?.toInt() ?: 5
        val range = try {
            eq?.bandLevelRange
        } catch (_: Exception) {
            null
        }
        val minDb = (range?.getOrNull(0)?.toInt() ?: -1500) / 100.0
        val maxDb = (range?.getOrNull(1)?.toInt() ?: 1500) / 100.0
        val centerFreqs = mutableListOf<Int>()
        if (eq != null) {
            for (b in 0 until numBands) {
                val hz = try {
                    eq.getCenterFreq(b.toShort()) / 1000
                } catch (_: Exception) {
                    60
                }
                centerFreqs.add(hz)
            }
        } else {
            centerFreqs.addAll(listOf(60, 230, 910, 3600, 14000))
        }

        val spectrum = MutableList(16) { 0.0 }
        val vis = visualizer
        if (vis != null && vis.enabled) {
            try {
                val fft = ByteArray(vis.captureSize)
                val status = vis.getFft(fft)
                if (status == Visualizer.SUCCESS && fft.size >= 34) {
                    val maxBin = fft.size / 2
                    for (binIdx in 0 until 16) {
                        val k = 1 + ((binIdx * (maxBin - 2)) / 16).coerceAtLeast(0)
                        val re = fft.getOrNull(2 * k)?.toInt() ?: 0
                        val im = fft.getOrNull(2 * k + 1)?.toInt() ?: 0
                        val mag = hypot(re.toDouble(), im.toDouble())
                        val scaled = (ln(1.0 + mag) / ln(182.0)).coerceIn(0.0, 1.0)
                        spectrum[binIdx] = scaled
                    }
                }
            } catch (_: Exception) {}
        }

        return mapOf(
            "supported" to (eq != null),
            "sessionId" to activeAudioSessionId,
            "numBands" to numBands,
            "minDb" to minDb,
            "maxDb" to maxDb,
            "centerFreqsHz" to centerFreqs,
            "reverbPreset" to currentReverbPreset,
            "spectrum" to spectrum,
        )
    }

    private fun startNativeMicMonitor(): Boolean {
        if (!isPermissionGranted(Manifest.permission.RECORD_AUDIO)) return false
        if (micRunning.get()) return true

        val sampleRate = 16000
        val minBuf = AudioRecord.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        ).coerceAtLeast(2048)

        val record = try {
            AudioRecord(
                MediaRecorder.AudioSource.MIC,
                sampleRate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                minBuf * 2
            )
        } catch (_: Exception) {
            null
        } ?: return false

        if (record.state != AudioRecord.STATE_INITIALIZED) {
            try {
                record.release()
            } catch (_: Exception) {}
            return false
        }

        micRecord = record
        micRunning.set(true)
        lastMicSample = mapOf(
            "active" to true,
            "rmsDb" to -60.0,
            "peakDb" to -60.0,
            "dominantHz" to 0.0,
            "note" to "--",
            "estimatedBpm" to 0,
            "bands" to List(12) { 0.05 },
        )

        val t = Thread {
            val frameLen = 1024
            val pcm = ShortArray(frameLen)
            val norm = DoubleArray(frameLen)
            val targetFreqs = doubleArrayOf(
                80.0, 125.0, 190.0, 280.0, 420.0, 620.0,
                920.0, 1350.0, 2000.0, 3000.0, 4500.0, 6400.0
            )
            var prevEnergy = 0.0
            var lastPeakMs = 0L
            val intervals = ArrayDeque<Long>()

            try {
                record.startRecording()
                while (micRunning.get()) {
                    val read = record.read(pcm, 0, frameLen)
                    if (read <= 0) {
                        Thread.sleep(16)
                        continue
                    }

                    var sumSq = 0.0
                    var peakAmp = 0.0
                    for (i in 0 until read) {
                        val s = pcm[i].toDouble() / 32768.0
                        norm[i] = s
                        sumSq += s * s
                        val absS = abs(s)
                        if (absS > peakAmp) peakAmp = absS
                    }

                    val rms = sqrt(sumSq / read)
                    val rmsDb = if (rms > 1e-6) (20.0 * log10(rms)).coerceIn(-80.0, 0.0) else -80.0
                    val peakDb = if (peakAmp > 1e-6) (20.0 * log10(peakAmp)).coerceIn(-80.0, 0.0) else -80.0

                    // 12-band Goertzel energy spectrum
                    val bands = MutableList(12) { 0.0 }
                    for (b in 0 until 12) {
                        val omega = 2.0 * PI * targetFreqs[b] / sampleRate
                        val coeff = 2.0 * cos(omega)
                        var q1 = 0.0
                        var q2 = 0.0
                        for (i in 0 until read) {
                            val q0 = coeff * q1 - q2 + norm[i]
                            q2 = q1
                            q1 = q0
                        }
                        val mag = sqrt(max(0.0, q1 * q1 + q2 * q2 - q1 * q2 * coeff)) / (read / 2.0)
                        bands[b] = (sqrt(mag) * 3.8).coerceIn(0.04, 1.0)
                    }

                    // Dominant pitch via normalized autocorrelation (75 Hz - 1100 Hz)
                    var dominantHz = 0.0
                    var noteName = "--"
                    if (rmsDb > -52.0 && read >= 512) {
                        val minLag = sampleRate / 1100
                        val maxLag = minOf(sampleRate / 75, read / 2)
                        var bestLag = -1
                        var bestCorr = 0.0
                        for (lag in minLag..maxLag) {
                            var corr = 0.0
                            var e1 = 0.0
                            var e2 = 0.0
                            val limit = read - lag
                            var i = 0
                            while (i < limit) {
                                val a = norm[i]
                                val b = norm[i + lag]
                                corr += a * b
                                e1 += a * a
                                e2 += b * b
                                i += 2
                            }
                            val denom = sqrt(e1 * e2)
                            if (denom > 1e-9) {
                                val nCorr = corr / denom
                                if (nCorr > bestCorr) {
                                    bestCorr = nCorr
                                    bestLag = lag
                                }
                            }
                        }
                        if (bestLag > 0 && bestCorr > 0.35) {
                            dominantHz = sampleRate.toDouble() / bestLag.toDouble()
                            noteName = hzToNoteName(dominantHz)
                        }
                    }

                    // Simple flux onset BPM tracker
                    val nowMs = System.currentTimeMillis()
                    if (rms > 0.015 && rms > prevEnergy * 1.45 && (nowMs - lastPeakMs) > 260L) {
                        if (lastPeakMs > 0L) {
                            val delta = nowMs - lastPeakMs
                            if (delta in 280L..1600L) {
                                if (intervals.size >= 8) intervals.removeFirst()
                                intervals.addLast(delta)
                            }
                        }
                        lastPeakMs = nowMs
                    }
                    prevEnergy = prevEnergy * 0.72 + rms * 0.28

                    val estBpm = if (intervals.size >= 2) {
                        val avgMs = intervals.average()
                        ((60000.0 / avgMs).roundToInt()).coerceIn(55, 195)
                    } else {
                        0
                    }

                    lastMicSample = mapOf(
                        "active" to true,
                        "rmsDb" to rmsDb,
                        "peakDb" to peakDb,
                        "dominantHz" to dominantHz,
                        "note" to noteName,
                        "estimatedBpm" to estBpm,
                        "bands" to bands,
                    )
                }
            } catch (_: Exception) {
            } finally {
                try {
                    record.stop()
                } catch (_: Exception) {}
                try {
                    record.release()
                } catch (_: Exception) {}
                micRunning.set(false)
            }
        }
        micThread = t
        t.start()
        return true
    }

    private fun hzToNoteName(hz: Double): String {
        if (hz <= 20.0) return "--"
        val names = arrayOf("C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B")
        val midi = (69.0 + 12.0 * (ln(hz / 440.0) / ln(2.0))).roundToInt()
        val noteIdx = ((midi % 12) + 12) % 12
        val octave = (midi / 12) - 1
        return "${names[noteIdx]}$octave"
    }

    private fun sampleNativeMicAnalysis(): Map<String, Any> {
        return if (micRunning.get()) {
            lastMicSample
        } else {
            mapOf(
                "active" to false,
                "rmsDb" to -80.0,
                "peakDb" to -80.0,
                "dominantHz" to 0.0,
                "note" to "--",
                "estimatedBpm" to 0,
                "bands" to List(12) { 0.0 },
            )
        }
    }

    private fun stopNativeMicMonitor() {
        micRunning.set(false)
        try {
            micThread?.interrupt()
        } catch (_: Exception) {}
        micThread = null
        try {
            micRecord?.stop()
        } catch (_: Exception) {}
        try {
            micRecord?.release()
        } catch (_: Exception) {}
        micRecord = null
    }

    private fun queryLocalAudioTracks(): List<Map<String, Any?>> {
        val results = mutableListOf<Map<String, Any?>>()
        val uri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATA,
            MediaStore.Audio.Media.MIME_TYPE,
            MediaStore.Audio.Media.SIZE,
        )
        val selection = "${MediaStore.Audio.Media.DURATION} >= ?"
        val selectionArgs = arrayOf("10000")
        val sortOrder = "${MediaStore.Audio.Media.DATE_ADDED} DESC"

        try {
            contentResolver.query(uri, projection, selection, selectionArgs, sortOrder)?.use { cursor ->
                val idIdx = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
                val titleIdx = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
                val artistIdx = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
                val albumIdx = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
                val durationIdx = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
                val dataIdx = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
                val mimeIdx = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.MIME_TYPE)

                var inspectedHeaders = 0
                while (cursor.moveToNext() && results.size < 400) {
                    val id = cursor.getLong(idIdx)
                    val path = cursor.getString(dataIdx).orEmpty()
                    if (path.isBlank()) continue
                    val file = File(path)
                    if (!file.exists() || !file.canRead()) continue

                    val ext = file.extension.lowercase()
                    val mime = cursor.getString(mimeIdx).orEmpty().lowercase()
                    val codec = when {
                        ext == "flac" || mime.contains("flac") -> "FLAC"
                        ext == "alac" || mime.contains("alac") -> "ALAC"
                        ext == "wav" || mime.contains("wav") -> "WAV"
                        ext == "aiff" || ext == "aif" -> "AIFF"
                        ext == "m4a" || mime.contains("mp4") || mime.contains("aac") -> "AAC/M4A"
                        ext == "opus" || mime.contains("opus") -> "OPUS"
                        ext == "ogg" -> "OGG"
                        else -> "MP3"
                    }

                    var sampleRateHz = 44100
                    var bitDepth = if (codec == "FLAC" || codec == "ALAC" || codec == "WAV") 16 else 0
                    var bitrateKbps = 0
                    var detectedAlac = codec == "ALAC"

                    if (inspectedHeaders < 40 || codec == "FLAC" || codec == "ALAC" || codec == "WAV") {
                        inspectedHeaders++
                        val extractor = MediaExtractor()
                        try {
                            extractor.setDataSource(path)
                            if (extractor.trackCount > 0) {
                                val fmt = extractor.getTrackFormat(0)
                                if (fmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                                    sampleRateHz = fmt.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                                }
                                if (fmt.containsKey(MediaFormat.KEY_BIT_RATE)) {
                                    bitrateKbps = fmt.getInteger(MediaFormat.KEY_BIT_RATE) / 1000
                                }
                                val fm = if (fmt.containsKey(MediaFormat.KEY_MIME)) {
                                    fmt.getString(MediaFormat.KEY_MIME).orEmpty()
                                } else {
                                    ""
                                }
                                if (fm.contains("alac", ignoreCase = true)) {
                                    detectedAlac = true
                                    bitDepth = if (sampleRateHz > 48000) 24 else 16
                                }
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
                                    fmt.containsKey(MediaFormat.KEY_PCM_ENCODING)
                                ) {
                                    val enc = fmt.getInteger(MediaFormat.KEY_PCM_ENCODING)
                                    bitDepth = when (enc) {
                                        AudioFormat.ENCODING_PCM_32BIT -> 32
                                        AudioFormat.ENCODING_PCM_FLOAT -> 32
                                        else -> if (sampleRateHz > 48000) 24 else 16
                                    }
                                }
                            }
                        } catch (_: Exception) {
                        } finally {
                            try {
                                extractor.release()
                            } catch (_: Exception) {}
                        }
                    }

                    val finalCodec = if (detectedAlac || (ext == "m4a" && bitDepth >= 16 && bitrateKbps > 500)) {
                        "ALAC"
                    } else {
                        codec
                    }

                    val durationMs = cursor.getLong(durationIdx).coerceAtLeast(0L)
                    if (bitrateKbps <= 0 && durationMs > 0L) {
                        bitrateKbps = ((file.length() * 8L) / durationMs).toInt()
                    }
                    if (finalCodec == "FLAC" && sampleRateHz > 48000 && bitDepth < 24) {
                        bitDepth = 24
                    }

                    val title = cursor.getString(titleIdx)?.trim()
                        ?.takeIf { it.isNotEmpty() && !it.equals("<unknown>", ignoreCase = true) }
                        ?: file.nameWithoutExtension
                    val artist = cursor.getString(artistIdx)?.trim()
                        ?.takeIf { it.isNotEmpty() && !it.equals("<unknown>", ignoreCase = true) }
                        ?: "Artis Lokal"
                    val album = cursor.getString(albumIdx)?.trim()
                        ?.takeIf { it.isNotEmpty() && !it.equals("<unknown>", ignoreCase = true) }
                        ?: "File Perangkat"

                    results.add(
                        mapOf(
                            "id" to "local_$id",
                            "title" to title,
                            "artist" to artist,
                            "album" to album,
                            "durationSeconds" to (durationMs / 1000L).toInt(),
                            "path" to path,
                            "codec" to finalCodec,
                            "sampleRateHz" to sampleRateHz,
                            "bitDepth" to bitDepth,
                            "bitrateKbps" to bitrateKbps,
                        )
                    )
                }
            }
        } catch (_: Exception) {
        }
        return results
    }

    private fun ensureNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return

        val updatesChannel = NotificationChannel(
            NOTIF_CHANNEL_UPDATES,
            "Pembaruan & Pengumuman Archys",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Notifikasi rilis APK baru dan pengumuman penting Archys."
            enableLights(true)
            enableVibration(true)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            setShowBadge(true)
        }

        val socialChannel = NotificationChannel(
            NOTIF_CHANNEL_SOCIAL,
            "Dengar Bersama & Sosial",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Undangan ruang Dengar Bersama dan pesan obrolan."
            enableLights(true)
            enableVibration(true)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            setShowBadge(true)
        }

        try {
            nm.createNotificationChannel(updatesChannel)
            nm.createNotificationChannel(socialChannel)
        } catch (_: Exception) {}
    }

    private fun extractNotificationPayload(intent: Intent?): Map<String, Any?>? {
        if (intent == null) return null
        val typeExtra = intent.getStringExtra(EXTRA_NOTIF_TYPE)?.trim().orEmpty()
        if (typeExtra.isNotEmpty()) {
            return mapOf(
                "type" to typeExtra,
                "notificationId" to (intent.getStringExtra(EXTRA_NOTIF_ID) ?: ""),
                "apkUrl" to (intent.getStringExtra(EXTRA_NOTIF_URL) ?: ""),
                "roomCode" to (intent.getStringExtra(EXTRA_NOTIF_ROOM) ?: "")
            )
        }
        val uri = intent.data ?: return null
        if (uri.scheme == "archys") {
            val host = uri.host?.lowercase().orEmpty()
            val code = uri.getQueryParameter("code")?.trim().orEmpty()
            if (host == "room" && code.isNotEmpty()) {
                return mapOf("type" to "room", "roomCode" to code)
            }
            if (host == "sync" && code.isNotEmpty()) {
                return mapOf("type" to "sync", "syncCode" to code)
            }
        }
        return null
    }

    private fun showOsSystemNotification(args: Map<*, *>): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            !isPermissionGranted(Manifest.permission.POST_NOTIFICATIONS)
        ) {
            return false
        }
        if (!NotificationManagerCompat.from(this).areNotificationsEnabled()) {
            return false
        }
        ensureNotificationChannels()

        val title = (args["title"] as? String)?.trim()?.take(120)?.ifBlank { "Archys" } ?: "Archys"
        val body = (args["body"] as? String)?.trim()?.take(800).orEmpty()
        val type = (args["type"] as? String)?.trim()?.take(32)?.ifBlank { "announcement" } ?: "announcement"
        val notifIdStr = (args["notificationId"] as? String)?.trim()?.take(64).orEmpty()
        val apkUrl = (args["apkUrl"] as? String)?.trim()?.take(600).orEmpty()
        val roomCode = (args["roomCode"] as? String)?.trim()?.take(16).orEmpty()
        val channelKey = (args["channelKey"] as? String)?.trim()?.lowercase() ?: "updates"
        val channelId = if (channelKey == "social" || type == "room") {
            NOTIF_CHANNEL_SOCIAL
        } else {
            NOTIF_CHANNEL_UPDATES
        }

        val intId = ((args["id"] as? Number)?.toInt() ?: (notifIdStr.hashCode() and 0x7fffffff))
            .let { if (it == 0) (System.currentTimeMillis() and 0x7fffffff).toInt() else it }

        val tapIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_NOTIF_TYPE, type)
            putExtra(EXTRA_NOTIF_ID, notifIdStr)
            putExtra(EXTRA_NOTIF_URL, apkUrl)
            putExtra(EXTRA_NOTIF_ROOM, roomCode)
        }
        val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getActivity(this, intId, tapIntent, piFlags)

        val builder = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(R.drawable.ic_stat_archys)
            .setContentTitle(title)
            .setContentText(if (body.isNotEmpty()) body else title)
            .setStyle(NotificationCompat.BigTextStyle().bigText(if (body.isNotEmpty()) body else title))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(if (type == "room") NotificationCompat.CATEGORY_SOCIAL else NotificationCompat.CATEGORY_RECOMMENDATION)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)

        if (apkUrl.isNotEmpty() || type == "update") {
            builder.addAction(0, "Perbarui", pendingIntent)
        } else if (roomCode.isNotEmpty()) {
            builder.addAction(0, "Gabung Ruang", pendingIntent)
        }

        return try {
            NotificationManagerCompat.from(this).notify(intId, builder.build())
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun collectStatuses(): Map<String, Any> {
        val notificationsGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            isPermissionGranted(Manifest.permission.POST_NOTIFICATIONS)
        } else {
            NotificationManagerCompat.from(this).areNotificationsEnabled()
        }
        val bluetoothGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            isPermissionGranted(Manifest.permission.BLUETOOTH_CONNECT)
        } else {
            true
        }
        val microphoneGranted = isPermissionGranted(Manifest.permission.RECORD_AUDIO)
        val overlayGranted = getOverlayController(this).canDrawOverlays()
        val mediaAudioGranted = isMediaAudioGranted()

        return mapOf(
            "notificationsGranted" to notificationsGranted,
            "batteryOptimizationIgnored" to isBatteryOptimizationIgnored(),
            "bluetoothGranted" to bluetoothGranted,
            "microphoneGranted" to microphoneGranted,
            "overlayGranted" to overlayGranted,
            "mediaAudioGranted" to mediaAudioGranted,
            "sdkInt" to Build.VERSION.SDK_INT
        )
    }
}
