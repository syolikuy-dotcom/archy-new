package com.lunarellys.music

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.media.AudioManager
import android.os.Build
import android.os.SystemClock
import android.view.KeyEvent
import android.widget.RemoteViews
import java.util.concurrent.atomic.AtomicBoolean

abstract class ArchysBaseMusicWidgetProvider(
    private val layoutResId: Int,
    private val supportsLyrics: Boolean,
    private val supportsProgress: Boolean,
    private val supportsPrev: Boolean,
    private val supportsNext: Boolean,
    private val artworkCornerDp: Float
) : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        ArchysMusicWidgetHelper.installStoreHooks(context.applicationContext)
        for (appWidgetId in appWidgetIds) {
            val views = ArchysMusicWidgetHelper.buildRemoteViews(
                context = context,
                layoutResId = layoutResId,
                supportsLyrics = supportsLyrics,
                supportsProgress = supportsProgress,
                supportsPrev = supportsPrev,
                supportsNext = supportsNext,
                artworkCornerDp = artworkCornerDp
            )
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val appCtx = context.applicationContext
        ArchysMusicWidgetHelper.installStoreHooks(appCtx)
        when (intent.action) {
            ArchysMusicWidgetHelper.ACTION_TOGGLE -> {
                ArchysMusicWidgetHelper.handleControlAction(appCtx, "toggle")
            }
            ArchysMusicWidgetHelper.ACTION_NEXT -> {
                ArchysMusicWidgetHelper.handleControlAction(appCtx, "next")
            }
            ArchysMusicWidgetHelper.ACTION_PREV -> {
                ArchysMusicWidgetHelper.handleControlAction(appCtx, "prev")
            }
            ArchysMusicWidgetHelper.ACTION_REFRESH -> {
                ArchysMusicWidgetHelper.updateAllWidgets(appCtx)
            }
        }
    }
}

class ArchysWidget4x2Provider : ArchysBaseMusicWidgetProvider(
    layoutResId = R.layout.archys_widget_4x2,
    supportsLyrics = true,
    supportsProgress = true,
    supportsPrev = true,
    supportsNext = true,
    artworkCornerDp = 14f
)

class ArchysWidget2x2Provider : ArchysBaseMusicWidgetProvider(
    layoutResId = R.layout.archys_widget_2x2,
    supportsLyrics = false,
    supportsProgress = false,
    supportsPrev = false,
    supportsNext = true,
    artworkCornerDp = 12f
)

class ArchysWidget4x1Provider : ArchysBaseMusicWidgetProvider(
    layoutResId = R.layout.archys_widget_4x1,
    supportsLyrics = false,
    supportsProgress = true,
    supportsPrev = true,
    supportsNext = true,
    artworkCornerDp = 10f
)

class ArchysWidget2x4Provider : ArchysBaseMusicWidgetProvider(
    layoutResId = R.layout.archys_widget_2x4,
    supportsLyrics = true,
    supportsProgress = true,
    supportsPrev = true,
    supportsNext = true,
    artworkCornerDp = 18f
)

class ArchysWidget1x1Provider : ArchysBaseMusicWidgetProvider(
    layoutResId = R.layout.archys_widget_1x1,
    supportsLyrics = false,
    supportsProgress = false,
    supportsPrev = false,
    supportsNext = false,
    artworkCornerDp = 14f
)

object ArchysMusicWidgetHelper {
    const val ACTION_TOGGLE = "com.lunarellys.music.widget.ACTION_TOGGLE"
    const val ACTION_NEXT = "com.lunarellys.music.widget.ACTION_NEXT"
    const val ACTION_PREV = "com.lunarellys.music.widget.ACTION_PREV"
    const val ACTION_REFRESH = "com.lunarellys.music.widget.ACTION_REFRESH"
    const val EXTRA_OPEN_PLAYER = "archys_open_now_playing"

    private const val PREFS_NAME = "archys_widget_snapshot"
    private val hooksInstalled = AtomicBoolean(false)

    private val providerClasses = listOf(
        ArchysWidget4x2Provider::class.java,
        ArchysWidget2x2Provider::class.java,
        ArchysWidget4x1Provider::class.java,
        ArchysWidget2x4Provider::class.java,
        ArchysWidget1x1Provider::class.java
    )

    private data class WidgetSnapshot(
        val hasTrack: Boolean,
        val title: String,
        val artist: String,
        val artUrl: String,
        val lyricLine: String,
        val isPlaying: Boolean,
        val progressThousandths: Int
    )

    fun installStoreHooks(appContext: Context) {
        val ctx = appContext.applicationContext
        if (!hooksInstalled.compareAndSet(false, true)) return
        ArchysMediaOverlayStore.addStateListener { st ->
            saveSnapshot(ctx, st)
            updateAllWidgets(ctx)
        }
        ArchysMediaOverlayStore.addArtListener { url, _ ->
            if (ArchysMediaOverlayStore.state.artUrl == url) {
                updateAllWidgets(ctx)
            }
        }
    }

    fun providerForSize(sizeKey: String): Class<out AppWidgetProvider> {
        return when (sizeKey.lowercase().trim()) {
            "2x2" -> ArchysWidget2x2Provider::class.java
            "4x1" -> ArchysWidget4x1Provider::class.java
            "2x4" -> ArchysWidget2x4Provider::class.java
            "1x1" -> ArchysWidget1x1Provider::class.java
            else -> ArchysWidget4x2Provider::class.java
        }
    }

    fun requestPinWidget(context: Context, sizeKey: String): Map<String, Any> {
        installStoreHooks(context.applicationContext)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return mapOf("supported" to false, "requested" to false)
        }
        val mgr = AppWidgetManager.getInstance(context)
        val supported = try {
            mgr.isRequestPinAppWidgetSupported
        } catch (_: Exception) {
            false
        }
        if (!supported) {
            return mapOf("supported" to false, "requested" to false)
        }
        val cls = providerForSize(sizeKey)
        val provider = ComponentName(context, cls)
        val callbackIntent = Intent(context, cls).apply { action = ACTION_REFRESH }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val successCallback = PendingIntent.getBroadcast(
            context,
            cls.simpleName.hashCode(),
            callbackIntent,
            flags
        )
        val requested = try {
            mgr.requestPinAppWidget(provider, null, successCallback)
        } catch (_: Exception) {
            false
        }
        return mapOf(
            "supported" to true,
            "requested" to requested
        )
    }

    fun handleControlAction(context: Context, action: String) {
        val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        val keyCode = when (action) {
            "toggle" -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
            "next" -> KeyEvent.KEYCODE_MEDIA_NEXT
            "prev" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
            else -> null
        }

        // Dispatch via Android MediaSession media button when Flutter UI is backgrounded,
        // and directly invoke active Flutter actionListener when running.
        if (ArchysMediaOverlayStore.actionListener != null) {
            ArchysMediaOverlayStore.dispatchAction(action)
        } else if (am != null && keyCode != null) {
            val now = SystemClock.uptimeMillis()
            am.dispatchMediaKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0))
            am.dispatchMediaKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_UP, keyCode, 0))
            if (action == "toggle") {
                val prev = readSnapshot(context)
                saveRawToggle(context, !prev.isPlaying)
            }
        }
        updateAllWidgets(context)
    }

    fun updateAllWidgets(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        for (cls in providerClasses) {
            val ids = try {
                mgr.getAppWidgetIds(ComponentName(context, cls))
            } catch (_: Exception) {
                IntArray(0)
            }
            if (ids.isEmpty()) continue
            val (layoutId, lyrics, progress, prev, next, corner) = when (cls) {
                ArchysWidget4x2Provider::class.java -> WidgetLayoutSpec(R.layout.archys_widget_4x2, true, true, true, true, 14f)
                ArchysWidget2x2Provider::class.java -> WidgetLayoutSpec(R.layout.archys_widget_2x2, false, false, false, true, 12f)
                ArchysWidget4x1Provider::class.java -> WidgetLayoutSpec(R.layout.archys_widget_4x1, false, true, true, true, 10f)
                ArchysWidget2x4Provider::class.java -> WidgetLayoutSpec(R.layout.archys_widget_2x4, true, true, true, true, 18f)
                else -> WidgetLayoutSpec(R.layout.archys_widget_1x1, false, false, false, false, 14f)
            }
            for (id in ids) {
                val views = buildRemoteViews(
                    context = context,
                    layoutResId = layoutId,
                    supportsLyrics = lyrics,
                    supportsProgress = progress,
                    supportsPrev = prev,
                    supportsNext = next,
                    artworkCornerDp = corner
                )
                mgr.updateAppWidget(id, views)
            }
        }
    }

    private data class WidgetLayoutSpec(
        val layoutResId: Int,
        val supportsLyrics: Boolean,
        val supportsProgress: Boolean,
        val supportsPrev: Boolean,
        val supportsNext: Boolean,
        val artworkCornerDp: Float
    )

    fun buildRemoteViews(
        context: Context,
        layoutResId: Int,
        supportsLyrics: Boolean,
        supportsProgress: Boolean,
        supportsPrev: Boolean,
        supportsNext: Boolean,
        artworkCornerDp: Float
    ): RemoteViews {
        val snap = readSnapshot(context)
        val views = RemoteViews(context.packageName, layoutResId)

        if (layoutResId != R.layout.archys_widget_1x1) {
            views.setTextViewText(R.id.widget_title, snap.title)
            views.setTextViewText(
                R.id.widget_artist,
                if (snap.artist.isNotBlank()) snap.artist else "Ketuk untuk membuka Archys"
            )
        }

        if (supportsLyrics) {
            views.setTextViewText(
                R.id.widget_lyric,
                snap.lyricLine.ifBlank {
                    if (snap.hasTrack) "Ketuk untuk membuka pemutar & lirik" else "Siap memutar musik"
                }
            )
        }

        if (supportsProgress) {
            views.setProgressBar(R.id.widget_progress, 1000, snap.progressThousandths, false)
        }

        val cachedArt = ArchysMediaOverlayStore.getCachedBitmap(snap.artUrl)
        if (cachedArt != null && !cachedArt.isRecycled) {
            val rounded = roundedCornerBitmap(context, cachedArt, artworkCornerDp)
            views.setImageViewBitmap(R.id.widget_artwork, rounded)
        } else {
            views.setImageViewResource(R.id.widget_artwork, R.drawable.ic_stat_archys)
            if (snap.artUrl.isNotBlank()) {
                ArchysMediaOverlayStore.preloadArtwork(snap.artUrl)
            }
        }

        views.setImageViewResource(
            R.id.widget_btn_play,
            if (snap.isPlaying) R.drawable.ic_widget_pause else R.drawable.ic_widget_play
        )

        views.setOnClickPendingIntent(R.id.widget_root, pendingOpenAppIntent(context))
        views.setOnClickPendingIntent(R.id.widget_artwork, pendingOpenAppIntent(context))
        views.setOnClickPendingIntent(
            R.id.widget_btn_play,
            pendingActionBroadcast(context, ACTION_TOGGLE, 101)
        )
        if (supportsPrev) {
            views.setOnClickPendingIntent(
                R.id.widget_btn_prev,
                pendingActionBroadcast(context, ACTION_PREV, 102)
            )
        }
        if (supportsNext) {
            views.setOnClickPendingIntent(
                R.id.widget_btn_next,
                pendingActionBroadcast(context, ACTION_NEXT, 103)
            )
        }
        return views
    }

    private fun pendingOpenAppIntent(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(EXTRA_OPEN_PLAYER, true)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getActivity(context, 100, intent, flags)
    }

    private fun pendingActionBroadcast(
        context: Context,
        action: String,
        requestCode: Int
    ): PendingIntent {
        val intent = Intent(context, ArchysWidget4x2Provider::class.java).apply {
            this.action = action
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }

    private fun saveSnapshot(context: Context, st: ArchysPlaybackState) {
        val activeIdx = st.activeLyricIndex()
        val lyricText = if (activeIdx in st.lyrics.indices) {
            st.lyrics[activeIdx].text
        } else {
            ""
        }
        val duration = st.durationMs.coerceAtLeast(0L)
        val pos = st.currentPositionMs().coerceAtLeast(0L)
        val progress = if (duration > 0L) ((pos * 1000L) / duration).toInt().coerceIn(0, 1000) else 0

        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
            .putBoolean("hasTrack", st.hasTrack)
            .putString("title", st.title.ifBlank { "Archys" })
            .putString("artist", st.artist)
            .putString("artUrl", st.artUrl)
            .putString("lyricLine", lyricText)
            .putBoolean("isPlaying", st.isPlaying)
            .putInt("progress", progress)
            .apply()
    }

    private fun saveRawToggle(context: Context, playing: Boolean) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
            .putBoolean("isPlaying", playing)
            .apply()
    }

    private fun readSnapshot(context: Context): WidgetSnapshot {
        val store = ArchysMediaOverlayStore.state
        if (store.hasTrack || store.title != "Archys" || store.artUrl.isNotBlank()) {
            val activeIdx = store.activeLyricIndex()
            val lyricText = if (activeIdx in store.lyrics.indices) {
                store.lyrics[activeIdx].text
            } else {
                ""
            }
            val dur = store.durationMs.coerceAtLeast(0L)
            val pos = store.currentPositionMs().coerceAtLeast(0L)
            val prog = if (dur > 0L) ((pos * 1000L) / dur).toInt().coerceIn(0, 1000) else 0
            return WidgetSnapshot(
                hasTrack = store.hasTrack,
                title = store.title.ifBlank { "Archys" },
                artist = store.artist,
                artUrl = store.artUrl,
                lyricLine = lyricText,
                isPlaying = store.isPlaying,
                progressThousandths = prog
            )
        }
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return WidgetSnapshot(
            hasTrack = prefs.getBoolean("hasTrack", false),
            title = prefs.getString("title", "Archys") ?: "Archys",
            artist = prefs.getString("artist", "Siap memutar musik") ?: "Siap memutar musik",
            artUrl = prefs.getString("artUrl", "") ?: "",
            lyricLine = prefs.getString("lyricLine", "") ?: "",
            isPlaying = prefs.getBoolean("isPlaying", false),
            progressThousandths = prefs.getInt("progress", 0)
        )
    }

    private fun dpToPx(context: Context, dp: Float): Float =
        dp * context.resources.displayMetrics.density

    private fun roundedCornerBitmap(
        context: Context,
        source: Bitmap,
        cornerDp: Float
    ): Bitmap {
        val size = minOf(source.width, source.height).coerceAtLeast(1)
        val xOff = (source.width - size) / 2
        val yOff = (source.height - size) / 2
        val square = if (xOff == 0 && yOff == 0 && source.width == source.height) {
            source
        } else {
            Bitmap.createBitmap(source, xOff, yOff, size, size)
        }
        val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = BitmapShader(square, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
        }
        val radiusPx = (size.toFloat() * (cornerDp / 64f)).coerceAtLeast(dpToPx(context, cornerDp) * 0.5f)
        canvas.drawRoundRect(
            RectF(0f, 0f, size.toFloat(), size.toFloat()),
            radiusPx,
            radiusPx,
            paint
        )
        return out
    }
}
