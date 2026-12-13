package com.erlendjohnsen.dgputt.wear.games

/**
 * JYLY: 20 rounds × 5 putts across 6 distances.
 *
 * The next round's distance is decided by the current round's hits:
 * `nextRoundDst = hits + 5 * (1 + dstIndex)`. Score is distance-weighted:
 * each round adds `hits * roundDst`. dstIndex 0 = normal (start 10m),
 * 1 = long (start 15m). hitsPerDst/puttsPerDst are indexed at roundDst - 4.
 */
class JylyGame(
    private val dstIndex: Int,
    override val distances: List<String>,
    rated: Boolean,
) : Game {
    override val maxHits = 5
    override val gameName = if (dstIndex == 0) "jyly" else "jylylong"
    override val statsKey get() = gameName
    override val maxScore = 1000 + 500 * dstIndex

    /** Long mode is always rated. */
    val rated: Boolean = if (dstIndex == 0) rated else true

    private val rounds = 20
    private val puttsPerRound = 5

    private data class RoundEntry(val roundDst: Int, val hits: Int)
    private val roundHistory = ArrayList<RoundEntry>()

    var gameInit = 0
        private set
    private var score = 0
    var totalHits = 0
        private set
    private var percent = 0.0
    var roundDst = 10 + dstIndex * 5
        private set
    private val hitsPerRound = MutableList(20) { 0 }
    private val puttsPerRoundList = MutableList(20) { 5 }
    private val hitsPerDst = MutableList(DST_SLOTS) { 0 }
    private val puttsPerDst = MutableList(DST_SLOTS) { 0 }

    /** Index of the current distance in the 6-label distances list. */
    val currentDstLabelIndex: Int get() = roundDst - 5 - 5 * dstIndex

    private val maxScorePerRound: Int get() = 50 + 25 * dstIndex

    override val state: GameState
        get() = GameState(
            gameInit = gameInit,
            finishedInit = rounds,
            score = score,
            hits = totalHits,
            putts = gameInit * puttsPerRound,
            percent = percent,
            hitsPerSequence = hitsPerRound.toList(),
            puttsPerSequence = puttsPerRoundList.toList(),
            hitsPerDst = hitsPerDst.toList(),
            puttsPerDst = puttsPerDst.toList(),
            currentDistanceLabel = if (currentDstLabelIndex in distances.indices) {
                distances[currentDstLabelIndex]
            } else {
                ""
            },
            maxHits = maxHits,
            maxScore = maxScore,
            statsKey = statsKey,
            distances = distances,
            dstIndex = dstIndex,
            currentDstLabelIndex = currentDstLabelIndex,
        )

    override fun setScore(hits: Int) {
        if (gameInit >= rounds) return

        score += hits * roundDst
        totalHits += hits
        hitsPerRound[gameInit] = hits
        percent = score.toDouble() / ((gameInit + 1) * maxScorePerRound) * 100.0

        roundHistory.add(RoundEntry(roundDst, hits))
        gameInit += 1

        val thIndex = roundDst - 4
        puttsPerDst[thIndex] += puttsPerRound
        hitsPerDst[thIndex] += hits

        roundDst = hits + 5 * (1 + dstIndex)
    }

    override fun goBack() {
        val last = roundHistory.lastOrNull() ?: return

        score -= last.hits * last.roundDst
        totalHits -= last.hits

        val thIndex = last.roundDst - 4
        puttsPerDst[thIndex] -= puttsPerRound
        hitsPerDst[thIndex] -= last.hits

        gameInit -= 1
        hitsPerRound[gameInit] = 0
        roundDst = last.roundDst
        roundHistory.removeAt(roundHistory.lastIndex)

        percent = if (gameInit > 0) {
            score.toDouble() / (gameInit * maxScorePerRound) * 100.0
        } else {
            0.0
        }
    }

    override fun buildResult(): GameResult = GameResult(
        roundId = newRoundId(),
        game = gameName,
        dst = "",
        score = score,
        hits = totalHits,
        putts = rounds * puttsPerRound,
        percent = percent,
        hitsPerSequence = hitsPerRound.toList(),
        puttsPerSequence = puttsPerRoundList.toList(),
        hitsPerDst = hitsPerDst.toList(),
        puttsPerDst = puttsPerDst.toList(),
        rated = rated,
    )
}
