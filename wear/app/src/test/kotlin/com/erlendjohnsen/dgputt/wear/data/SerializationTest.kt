package com.erlendjohnsen.dgputt.wear.data

import com.erlendjohnsen.dgputt.wear.games.StormPuttGame
import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * Verifies payloads survive the exact Java-serialization round-trip the
 * phone-side `watch_connectivity` plugin uses (ObjectOutputStream →
 * ObjectInputStream), with only StandardMessageCodec-compatible types.
 */
class SerializationTest {

    @Test
    fun resultMap_roundTripsThroughJavaSerialization() {
        val game = StormPuttGame(List(6) { "${5 + it}m" })
        repeat(6) { game.setScore(it) } // 0..5 hits per station
        val original = game.buildResult().toMap()

        val bytes = Serialization.toBytes(original)
        val restored = Serialization.mapFromBytes(bytes)

        assertEquals(original["roundId"], restored.string("roundId"))
        assertEquals(original["score"], restored.int("score"))
        assertEquals(original["percent"], restored.double("percent"))
        assertEquals(
            (original["hitsPerDst"] as List<*>).map { (it as Number).toInt() },
            restored.intList("hitsPerDst"),
        )
    }

    @Test
    fun readers_coerceIntegerAndLong() {
        // Phone encodes numbers as Integer or Long depending on magnitude.
        val map = hashMapOf<String, Any?>(
            "dstIndex" to 4,               // Integer
            "timestamp" to 1_700_000_000_000L, // Long
            "percent" to 66.7,
            "distances" to arrayListOf("5m", "6m"),
        )
        assertEquals(4, map.int("dstIndex"))
        // 64-bit timestamp must round-trip via long() without truncation.
        assertEquals(1_700_000_000_000L, map.long("timestamp"))
        assertEquals(66.7, map.double("percent")!!, 0.0001)
        assertEquals(listOf("5m", "6m"), map.stringList("distances"))
    }
}
