package com.erlendjohnsen.dgputt.wear.data

import android.content.Context
import android.util.Log
import com.google.android.gms.wearable.DataClient
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.MessageClient
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.NodeClient
import com.google.android.gms.wearable.PutDataRequest
import com.google.android.gms.wearable.Wearable

/**
 * Wear-side transport over the Google Wearable Data Layer, matching the
 * phone-side `watch_connectivity` plugin exactly:
 *
 * - Live updates / results are sent as **messages** on path [MESSAGE_PATH].
 * - The result queue is mirrored to a **DataItem** at [DATA_PATH] so it survives
 *   the app closing; the phone acknowledges via `ackedRounds` in its context.
 * - The phone pushes game config / user state / stats / acks as a DataItem at
 *   [DATA_PATH]; we receive it via [onDataChanged].
 *
 * All payloads are Java-serialized HashMaps (see [Serialization]).
 */
class WearSession(context: Context) :
    MessageClient.OnMessageReceivedListener,
    DataClient.OnDataChangedListener {

    /** Receives context (config/userState/roundStats/acks) pushed by the phone. */
    fun interface Listener {
        fun onPhoneContext(context: Map<String, Any?>)
    }

    var listener: Listener? = null

    private val appContext = context.applicationContext

    // The app is standalone, so the Data Layer is an optional extra: Google Play
    // services can be missing, disabled or too old on a given watch. Obtaining the
    // clients and every call through them is therefore fail-soft - the transport
    // degrades to a no-op rather than taking the app down at launch.
    private val messageClient: MessageClient? by lazy {
        runCatching { Wearable.getMessageClient(appContext) }.warnOnFailure("getMessageClient")
    }
    private val dataClient: DataClient? by lazy {
        runCatching { Wearable.getDataClient(appContext) }.warnOnFailure("getDataClient")
    }
    private val nodeClient: NodeClient? by lazy {
        runCatching { Wearable.getNodeClient(appContext) }.warnOnFailure("getNodeClient")
    }

    fun start() {
        runCatching {
            messageClient?.addListener(this)
            dataClient?.addListener(this)
            // Pick up config that arrived while the app wasn't running.
            readLatestContext()
            // Retry delivery of any queued results.
            flushResults()
        }.warnOnFailure("start")
    }

    fun stop() {
        runCatching {
            messageClient?.removeListener(this)
            dataClient?.removeListener(this)
        }.warnOnFailure("stop")
    }

    fun refreshReachability(onResult: (Boolean) -> Unit) {
        val client = nodeClient
        if (client == null) {
            onResult(false)
            return
        }
        runCatching {
            client.connectedNodes
                .addOnSuccessListener { onResult(it.isNotEmpty()) }
                .addOnFailureListener { onResult(false) }
        }.onFailure {
            Log.w(TAG, "refreshReachability failed", it)
            onResult(false)
        }
    }

    // --- Sending to the phone ------------------------------------------------

    /** Live score update (fast path; silently no-ops if no node is connected). */
    fun sendScoreUpdate(payload: HashMap<String, Any>) {
        payload["type"] = "scoreUpdate"
        sendMessage(payload)
    }

    fun sendRoundStarted(game: String, statsKey: String) {
        sendMessage(
            hashMapOf(
                "type" to "roundStarted",
                "game" to game,
                "statsKey" to statsKey,
            ),
        )
    }

    fun sendRoundCancelled() {
        sendMessage(hashMapOf("type" to "roundCancelled"))
    }

    /** Queue a result and try to deliver the whole queue (at-least-once). */
    fun sendResult(result: HashMap<String, Any>) {
        ResultQueue.enqueue(appContext, result)
        flushResults()
    }

    /**
     * Push all unacknowledged results: the full queue via DataItem (delivered
     * eventually, survives close) plus a direct message when a node is reachable.
     */
    fun flushResults() {
        if (ResultQueue.isEmpty(appContext)) return

        val payload = hashMapOf<String, Any>(
            "type" to "results",
            "pending" to ArrayList(ResultQueue.pending(appContext)),
            "timestamp" to System.currentTimeMillis(),
        )

        putDataItem(payload)
        sendMessage(payload)
    }

    // --- Receiving from the phone --------------------------------------------

    override fun onDataChanged(events: DataEventBuffer) {
        for (event in events) {
            if (event.type != DataEvent.TYPE_CHANGED) continue
            if (event.dataItem.uri.path != DATA_PATH) continue
            val bytes = event.dataItem.data ?: continue
            dispatchContext(bytes)
        }
    }

    override fun onMessageReceived(event: MessageEvent) {
        // The phone only pushes via DataItem, but handle messages defensively.
        if (event.path != MESSAGE_PATH) return
        dispatchContext(event.data)
    }

    private fun readLatestContext() {
        dataClient?.dataItems?.addOnSuccessListener { buffer ->
            try {
                buffer.filter { it.uri.path == DATA_PATH }
                    .forEach { item -> item.data?.let { dispatchContext(it) } }
            } finally {
                buffer.release()
            }
        }
    }

    private fun dispatchContext(bytes: ByteArray) {
        val map = runCatching { Serialization.mapFromBytes(bytes) }.getOrNull() ?: return
        listener?.onPhoneContext(map)
    }

    // --- Low-level Data Layer ------------------------------------------------

    private fun sendMessage(payload: HashMap<String, Any>) {
        val messages = messageClient ?: return
        val nodes = nodeClient ?: return
        runCatching {
            val bytes = Serialization.toBytes(payload)
            nodes.connectedNodes
                .addOnSuccessListener { connected ->
                    connected.forEach { node ->
                        messages.sendMessage(node.id, MESSAGE_PATH, bytes)
                            .addOnFailureListener { Log.w(TAG, "sendMessage failed", it) }
                    }
                }
                .addOnFailureListener { Log.w(TAG, "connectedNodes failed", it) }
        }.warnOnFailure("sendMessage")
    }

    private fun putDataItem(payload: HashMap<String, Any>) {
        val client = dataClient ?: return
        runCatching {
            val request = PutDataRequest.create(DATA_PATH).apply {
                data = Serialization.toBytes(payload)
                setUrgent()
            }
            client.putDataItem(request)
                .addOnFailureListener { Log.w(TAG, "putDataItem failed", it) }
        }.warnOnFailure("putDataItem")
    }

    private fun <T> Result<T>.warnOnFailure(what: String): T? =
        onFailure { Log.w(TAG, "$what failed", it) }.getOrNull()

    companion object {
        // Must match dev.rexios.watch_connectivity plugin's channel name.
        private const val MESSAGE_PATH = "watch_connectivity"
        private const val DATA_PATH = "/watch_connectivity"
        private const val TAG = "WearSession"
    }
}
