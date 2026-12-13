package com.erlendjohnsen.dgputt.wear.games

/**
 * Frøysa: 5 sets × 4 distances × 5 putts = 100 putts. Distances repeat the
 * pattern [0, 1, 3, 4] from the full distance list. Score is total hits.
 *
 * hitsPerDst/puttsPerDst accumulate at indices 0, 1, 3 and 4, matching Flutter.
 */
class FroysaGame(override val distances: List<String>) : Game {
    override val gameName = "froysa"
    override val maxHits = 5
    override val statsKey = "froysa"
    override val maxScore = 100

    private val rounds = 20
    private val puttsPerRound = 5

    private var gameInit = 0
    private var score = 0
    private var putts = 0
    private var percent = 0.0
    private val hitsPerRound = MutableList(20) { 0 }
    private val puttsPerRoundList = MutableList(20) { 0 }
    private val hitsPerDst = MutableList(DST_SLOTS) { 0 }
    private val puttsPerDst = MutableList(DST_SLOTS) { 0 }

    /** The distance label for a given round. */
    fun labelForRound(round: Int): String {
        val index = dstIndexForRound(round)
        return if (index < distances.size) distances[index] else "$index"
    }

    /** Total hits in a set (0-based), 4 rounds per set. */
    fun hitsInSet(set: Int): Int {
        val start = set * 4
        return (start until minOf(start + 4, rounds)).sumOf { hitsPerRound[it] }
    }

    /** Whether all 4 rounds of a set (0-based) are completed. */
    fun isSetComplete(set: Int): Boolean = gameInit >= (set + 1) * 4

    val currentSet: Int get() = minOf(gameInit / 4, 4)

    override val state: GameState
        get() = GameState(
            gameInit = gameInit,
            finishedInit = rounds,
            score = score,
            hits = score,
            putts = putts,
            percent = percent,
            hitsPerSequence = hitsPerRound.toList(),
            puttsPerSequence = puttsPerRoundList.toList(),
            hitsPerDst = hitsPerDst.toList(),
            puttsPerDst = puttsPerDst.toList(),
            currentDistanceLabel = labelForRound(minOf(gameInit, rounds - 1)),
            maxHits = maxHits,
            maxScore = maxScore,
            statsKey = statsKey,
            distances = distances,
        )

    override fun setScore(hits: Int) {
        if (gameInit >= rounds) return

        score += hits
        putts += puttsPerRound
        percent = if (putts > 0) score.toDouble() / putts * 100.0 else 0.0

        val dstIndex = dstIndexForRound(gameInit)
        hitsPerDst[dstIndex] += hits
        puttsPerDst[dstIndex] += puttsPerRound

        hitsPerRound[gameInit] = hits
        puttsPerRoundList[gameInit] = puttsPerRound
        gameInit += 1
    }

    override fun goBack() {
        if (gameInit <= 0) return

        val lastRound = gameInit - 1
        val lastHits = hitsPerRound[lastRound]

        score -= lastHits
        putts -= puttsPerRound
        percent = if (putts > 0) score.toDouble() / putts * 100.0 else 0.0

        val dstIndex = dstIndexForRound(lastRound)
        hitsPerDst[dstIndex] -= lastHits
        puttsPerDst[dstIndex] -= puttsPerRound

        hitsPerRound[lastRound] = 0
        puttsPerRoundList[lastRound] = 0
        gameInit -= 1
    }

    override fun buildResult(): GameResult = GameResult(
        roundId = newRoundId(),
        game = gameName,
        dst = "",
        score = score,
        hits = score,
        putts = rounds * puttsPerRound,
        percent = percent,
        hitsPerSequence = hitsPerRound.toList(),
        puttsPerSequence = puttsPerRoundList.toList(),
        hitsPerDst = hitsPerDst.toList(),
        puttsPerDst = puttsPerDst.toList(),
    )

    companion object {
        /** Distance indices (into the full list) used per round, repeating. */
        val patternIndices = listOf(0, 1, 3, 4)

        fun dstIndexForRound(round: Int): Int = patternIndices[round % 4]
    }
}
