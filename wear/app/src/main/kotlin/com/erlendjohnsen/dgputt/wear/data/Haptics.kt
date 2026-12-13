package com.erlendjohnsen.dgputt.wear.data

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

/** Thin wrapper mirroring the watchOS WKInterfaceDevice haptics used per action. */
class Haptics(context: Context) {
    private val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        val manager = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
        manager?.defaultVibrator
    } else {
        @Suppress("DEPRECATION")
        context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
    }

    fun click() = play(30, 120)
    fun start() = play(40, 160)
    fun success() = play(60, 220)
    fun stop() = play(50, 180)

    private fun play(durationMs: Long, amplitude: Int) {
        val v = vibrator ?: return
        if (!v.hasVibrator()) return
        val amp = amplitude.coerceIn(1, 255)
        v.vibrate(VibrationEffect.createOneShot(durationMs, amp))
    }
}
