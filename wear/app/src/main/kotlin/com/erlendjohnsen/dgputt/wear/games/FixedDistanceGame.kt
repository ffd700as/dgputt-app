package com.erlendjohnsen.dgputt.wear.games

/**
 * Shared logic for the fixed-distance games from a single chosen distance:
 * - Fifty: 10 rounds × 5 putts = 50, result name "Fifty"
 * - Twenty: 4 rounds × 5 putts = 20, result name "twenty"
 *
 * hitsPerDst/puttsPerDst accumulate cumulatively at the chosen dstIndex; all
 * other indices remain 0, matching Flutter.
 */
class FixedDistanceGame(
    override val gameName: String,
    statsPrefix: String,
    private val rounds: Int,
    private val dstIndex: Int,
    val dstLabel: String,
    override val distances: List<String>,
) : Game {
    override val maxHits = 5
    override val statsKey = "$statsPrefix$dstIndex"
    override val maxScore = rounds * PUTTS_PER_ROUND

    private var gameInit = 0
    private var score = 0
    private var putts = 0
    private var percent = 0.0
    private val hitsPerRound = MutableList(rounds) { 0 }
    private val puttsPerRoundList = MutableList(rounds) { 5 }
    private val hitsPerDst = MutableList(DST_SLOTS) { 0 }
    private val puttsPerDst = MutableList(DST_SLOTS) { 0 }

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
            currentDistanceLabel = dstLabel,
            maxHits = maxHits,
            maxScore = maxScore,
            statsKey = statsKey,
            distances = distances,
        )

    override fun setScore(hits: Int) {
        if (gameInit >= rounds) return

        hitsPerRound[gameInit] = hits
        putts += PUTTS_PER_ROUND
        score = hitsPerRound.sum()
        percent = if (putts > 0) score.toDouble() / putts * 100.0 else 0.0

        hitsPerDst[dstIndex] = score
        puttsPerDst[dstIndex] = putts

        gameInit += 1
    }

    override fun goBack() {
        if (gameInit <= 1) {
            gameInit = 0
            score = 0
            putts = 0
            percent = 0.0
            hitsPerRound[0] = 0
            hitsPerDst[dstIndex] = 0
            puttsPerDst[dstIndex] = 0
        } else {
            gameInit -= 1
            score -= hitsPerRound[gameInit]
            putts -= PUTTS_PER_ROUND
            percent = if (putts > 0) score.toDouble() / putts * 100.0 else 0.0
            hitsPerRound[gameInit] = 0
            hitsPerDst[dstIndex] = score
            puttsPerDst[dstIndex] = putts
        }
    }

    override fun buildResult(): GameResult = GameResult(
        roundId = newRoundId(),
        game = gameName,
        dst = "$dstIndex",
        score = score,
        hits = score,
        putts = rounds * PUTTS_PER_ROUND,
        percent = percent,
        hitsPerSequence = hitsPerRound.toList(),
        puttsPerSequence = puttsPerRoundList.toList(),
        hitsPerDst = hitsPerDst.toList(),
        puttsPerDst = puttsPerDst.toList(),
    )

    companion object {
        private const val PUTTS_PER_ROUND = 5
    }
}
