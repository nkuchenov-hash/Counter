package com.example.counter

import android.app.Service
import android.content.Intent
import android.os.IBinder

/** Default build has no Firebase SDK, token request or active receiver. */
internal object LifeOsFcmProvider {
    const val enabled = false
    fun token(): String? = null
}

/** Disabled by manifest; keeps the common component declaration valid. */
class LifeOsSyncMessagingService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null
}
