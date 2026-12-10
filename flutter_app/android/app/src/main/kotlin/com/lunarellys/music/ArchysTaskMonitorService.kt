package com.lunarellys.music

import android.app.Service
import android.content.Intent
import android.os.IBinder

/**
 * Lightweight background task-lifecycle observer so "Berhenti saat aplikasi ditutup"
 * receives true Android Service.onTaskRemoved callbacks when the user swipes Archys from Recents.
 */
class ArchysTaskMonitorService : Service() {
    companion object {
        @Volatile
        var stopOnCloseEnabled: Boolean = false

        @Volatile
        var onTaskRemovedCallback: (() -> Unit)? = null
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        return START_NOT_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        if (stopOnCloseEnabled) {
            try {
                onTaskRemovedCallback?.invoke()
            } catch (_: Exception) {}
            try {
                stopService(Intent(applicationContext, com.ryanheise.audioservice.AudioService::class.java))
            } catch (_: Exception) {}
        }
        stopSelf()
        super.onTaskRemoved(rootIntent)
    }
}
