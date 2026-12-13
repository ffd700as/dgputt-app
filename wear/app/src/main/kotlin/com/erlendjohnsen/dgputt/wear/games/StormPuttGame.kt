package com.erlendjohnsen.dgputt.wear.games

/**
 * StormPutt: 6 stations × 6 putts = 36. Each station a different distance.
 *
 * hitsPerDst/puttsPerDst are indexed at gameInit+1 (indices 1–6) to match the
 * Flutter implementation's quirk; index 0 is always 0.
 */
class StormPuttGame(override val distances: List<String>) : Game {
    override val gameName = "stormputt"
    override val maxHits = 6
    override val statsKey = "stormputt"
    override val maxScore = 36

    private val stations = 6
    private val puttsPerStation = 6

    private var gameInit = 0
    private var score = 0
    private var percent = 0.0
    private val hitsPerSequence = MutableList(6) { 0 }
    private val puttsPerSequence = MutableList(6) { 6 }
    private val hitsPerDst = MutableList(DST_SLOTS) { 0 }
    private val puttsPerDst = MutableList(DST_SLOTS) { 0 }

    override val state: GameState
        get() = GameState(
            gameInit = gameInit,
            finishedInit = stations,
            score = score,
            hits = score,
            putts = gameInit * puttsPerStation,
            percent = percent,
            hitsPerSequence = hitsPerSequence.toList(),
            puttsPerSequence = puttsPerSequence.toList(),
            hitsPerDst = hitsPerDst.toList(),
            puttsPerDst = puttsPerDst.toList(),
            currentDistanceLabel = if (gameInit < distances.size) distances[gameInit] else "",
            maxHits = maxHits,
            maxScore = maxScore,
            statsKey = statsKey,
            distances = distances,
        )

    override fun setScore(hits: Int) {
        if (gameInit >= stations) return

        puttsPerDst[gameInit + 1] = puttsPerStation
        hitsPerDst[gameInit + 1] = hits
        hitsPerSequence[gameInit] = hits

        score = hitsPerDst.sum()
        val totalPutts = puttsPerDst.sum()
        percent = if (totalPutts > 0) score.toDouble() / totalPutts * 100.0 else 0.0

        gameInit += 1
    }

    override fun goBack() {
        if (gameInit <= 1) {
            puttsPerDst[0] = 0
            hitsPerDst[0] = 0
            hitsPerSequence[0] = 0
            score = 0
            percent = 0.0
            gameInit = 0
        } else {
            gameInit -= 1
            score -= hitsPerDst[gameInit + 1]
            puttsPerDst[gameInit + 1] = 0
            hitsPerDst[gameInit + 1] = 0
            hitsPerSequence[gameInit] = 0
            val totalPutts = puttsPerDst.sum()
            percent = if (totalPutts > 0) score.toDouble() / totalPutts * 100.0 else 0.0
        }
    }

    override fun buildResult(): GameResult = GameResult(
        roundId = newRoundId(),
        game = gameName,
        dst = "",
        score = score,
        hits = score,
        putts = stations * puttsPerStation,
        percent = percent,
        hitsPerSequence = hitsPerSequence.toList(),
        puttsPerSequence = puttsPerSequence.toList(),
        hitsPerDst = hitsPerDst.toList(),
        puttsPerDst = puttsPerDst.toList(),
    )
}
