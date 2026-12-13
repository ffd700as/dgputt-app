package com.erlendjohnsen.dgputt.wear.games

/**
 * Hundred: putt from a single chosen distance until reaching 100 hits.
 * 5 putts per round; once past 95 hits, one putt at a time. The saved score is
 * the number of putts used - lower is better.
 *
 * The player can finish early; the round is then saved with the "Incomplete"
 * tag. Undoing while finished early first cancels the early finish.
 */
class HundredGame(
    private val dstIndex: Int,
    val dstLabel: String,
    override val distances: List<String>,
) : Game {
    override val gameName = "Hundred"
    override val statsKey get() = "hundred$dstIndex"
    override val maxScore = 100

    /** Buttons switch to 0/1 when only single putts remain. */
    override val maxHits: Int get() = if (score > 95) 1 else 5

    private var gameInit = 0
    /** Total hits (target is 100). */
    private var score = 0
    private var putts = 0
    private var percent = 0.0
    var finishedEarly = false
        private set
    private val hitsPerRound = ArrayList<Int>()
    private val puttsPerRoundList = ArrayList<Int>()
    private val hitsPerDst = MutableList(DST_SLOTS) { 0 }
    private val puttsPerDst = MutableList(DST_SLOTS) { 0 }

    private val isDone: Boolean get() = score >= 100 || finishedEarly

    override val state: GameState
        get() = GameState(
            gameInit = gameInit,
            finishedInit = if (isDone) gameInit else gameInit + 1,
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
        if (isDone) return

        val roundPutts = if (score > 95) 1 else 5
        putts += roundPutts
        puttsPerRoundList.add(roundPutts)

        score += hits
        hitsPerRound.add(hits)
        percent = if (putts > 0) score.toDouble() / putts * 100.0 else 0.0

        hitsPerDst[dstIndex] = score
        puttsPerDst[dstIndex] = putts
        gameInit += 1
    }

    override fun goBack() {
        if (finishedEarly) {
            finishedEarly = false
            return
        }
        if (gameInit <= 0) return

        putts -= puttsPerRoundList.removeAt(puttsPerRoundList.lastIndex)
        score -= hitsPerRound.removeAt(hitsPerRound.lastIndex)
        percent = if (putts > 0) score.toDouble() / putts * 100.0 else 0.0

        hitsPerDst[dstIndex] = score
        puttsPerDst[dstIndex] = putts
        gameInit -= 1
    }

    fun finishEarly() {
        if (isDone || gameInit <= 0) return
        finishedEarly = true
    }

    override fun buildResult(): GameResult = GameResult(
        roundId = newRoundId(),
        game = gameName,
        dst = "$dstIndex",
        // The Hundred score is the putt count - lower is better.
        score = putts,
        hits = score,
        putts = putts,
        percent = percent,
        hitsPerSequence = hitsPerRound.toList(),
        puttsPerSequence = puttsPerRoundList.toList(),
        hitsPerDst = hitsPerDst.toList(),
        puttsPerDst = puttsPerDst.toList(),
        chosenTags = if (finishedEarly) listOf("Incomplete") else null,
    )
}
