package com.example.counter

import com.google.android.gms.tasks.Tasks
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import java.util.concurrent.TimeUnit

/** Included only in explicitly selected backup-channel builds. */
internal object LifeOsFcmProvider {
    const val enabled = true
    fun token(): String? = try {
        Tasks.await(FirebaseMessaging.getInstance().token, 8, TimeUnit.SECONDS)
    } catch (_: Exception) { null }
}

class LifeOsSyncMessagingService : FirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        if (message.data["lifeos_sync"] == "1") LifeOsBackgroundSync.enqueue(applicationContext)
    }
    override fun onNewToken(token: String) {
        LifeOsBackgroundSync.invalidateRegistration(applicationContext, "fcm")
    }
    override fun onDeletedMessages() {
        LifeOsBackgroundSync.enqueue(applicationContext)
    }
}
