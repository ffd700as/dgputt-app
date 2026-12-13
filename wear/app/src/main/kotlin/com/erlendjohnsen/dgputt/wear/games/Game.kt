package com.erlendjohnsen.dgputt.wear.games

/** Snapshot of a game in progress. Mirrors the watchOS `GameState`. */
data class GameState(
    val gameInit: Int,
    val finishedInit: Int,
    val score: Int,
    val hits: Int,
    val putts: Int,
    val percent: Double,
    val hitsPerSequence: List<Int>,
    val puttsPerSequence: List<Int>,
    val hitsPerDst: List<Int>,
    val puttsPerDst: List<Int>,
    val currentDistanceLabel: String,
    val maxHits: Int,
    // Extra context so the stat pages can render without knowing the concrete
    // game type. Defaulted so games only set what applies to them.
    val maxScore: Int = 0,
    val statsKey: String = "",
    val distances: List<String> = emptyList(),
    /** JYLY distance offset (0 normal, 1 long); 0 for other games. */
    val dstIndex: Int = 0,
    /** JYLY index into the 6 distance labels of the current round; -1 if n/a. */
    val currentDstLabelIndex: Int = -1,
) {
    val isFinished: Boolean get() = gameInit >= finishedInit
}

/**
 * Result payload sent to the phone when a round completes.
 *
 * [toMap] produces a `java.util.HashMap` with only types the phone-side
 * `watch_connectivity` plugin can deserialize and re-encode through Flutter's
 * StandardMessageCodec: String, Integer, Double, Boolean and ArrayList.
 */
data class GameResult(
    val roundId: String,
    val game: String,
    val dst: String,
    val score: Int,
    val hits: Int,
    val putts: Int,
    val percent: Double,
    val hitsPerSequence: List<Int>,
    val puttsPerSequence: List<Int>,
    val hitsPerDst: List<Int>,
    val puttsPerDst: List<Int>,
    val rated: Boolean? = null,
    val chosenTags: List<String>? = null,
) {
    fun toMap(): HashMap<String, Any> {
        val dict = hashMapOf<String, Any>(
            "roundId" to roundId,
            "game" to game,
            "dst" to dst,
            "score" to score,
            "hits" to hits,
            "putts" to putts,
            "percent" to percent,
            "hitsPerSequence" to ArrayList(hitsPerSequence),
            "puttsPerSequence" to ArrayList(puttsPerSequence),
            "hitsPerDst" to ArrayList(hitsPerDst),
            "puttsPerDst" to ArrayList(puttsPerDst),
        )
        rated?.let { dict["rated"] = it }
        chosenTags?.let { dict["chosenTags"] = ArrayList(it) }
        return dict
    }
}

/** Contract every watch game implementation conforms to (mirrors `GameProtocol`). */
interface Game {
    /** Game identifier string (e.g. "stormputt", "Fifty", "jyly"). */
    val gameName: String

    /** Maximum hits per station/round (6 for StormPutt, 5 for the rest). */
    val maxHits: Int

    /** Distance labels for display. */
    val distances: List<String>

    /** statsPerGame key for career stats (e.g. "stormputt", "fifty4", "jyly"). */
    val statsKey: String

    /** Maximum possible final score. */
    val maxScore: Int

    /** Current game state. */
    val state: GameState

    /** Record a score for the current station/round. */
    fun setScore(hits: Int)

    /** Undo the last score entry. */
    fun goBack()

    /** Build the final result for the phone. */
    fun buildResult(): GameResult
}

/**
 * Number of per-distance slots every game accumulates into. Indices are derived
 * from the round config, so anything writing into hitsPerDst/puttsPerDst must
 * stay inside this range.
 */
const val DST_SLOTS = 12

internal fun newRoundId(): String = java.util.UUID.randomUUID().toString()
