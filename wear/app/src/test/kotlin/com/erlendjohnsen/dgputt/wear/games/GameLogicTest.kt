package com.erlendjohnsen.dgputt.wear.games

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Verifies the ported game logic matches the watchOS behavior, incl. index quirks. */
class GameLogicTest {

    @Test
    fun stormPutt_perfectRound() {
        val game = StormPuttGame(List(6) { "${5 + it}m" })
        repeat(6) { game.setScore(6) }
        val r = game.buildResult()

        assertEquals(36, r.score)
        assertEquals(36, r.hits)
        assertEquals(36, r.putts)
        assertEquals(100.0, r.percent, 0.001)
        // Index 0 unused; stations land at indices 1..6.
        assertEquals(0, r.hitsPerDst[0])
        assertEquals(listOf(6, 6, 6, 6, 6, 6), r.hitsPerDst.subList(1, 7))
        assertTrue(game.state.isFinished)
    }

    @Test
    fun stormPutt_undoResetsLastStation() {
        val game = StormPuttGame(List(6) { "${5 + it}m" })
        game.setScore(4)
        game.setScore(5)
        game.goBack()
        assertEquals(4, game.state.score)
        assertEquals(1, game.state.gameInit)
        assertEquals(0, game.state.hitsPerDst[2])
    }

    @Test
    fun fifty_accumulatesAtChosenDistance() {
        val game = FixedDistanceGame("Fifty", "fifty", rounds = 10, dstIndex = 4, dstLabel = "8m", distances = emptyList())
        repeat(10) { game.setScore(5) }
        val r = game.buildResult()

        assertEquals("fifty4", game.statsKey)
        assertEquals(50, r.score)
        assertEquals(50, r.putts)
        assertEquals(50, r.hitsPerDst[4])
        // Every other distance stays 0.
        assertEquals(0, r.hitsPerDst.filterIndexed { i, _ -> i != 4 }.sum())
    }

    @Test
    fun jyly_distanceWeightedScoring() {
        val game = JylyGame(dstIndex = 0, distances = List(6) { "${5 + it}m" }, rated = true)
        // Constant 5 hits keeps roundDst at 10 (5 + 5*(1+0)); each round adds 50.
        repeat(20) { game.setScore(5) }
        val r = game.buildResult()

        assertEquals(1000, game.maxScore)
        assertEquals(1000, r.score)
        assertEquals(100, r.hits)
        assertEquals(100, r.putts)
        assertTrue(r.rated == true)
    }

    @Test
    fun jylyLong_isAlwaysRated() {
        val game = JylyGame(dstIndex = 1, distances = List(6) { "${10 + it}m" }, rated = false)
        assertEquals("jylylong", game.gameName)
        assertEquals(1500, game.maxScore)
        assertTrue(game.buildResult().rated == true)
    }

    @Test
    fun hundred_scoreIsPuttCount() {
        val game = HundredGame(dstIndex = 3, dstLabel = "7m", distances = emptyList())
        repeat(20) { game.setScore(5) } // 20 * 5 = 100 hits
        val r = game.buildResult()

        assertEquals(100, r.hits)
        assertEquals(100, r.putts)
        assertEquals(100, r.score) // score == putts used
        assertTrue(game.state.isFinished)
        assertEquals(emptyList<String>(), r.chosenTags ?: emptyList<String>())
    }

    @Test
    fun hundred_finishEarlyTagsIncomplete() {
        val game = HundredGame(dstIndex = 0, dstLabel = "5m", distances = emptyList())
        game.setScore(4)
        game.finishEarly()
        val r = game.buildResult()
        assertEquals(listOf("Incomplete"), r.chosenTags)
        assertEquals(5, r.putts)
        assertEquals(5, r.score)
    }

    @Test
    fun froysa_usesPatternIndices() {
        val game = FroysaGame(List(12) { "${4 + it}m" })
        repeat(20) { game.setScore(5) }
        val r = game.buildResult()

        assertEquals(100, r.score)
        assertEquals(100, r.putts)
        // Pattern [0,1,3,4] across 5 sets → 25 putts each, 25 hits each.
        assertEquals(25, r.hitsPerDst[0])
        assertEquals(25, r.hitsPerDst[1])
        assertEquals(0, r.hitsPerDst[2])
        assertEquals(25, r.hitsPerDst[3])
        assertEquals(25, r.hitsPerDst[4])
    }

    // The per-distance arrays are fixed at DST_SLOTS and indexed from the round
    // config, so these pin down the range GameManager clamps dstIndex to.

    @Test
    fun jyly_longWalksTheLadderWithoutLeavingTheDistanceSlots() {
        val game = JylyGame(dstIndex = 1, distances = List(6) { "${10 + it}m" }, rated = true)

        // All misses drives the distance down, all hits drives it back up.
        repeat(10) { game.setScore(0) }
        repeat(10) { game.setScore(5) }

        assertEquals(DST_SLOTS, game.buildResult().hitsPerDst.size)
    }

    @Test
    fun fixedDistance_acceptsTheHighestDistanceSlot() {
        val game = FixedDistanceGame(
            gameName = "twenty", statsPrefix = "twenty", rounds = 4,
            dstIndex = DST_SLOTS - 1, dstLabel = "15m",
            distances = List(DST_SLOTS) { "${4 + it}m" },
        )
        repeat(4) { game.setScore(5) }

        assertEquals(20, game.buildResult().hitsPerDst[DST_SLOTS - 1])
    }
}
