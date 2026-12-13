package com.erlendjohnsen.dgputt.wear.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * The app is declared standalone, so a watch that has never talked to a phone must
 * still end up with a usable state. These tests pin the fallbacks down.
 */
class WearUserStateTest {

    @Test
    fun standaloneDefault_isPlayableWithoutAPhone() {
        val state = WearUserState.standaloneDefault

        assertFalse(state.loggedIn)
        // Hundred stays locked until the phone confirms an entitlement.
        assertFalse(state.fullAccess)
        assertEquals(listOf("5m", "6m", "7m", "8m", "9m", "10m"), state.dstNormal)
        assertEquals(listOf("10m", "11m", "12m", "13m", "14m", "15m"), state.dstLong)
        assertEquals(12, state.dstFull.size)
        assertEquals("4m", state.dstFull.first())
        assertEquals("15m", state.dstFull.last())
        assertTrue(state.tags.isNotEmpty())
    }

    @Test
    fun fromMap_fallsBackToDefaultDistances_whenThePhoneSendsNone() {
        val state = WearUserState.fromMap(mapOf("loggedIn" to true))!!

        assertTrue(state.loggedIn)
        assertEquals(WearUserState.defaultDstNormal, state.dstNormal)
        assertEquals(WearUserState.defaultDstLong, state.dstLong)
        assertEquals(WearUserState.defaultDstFull, state.dstFull)
        assertEquals(WearTag.defaults, state.tags)
    }

    @Test
    fun fromMap_keepsThePhonesOwnDistances() {
        val state = WearUserState.fromMap(
            mapOf(
                "loggedIn" to true,
                "fullAccess" to true,
                "dstNormal" to arrayListOf("15ft", "20ft"),
                "dstLong" to arrayListOf("33ft", "36ft"),
                "dstFull" to arrayListOf("15ft", "20ft", "25ft"),
            ),
        )!!

        assertTrue(state.fullAccess)
        assertEquals(listOf("15ft", "20ft"), state.dstNormal)
        assertEquals(listOf("33ft", "36ft"), state.dstLong)
        assertEquals(listOf("15ft", "20ft", "25ft"), state.dstFull)
    }

    @Test
    fun fromMap_requiresLoggedInFlag() {
        // Guards the wire contract: a payload without it is not a user state.
        assertEquals(null, WearUserState.fromMap(mapOf("fullAccess" to true)))
    }
}
