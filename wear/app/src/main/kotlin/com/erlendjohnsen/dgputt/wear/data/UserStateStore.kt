package com.erlendjohnsen.dgputt.wear.data

import android.content.Context
import android.util.Base64

/** Persists the last user state synced from the phone so standalone starts work offline. */
object UserStateStore {
    private const val KEY = "phoneUserState"

    fun save(context: Context, map: Map<String, Any?>) {
        val bytes = Serialization.toBytes(HashMap(map))
        prefs(context).edit()
            .putString(KEY, Base64.encodeToString(bytes, Base64.DEFAULT))
            .apply()
    }

    fun load(context: Context): WearUserState? {
        val stored = prefs(context).getString(KEY, null) ?: return null
        return runCatching {
            val bytes = Base64.decode(stored, Base64.DEFAULT)
            WearUserState.fromMap(Serialization.mapFromBytes(bytes))
        }.getOrNull()
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(WearPrefs.NAME, Context.MODE_PRIVATE)
}
