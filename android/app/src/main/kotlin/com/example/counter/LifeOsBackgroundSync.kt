package com.example.counter

import android.app.Application
import android.content.Context
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import android.util.AtomicFile
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import androidx.work.workDataOf
import ru.rustore.sdk.pushclient.RuStorePushClient
import ru.rustore.sdk.pushclient.messaging.model.RemoteMessage
import ru.rustore.sdk.pushclient.messaging.service.RuStoreMessagingService
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URI
import java.net.URL
import java.net.URLEncoder
import java.util.UUID
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicReference
import java.util.concurrent.TimeUnit
import java.util.concurrent.locks.ReentrantLock

class LifeOsSyncApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        if (packageManager.hasSystemFeature(PackageManager.FEATURE_WATCH)) return
        val project = LifeOsRuStoreProvider.project(this)
        if (project.isNotBlank()) {
            try {
                RuStorePushClient.init(application = this, projectId = project)
            } catch (_: Exception) {
                // Optional transport failure cannot block app startup.
            }
        }
    }
}

internal object LifeOsRuStoreProvider {
    fun project(context: Context): String = try {
        context.packageManager.getApplicationInfo(
            context.packageName, PackageManager.GET_META_DATA
        ).metaData?.getString("lifeos.sync.rustore_project").orEmpty()
    } catch (_: Exception) { "" }

    fun token(context: Context): String? {
        if (project(context).isBlank()) return null
        val latch = CountDownLatch(1)
        val token = AtomicReference<String?>()
        return try {
            RuStorePushClient.getToken()
                .addOnSuccessListener { value -> token.set(value); latch.countDown() }
                .addOnFailureListener { latch.countDown() }
            if (latch.await(8, TimeUnit.SECONDS)) token.get() else null
        } catch (_: Exception) { null }
    }
}

/**
 * Transport-only background inbox. PocketBase stays authoritative; only Brain
 * may publish this data into Flutter state. The file is atomically replaced
 * with a complete data snapshot and its matching journal cursor.
 */
object LifeOsBackgroundSync {
    private const val CHANNEL = "counter/background_sync"
    private const val PREFS = "lifeos_background_sync_v1"
    private const val ONCE = "lifeos.sync.inbound"
    private const val PERIODIC = "lifeos.sync.fallback"
    private const val MAX_SNAPSHOT_BYTES = 64 * 1024 * 1024
    private val lock = Any()
    internal val workerLock = ReentrantLock()
    internal val domains = listOf("categories", "tags", "plans", "records", "profiles")
    internal val rowId = Regex("^[a-z0-9]{15}$")
    @Volatile private var foreground = false
    private var attachedActivity: MainActivity? = null
    private var channel: MethodChannel? = null
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()

    internal data class Session(
        val owner: String, val base: String, val generation: String,
        val installation: String, val token: String, val legacyOwner: String,
    )
    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun file(context: Context, staging: Boolean = false) =
        AtomicFile(File(context.noBackupFilesDir,
            if (staging) "lifeos-inbound-staging-v1.json" else "lifeos-inbound-snapshot-v1.json"))

    private fun supported(context: Context): Boolean =
        !context.packageManager.hasSystemFeature(PackageManager.FEATURE_WATCH)

    private fun validBase(value: String): Boolean = try {
        val uri = URI(value)
        uri.scheme == "https" && !uri.host.isNullOrEmpty() &&
            uri.userInfo == null && uri.query == null && uri.fragment == null &&
            (uri.path.isNullOrEmpty() || uri.path == "/")
    } catch (_: Exception) { false }

    internal fun session(context: Context): Session? = synchronized(lock) {
        try {
            val p = prefs(context)
            val owner = p.getString("owner", "").orEmpty()
            val base = p.getString("base", "").orEmpty()
            val generation = p.getString("generation", "").orEmpty()
            val installation = p.getString("installation", "").orEmpty()
            // PocketBase Dart SDK 0.23.3 AsyncAuthStore uses "token"/"model".
            // Do not copy the existing auth token into a second store.
            val raw = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .getString("flutter.pb_auth", null) ?: return@synchronized null
            val auth = JSONObject(raw)
            val model = auth.optJSONObject("model") ?: return@synchronized null
            val token = auth.optString("token")
            if (!supported(context) || !rowId.matches(owner) || !validBase(base) ||
                generation.isEmpty() || installation.isEmpty() || token.isEmpty() ||
                model.optString("id") != owner) return@synchronized null
            Session(owner, base, generation, installation, token, model.optString("user_id"))
        } catch (_: Exception) { null }
    }

    internal fun isCurrent(context: Context, expected: Session): Boolean {
        val current = session(context) ?: return false
        // Token refresh within this same signed-in session is fine, but an
        // old worker can never publish data after logout/account replacement.
        return current.owner == expected.owner && current.base == expected.base &&
            current.generation == expected.generation
    }

    private fun configure(context: Context, owner: String, base: String) {
        if (!supported(context) || !rowId.matches(owner) || !validBase(base)) return
        val changed = synchronized(lock) {
            val p = prefs(context)
            val cleanBase = base.trimEnd('/')
            val different = p.getString("owner", "") != owner ||
                p.getString("base", "") != cleanBase ||
                p.getString("generation", "").isNullOrEmpty()
            if (different) {
                val installation = p.getString("installation", null) ?: UUID.randomUUID().toString()
                p.edit().putString("owner", owner).putString("base", cleanBase)
                    .putString("installation", installation)
                    .putString("generation", UUID.randomUUID().toString())
                    .remove("registeredToken").remove("registeredAt")
                    .remove("registeredToken_rustore").remove("registeredAt_rustore")
                    .remove("registeredToken_fcm").remove("registeredAt_fcm")
                    .remove("verifiedEpoch").remove("verifiedHead").remove("verifiedAt")
                    .putLong("hint", 0).putLong("handledHint", 0).commit()
                file(context).delete()
                file(context, staging = true).delete()
            }
            different
        }
        // A periodic job is the OS-supported safety fallback, not the live
        // delivery mechanism. RuStore or optional FCM hints enqueue the same work.
        val periodic = PeriodicWorkRequestBuilder<LifeOsSyncWorker>(15, TimeUnit.MINUTES)
            .setConstraints(constraints()).setBackoffCriteria(
                BackoffPolicy.EXPONENTIAL, 15, TimeUnit.SECONDS).build()
        WorkManager.getInstance(context).enqueueUniquePeriodicWork(
            PERIODIC, ExistingPeriodicWorkPolicy.KEEP, periodic)
        if (changed || !file(context).baseFile.exists()) enqueue(context, force = true)
    }

    private fun constraints() = Constraints.Builder()
        .setRequiredNetworkType(NetworkType.CONNECTED).build()

    fun setForeground(context: Context, value: Boolean) {
        foreground = value
        if (!value) io.execute { enqueue(context.applicationContext, force = true) }
    }

    fun enqueue(context: Context, force: Boolean = false) {
        if ((!force && foreground) || !supported(context)) return
        val sequence = synchronized(lock) {
            val p = prefs(context)
            if (p.getString("owner", "").isNullOrEmpty()) return
            val next = p.getLong("hint", 0) + 1
            if (!p.edit().putLong("hint", next).commit()) return
            next
        }
        val work = OneTimeWorkRequestBuilder<LifeOsSyncWorker>()
            .setInputData(workDataOf("hint" to sequence))
            .setConstraints(constraints())
            .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 15, TimeUnit.SECONDS)
            .build()
        // Serialize hints, and let already-handled queued hints exit without
        // network work. A hint arriving during a running job is not discarded.
        WorkManager.getInstance(context).enqueueUniqueWork(
            ONCE, ExistingWorkPolicy.APPEND_OR_REPLACE, work)
    }

    internal fun handled(context: Context, sequence: Long): Boolean =
        sequence > 0 && prefs(context).getLong("handledHint", 0) >= sequence

    internal fun currentHint(context: Context): Long = prefs(context).getLong("hint", 0)

    internal fun markHandled(context: Context, expected: Session, sequence: Long) {
        synchronized(lock) {
            if (isCurrent(context, expected)) {
                val p = prefs(context)
                p.edit().putLong("handledHint", maxOf(sequence, p.getLong("handledHint", 0))).commit()
            }
        }
    }

    internal fun invalidateRegistration(context: Context, provider: String) {
        if (provider !in listOf("rustore", "fcm")) return
        synchronized(lock) {
            prefs(context).edit().remove("registeredToken_" + provider)
                .remove("registeredAt_" + provider).commit()
        }
        enqueue(context, force = true)
    }

    internal fun read(context: Context, owner: String, staging: Boolean = false): String? =
        synchronized(lock) {
            val current = session(context) ?: return@synchronized null
            if (current.owner != owner) return@synchronized null
            try {
                val f = file(context, staging)
                if (f.baseFile.length() > MAX_SNAPSHOT_BYTES) return@synchronized null
                val bytes = f.readFully()
                if (bytes.size > MAX_SNAPSHOT_BYTES) return@synchronized null
                val value = JSONObject(bytes.toString(Charsets.UTF_8))
                if (value.optInt("version") != 1 || value.optString("owner") != owner ||
                    value.optString("base") != current.base ||
                    value.optString("generation") != current.generation) return@synchronized null
                if (!staging) {
                    // A no-change verification refreshes only this exact
                    // immutable data+cursor's verification timestamp.
                    val p = prefs(context)
                    if (p.getString("verifiedEpoch", "") == value.optString("epoch") &&
                        p.getLong("verifiedHead", -1) == value.optLong("head", -2)) {
                        value.put("capturedAt", maxOf(value.optLong("capturedAt", 0),
                            p.getLong("verifiedAt", 0)))
                    }
                }
                value.toString()
            } catch (_: Exception) { null }
        }

    internal fun markVerified(context: Context, expected: Session, value: JSONObject) {
        synchronized(lock) {
            if (!isCurrent(context, expected)) return
            prefs(context).edit().putString("verifiedEpoch", value.getString("epoch"))
                .putLong("verifiedHead", value.getLong("head"))
                .putLong("verifiedAt", System.currentTimeMillis()).commit()
        }
        main.post { channel?.invokeMethod("snapshotReady", null) }
    }

    internal fun persist(context: Context, expected: Session, value: JSONObject,
        staging: Boolean = false): Boolean {
        val encoded = value.toString().toByteArray(Charsets.UTF_8)
        if (encoded.size > MAX_SNAPSHOT_BYTES) throw IOException("snapshot_size_limit")
        synchronized(lock) {
            if (!isCurrent(context, expected)) return false
            val f = file(context, staging)
            val stream = f.startWrite()
            try {
                stream.write(encoded)
                f.finishWrite(stream)
            } catch (e: Exception) {
                f.failWrite(stream)
                throw e
            }
            if (!staging) file(context, staging = true).delete()
        }
        return true
    }

    internal fun registerIfNeeded(context: Context, expected: Session, api: SyncHttp) {
        // Each token is bound separately; RuStore is tried first. FCM is
        // absent entirely in the default build. Registration never gates
        // publishing the already verified local data snapshot.
        val providers = listOf(
            "rustore" to { LifeOsRuStoreProvider.token(context) },
            "fcm" to { LifeOsFcmProvider.token() }
        )
        for ((provider, obtainToken) in providers) {
            try {
                if (!isCurrent(context, expected)) return
                val p = prefs(context)
                val tokenKey = "registeredToken_" + provider
                val timeKey = "registeredAt_" + provider
                if (provider == "fcm" && !LifeOsFcmProvider.enabled) {
                    if (p.contains(tokenKey)) {
                        api.post("/api/lifeos/sync/push/unregister", JSONObject()
                            .put("installation", expected.installation).put("provider", provider))
                        p.edit().remove(tokenKey).remove(timeKey).commit()
                    }
                    continue
                }
                if (p.contains(tokenKey) &&
                    System.currentTimeMillis() - p.getLong(timeKey, 0) < 12 * 3600_000L) continue
                val token = obtainToken() ?: continue
                if (!isCurrent(context, expected)) return
                api.post("/api/lifeos/sync/push/register", JSONObject()
                    .put("installation", expected.installation).put("provider", provider)
                    .put("token", token))
                synchronized(lock) {
                    if (isCurrent(context, expected)) {
                        p.edit().putString(tokenKey, token)
                            .putLong(timeKey, System.currentTimeMillis()).commit()
                    }
                }
            } catch (_: Exception) {
                // A failed provider cannot prevent the next provider or
                // ordinary journal recovery.
            }
        }
    }

    private fun stop(context: Context, expectedOwner: String) {
        val previous = synchronized(lock) {
            val p = prefs(context)
            val boundOwner = p.getString("owner", "").orEmpty()
            // Delayed sign-out callbacks must not clear a newly bound account.
            if (expectedOwner.isNotEmpty() && boundOwner != expectedOwner) return
            if (expectedOwner.isEmpty() && session(context) != null) return
            val old = session(context)
            p.edit().remove("owner").remove("base").remove("generation")
                .remove("registeredToken").remove("registeredAt")
                    .remove("registeredToken_rustore").remove("registeredAt_rustore")
                    .remove("registeredToken_fcm").remove("registeredAt_fcm")
                .remove("verifiedEpoch").remove("verifiedHead").remove("verifiedAt")
                .remove("hint").remove("handledHint").commit()
            file(context).delete()
            file(context, staging = true).delete()
            old
        }
        WorkManager.getInstance(context).cancelUniqueWork(ONCE)
        WorkManager.getInstance(context).cancelUniqueWork(PERIODIC)
        if (previous != null) {
            try {
                SyncHttp(previous).post("/api/lifeos/sync/push/unregister",
                    JSONObject().put("installation", previous.installation))
            } catch (_: Exception) { /* binding expires if offline */ }
        }
    }

    fun attachChannel(activity: MainActivity, messenger: BinaryMessenger) {
        attachedActivity = activity
        channel?.setMethodCallHandler(null)
        channel = MethodChannel(messenger, CHANNEL).also { current ->
            current.setMethodCallHandler { call, result ->
                if (call.method !in listOf("start", "read", "stop")) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val context = activity.applicationContext
                val owner = call.argument<String>("owner").orEmpty()
                val base = call.argument<String>("base").orEmpty()
                io.execute {
                    try {
                        val value: Any? = when (call.method) {
                            "start" -> { configure(context, owner, base); null }
                            "read" -> read(context, owner)
                            else -> { stop(context, owner); null }
                        }
                        main.post { result.success(value) }
                    } catch (_: Exception) {
                        main.post { result.error("background_sync_unavailable", null, null) }
                    }
                }
            }
        }
    }

    fun detachChannel(activity: MainActivity) {
        if (attachedActivity === activity) {
            channel?.setMethodCallHandler(null)
            channel = null
            attachedActivity = null
        }
    }
}

class LifeOsRuStoreMessagingService : RuStoreMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        if (LifeOsRuStoreProvider.project(applicationContext).isNotBlank() &&
            message.data["lifeos_sync"] == "1") {
            LifeOsBackgroundSync.enqueue(applicationContext)
        }
    }
    override fun onNewToken(token: String) {
        LifeOsBackgroundSync.invalidateRegistration(applicationContext, "rustore")
    }
    override fun onDeletedMessages() {
        LifeOsBackgroundSync.enqueue(applicationContext)
    }
}

internal class SyncHttp(private val session: LifeOsBackgroundSync.Session) {
    class Status(val code: Int) : IOException("http_status_" + code)
    private fun encode(value: String) = URLEncoder.encode(value, "UTF-8")
    fun get(path: String, query: Map<String, String> = emptyMap()): JSONObject {
        val suffix = if (query.isEmpty()) "" else "?" + query.entries.joinToString("&") {
            encode(it.key) + "=" + encode(it.value)
        }
        return request("GET", path + suffix, null)
    }
    fun post(path: String, data: JSONObject): JSONObject = request("POST", path, data)

    private fun request(method: String, path: String, data: JSONObject?): JSONObject {
        val connection = URL(session.base + path).openConnection() as HttpURLConnection
        try {
            connection.requestMethod = method
            connection.instanceFollowRedirects = false
            connection.connectTimeout = 5000
            connection.readTimeout = 12000
            connection.setRequestProperty("Authorization", session.token)
            connection.setRequestProperty("Accept", "application/json")
            if (data != null) {
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.use { it.write(data.toString().toByteArray(Charsets.UTF_8)) }
            }
            val status = connection.responseCode
            if (status !in 200..299) throw Status(status)
            val out = ByteArrayOutputStream()
            connection.inputStream.use { input ->
                val buffer = ByteArray(8192)
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    if (out.size() + count > 16 * 1024 * 1024) throw IOException("response_size_limit")
                    out.write(buffer, 0, count)
                }
            }
            return JSONObject(out.toString("UTF-8"))
        } finally { connection.disconnect() }
    }
}

/** No Flutter engine, UI work or independent outbound mutation queue. */
class LifeOsSyncWorker(context: Context, params: WorkerParameters) : Worker(context, params) {
    private data class Event(val revision: Long, val latest: Long,
        val domain: String, val id: String, val action: String)

    override fun doWork(): Result {
        val context = applicationContext
        val requested = inputData.getLong("hint", 0)
        if (LifeOsBackgroundSync.handled(context, requested)) return Result.success()
        val session = LifeOsBackgroundSync.session(context) ?: return Result.success()
        if (!LifeOsBackgroundSync.workerLock.tryLock()) return Result.retry()
        try {
            val startedHint = LifeOsBackgroundSync.currentHint(context)
            val api = SyncHttp(session)
            val staged = LifeOsBackgroundSync.read(context, session.owner, staging = true)
            var snapshot = (staged ?: LifeOsBackgroundSync.read(context, session.owner))
                ?.let { JSONObject(it) }
            val initialEpoch = snapshot?.optString("epoch")
            val initialHead = snapshot?.optLong("head", -1)
            var dirty = false
            var caughtUp = false
            for (pass in 0 until 16) {
                if (isStopped || !LifeOsBackgroundSync.isCurrent(context, session)) return Result.success()
                val query = mutableMapOf<String, String>()
                if (snapshot != null) {
                    query["epoch"] = snapshot.getString("epoch")
                    query["after"] = snapshot.getLong("head").toString()
                }
                val response = api.get("/api/lifeos/sync/delta", query)
                val epoch = response.getString("epoch")
                val head = response.getLong("head")
                val reset = response.getBoolean("reset")
                val events = response.getJSONArray("events")
                require(epoch.isNotEmpty() && head >= 0 && events.length() <= 128)
                if (reset) {
                    require(events.length() == 0)
                    snapshot = baseline(api, session, epoch, head)
                    dirty = true
                    // Verify deltas AFTER the baseline; source writes may
                    // have committed while the baseline was being fetched.
                    continue
                }
                val current = snapshot ?: throw IOException("baseline_required")
                require(current.getString("epoch") == epoch)
                val previous = current.getLong("head")
                require(previous <= head)
                var through = previous
                val effective = mutableListOf<Event>()
                for (i in 0 until events.length()) {
                    val e = events.getJSONObject(i)
                    val revision = e.getLong("revision")
                    val latest = e.getLong("latest")
                    val domain = e.getString("domain")
                    val id = e.getString("recordId")
                    val action = e.getString("action")
                    require(revision == through + 1 && revision <= head &&
                        latest >= revision && latest <= head &&
                        domain in LifeOsBackgroundSync.domains &&
                        LifeOsBackgroundSync.rowId.matches(id) &&
                        action in listOf("upsert", "delete"))
                    through = revision
                    if (latest == revision) effective.add(Event(revision, latest, domain, id, action))
                }
                require(through == head || events.length() > 0)
                if (effective.isNotEmpty()) apply(api, session, current, effective)
                current.put("head", through)
                dirty = dirty || through != previous
                if (through == head) {
                    caughtUp = true
                    break
                }
            }
            val current = snapshot ?: return Result.retry()
            if (!caughtUp) {
                // Progress through a long replay is durable but never visible
                // until the final page. The prior ready file stays untouched.
                if (!LifeOsBackgroundSync.persist(context, session, current, staging = true))
                    return Result.success()
                return Result.retry()
            }
            if (dirty || staged != null || initialEpoch != current.optString("epoch") ||
                initialHead != current.optLong("head")) {
                current.put("capturedAt", System.currentTimeMillis())
                if (!LifeOsBackgroundSync.persist(context, session, current)) return Result.success()
            }
            LifeOsBackgroundSync.markVerified(context, session, current)
            LifeOsBackgroundSync.markHandled(context, session, startedHint)
            LifeOsBackgroundSync.registerIfNeeded(context, session, api)
            return Result.success()
        } catch (e: SyncHttp.Status) {
            // A rejected/missing session is not an empty dataset. Keep the
            // last verified file; the next valid foreground session can retry.
            return if (e.code == 401 || e.code == 403 || e.code == 404) Result.success()
                else Result.retry()
        } catch (_: Exception) {
            return Result.retry()
        } finally { LifeOsBackgroundSync.workerLock.unlock() }
    }

    private fun expand(domain: String): String = when (domain) {
        "plans" -> "tags_link"
        "records" -> "category_link,tags_link"
        else -> ""
    }

    private fun checkRow(domain: String, session: LifeOsBackgroundSync.Session, row: JSONObject) {
        require(LifeOsBackgroundSync.rowId.matches(row.getString("id")))
        if (domain == "profiles") require(row.getString("id") == session.owner)
        else require(row.optString("user_id") == session.owner)
    }

    private fun filterOwner(session: LifeOsBackgroundSync.Session): String {
        // Old UUID owners are not silently dropped: a baseline encountering
        // one fails closed until migration preflight establishes canonical IDs.
        val legacy = session.legacyOwner
        return if (legacy.isNotEmpty() && legacy != session.owner &&
            Regex("^[A-Za-z0-9_-]{1,80}$").matches(legacy)) {
            "(user_id = \"" + session.owner + "\" || user_id = \"" + legacy + "\")"
        } else "user_id = \"" + session.owner + "\""
    }

    private fun listRows(api: SyncHttp, domain: String, filter: String, size: Int): JSONArray {
        val query = mutableMapOf("page" to "1", "perPage" to size.toString(),
            "sort" to "id", "filter" to filter, "skipTotal" to "1")
        val expansion = expand(domain)
        if (expansion.isNotEmpty()) query["expand"] = expansion
        return api.get("/api/collections/" + domain + "/records", query).getJSONArray("items")
    }

    private fun profile(api: SyncHttp, session: LifeOsBackgroundSync.Session): JSONObject =
        api.get("/api/collections/profiles/records/" + session.owner).also {
            checkRow("profiles", session, it)
        }

    private fun baseline(api: SyncHttp, session: LifeOsBackgroundSync.Session,
        epoch: String, head: Long): JSONObject {
        val domains = JSONObject()
        domains.put("profiles", JSONObject().put(session.owner, profile(api, session)))
        for (domain in LifeOsBackgroundSync.domains.filter { it != "profiles" }) {
            val rows = JSONObject()
            var last = ""
            // Keyset pagination prevents a concurrent insert/delete from
            // shifting an offset and silently skipping an unchanged row.
            while (true) {
                if (isStopped) throw IOException("stopped")
                val filter = filterOwner(session) +
                    (if (last.isEmpty()) "" else " && id > \"" + last + "\"")
                val page = listRows(api, domain, filter, 100)
                for (i in 0 until page.length()) {
                    val row = page.getJSONObject(i)
                    checkRow(domain, session, row)
                    val id = row.getString("id")
                    require(id > last && !rows.has(id))
                    rows.put(id, row)
                    last = id
                }
                if (page.length() < 100) break
                if (rows.length() > 200000) throw IOException("snapshot_row_limit")
            }
            domains.put(domain, rows)
        }
        profile(api, session) // verify protected empty-list responses
        return JSONObject().put("version", 1).put("owner", session.owner)
            .put("base", session.base).put("generation", session.generation)
            .put("epoch", epoch).put("head", head).put("domains", domains)
    }

    private fun apply(api: SyncHttp, session: LifeOsBackgroundSync.Session,
        snapshot: JSONObject, events: List<Event>) {
        val all = snapshot.getJSONObject("domains")
        for ((domain, changes) in events.groupBy { it.domain }) {
            if (domain == "profiles") {
                all.put(domain, JSONObject().put(session.owner, profile(api, session)))
                continue
            }
            val target = all.getJSONObject(domain)
            for (batch in changes.chunked(32)) {
                val ids = batch.joinToString(" || ") { "id = \"" + it.id + "\"" }
                val response = listRows(api, domain, filterOwner(session) + " && (" + ids + ")", batch.size)
                val fetched = mutableMapOf<String, JSONObject>()
                for (i in 0 until response.length()) {
                    val row = response.getJSONObject(i)
                    checkRow(domain, session, row)
                    fetched[row.getString("id")] = row
                }
                for (event in batch) {
                    val row = fetched[event.id]
                    if (row != null) target.put(event.id, row)
                    else if (event.action == "delete") target.remove(event.id)
                    else throw IOException("unverified_upsert")
                }
            }
        }
    }
}
