package com.erlendjohnsen.dgputt.wear.data

/**
 * User state synced from the phone: login status, entitlement and the distance
 * lists (already resolved to the user's unit setting). Enables starting rounds
 * directly on the watch with the same access rules as the phone app.
 */
data class WearUserState(
    val loggedIn: Boolean,
    val fullAccess: Boolean,
    val dstNormal: List<String>,
    val dstLong: List<String>,
    val dstFull: List<String>,
    val tags: List<WearTag>,
) {
    companion object {
        /** Mirrors SettingProvider's meter distance lists in the Flutter app. */
        val defaultDstNormal: List<String> = listOf("5m", "6m", "7m", "8m", "9m", "10m")
        val defaultDstLong: List<String> = listOf("10m", "11m", "12m", "13m", "14m", "15m")
        val defaultDstFull: List<String> = (4..15).map { "${it}m" }

        /**
         * State used until the phone has synced its own. The watch app is declared
         * standalone, so a fresh install with no paired phone must still be able to
         * start the free games; results queue in [ResultQueue] until a phone shows up.
         */
        val standaloneDefault: WearUserState = WearUserState(
            loggedIn = false,
            fullAccess = false,
            dstNormal = defaultDstNormal,
            dstLong = defaultDstLong,
            dstFull = defaultDstFull,
            tags = WearTag.defaults,
        )

        fun fromMap(dict: Map<String, Any?>): WearUserState? {
            val loggedIn = dict.bool("loggedIn") ?: return null
            val parsedTags = dict.mapList("tags").mapNotNull { WearTag.fromMap(it) }
            return WearUserState(
                loggedIn = loggedIn,
                fullAccess = dict.bool("fullAccess") ?: false,
                dstNormal = dict.stringList("dstNormal").ifEmpty { defaultDstNormal },
                dstLong = dict.stringList("dstLong").ifEmpty { defaultDstLong },
                dstFull = dict.stringList("dstFull").ifEmpty { defaultDstFull },
                tags = parsedTags.ifEmpty { WearTag.defaults },
            )
        }
    }
}

/** A round tag (title + grouping category), synced from the phone's tag list. */
data class WearTag(val title: String, val category: String) {
    companion object {
        fun fromMap(dict: Map<String, Any?>): WearTag? {
            val title = dict.string("title") ?: return null
            val category = dict.string("category") ?: return null
            return WearTag(title, category)
        }

        /** Mirrors TagProvider.defaultTags in the Flutter app. */
        val defaults: List<WearTag> = listOf(
            WearTag("Indoor", "location"),
            WearTag("Outdoor", "location"),
            WearTag("Marksman", "basket"),
            WearTag("ChampCap", "basket"),
            WearTag("Elevated", "basket"),
            WearTag("Headwind", "condition"),
            WearTag("Tailwind", "condition"),
            WearTag("Wet", "condition"),
            WearTag("Cold", "condition"),
            WearTag("Warm", "condition"),
            WearTag("Uphill", "elevation"),
            WearTag("Downhill", "elevation"),
            WearTag("Straddle", "stance"),
            WearTag("Stagger", "stance"),
            WearTag("Knee", "stance"),
            WearTag("Step", "stance"),
            WearTag("Jump", "stance"),
            WearTag("Spin", "style"),
            WearTag("Push", "style"),
            WearTag("Scuba", "style"),
            WearTag("Turbo", "style"),
        )
    }
}

/**
 * Career stats for the active game, synced from the phone. Used for the avg/PB
 * markers on the progress page.
 */
data class RoundStats(
    val statsKey: String,
    val avgScore: Double,
    val pbScore: Int,
) {
    companion object {
        fun fromMap(dict: Map<String, Any?>): RoundStats? {
            val statsKey = dict.string("statsKey") ?: return null
            return RoundStats(
                statsKey = statsKey,
                avgScore = dict.double("avgScore") ?: 0.0,
                pbScore = dict.int("pbScore") ?: 0,
            )
        }
    }
}
