package com.erlendjohnsen.dgputt.wear.data

import android.content.Context
import android.util.Base64

/**
 * Persistent queue of round results awaiting phone acknowledgement.
 *
 * A DataItem only holds its latest value, so a second round played out of phone
 * range would overwrite the first. Every result is queued here (surviving app
 * restarts), the whole queue is sent on each flush, and entries are removed
 * only once the phone confirms processing via its `ackedRounds` list.
 */
object ResultQueue {
    private const val KEY = "pendingResults"

    @Suppress("UNCHECKED_CAST")
    fun pending(context: Context): ArrayList<HashMap<String, Any>> {
        val stored = prefs(context).getString(KEY, null) ?: return ArrayList()
        return runCatching {
            val bytes = Base64.decode(stored, Base64.DEFAULT)
            (Serialization.fromBytes(bytes) as? ArrayList<HashMap<String, Any>>) ?: ArrayList()
        }.getOrDefault(ArrayList())
    }

    fun isEmpty(context: Context): Boolean = pending(context).isEmpty()

    fun enqueue(context: Context, result: HashMap<String, Any>) {
        val queue = pending(context)
        queue.add(result)
        store(context, queue)
    }

    /** Remove results the phone confirmed. Returns true if anything was removed. */
    fun prune(context: Context, ackedRoundIds: List<String>): Boolean {
        val queue = pending(context)
        val remaining = ArrayList(queue.filter { it["roundId"] !in ackedRoundIds })
        if (remaining.size == queue.size) return false
        store(context, remaining)
        return true
    }

    private fun store(context: Context, queue: ArrayList<HashMap<String, Any>>) {
        val bytes = Serialization.toBytes(queue)
        prefs(context).edit()
            .putString(KEY, Base64.encodeToString(bytes, Base64.DEFAULT))
            .apply()
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(WearPrefs.NAME, Context.MODE_PRIVATE)
}

internal object WearPrefs {
    const val NAME = "dgputt_wear"
}
