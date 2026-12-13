package com.erlendjohnsen.dgputt.wear.data

import android.content.Context
import android.util.Base64

/**
 * Persists the active round so it survives the app being killed mid-round.
 *
 * Only the original game config and the ordered list of hits per round are
 * stored; the full game state is reproduced by replaying setScore, which is
 * deterministic for all games.
 */
object RoundPersistence {
    private const val KEY = "activeRoundState"

    /** Saved rounds older than this are considered abandoned. */
    private const val MAX_AGE_MS = 3L * 60 * 60 * 1000

    data class Saved(
        val config: Map<String, Any?>,
        val hits: List<Int>,
        val tags: List<String>,
    )

    fun save(context: Context, config: Map<String, Any?>, hits: List<Int>, tags: List<String>) {
        val payload = hashMapOf<String, Any>(
            "config" to HashMap(config),
            "hits" to ArrayList(hits),
            "tags" to ArrayList(tags),
            "savedAt" to System.currentTimeMillis(),
        )
        val bytes = Serialization.toBytes(payload)
        prefs(context).edit()
            .putString(KEY, Base64.encodeToString(bytes, Base64.DEFAULT))
            .apply()
    }

    fun load(context: Context): Saved? {
        val stored = prefs(context).getString(KEY, null) ?: return null
        val payload = runCatching {
            Base64.decode(stored, Base64.DEFAULT).let { Serialization.mapFromBytes(it) }
        }.getOrNull() ?: return null

        val config = payload.map("config") ?: return null
        val savedAt = (payload["savedAt"] as? Number)?.toLong() ?: return null
        if (System.currentTimeMillis() - savedAt >= MAX_AGE_MS) return null

        return Saved(
            config = config,
            hits = payload.intList("hits"),
            tags = payload.stringList("tags"),
        )
    }

    fun clear(context: Context) {
        prefs(context).edit().remove(KEY).apply()
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(WearPrefs.NAME, Context.MODE_PRIVATE)
}
