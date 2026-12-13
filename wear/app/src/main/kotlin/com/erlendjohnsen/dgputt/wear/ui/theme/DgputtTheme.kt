package com.erlendjohnsen.dgputt.wear.ui.theme

import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.wear.compose.material.Colors
import androidx.wear.compose.material.MaterialTheme

/** Central design tokens mirroring the Flutter/watchOS dark palette. */
object DgputtColors {
    // Brand
    val Yellow = Color(0xFFFDD700)
    val OnYellow = Color(0xFF101010)

    /** Foreground for text/icons on saturated fills (Cancel/Save/score buttons). */
    val OnAccent = Color(0xFFFFFFFF)

    // Dark surfaces
    val Background = Color(0xFF121212)
    val Surface = Color(0xFF1E1E1E)
    val SurfaceRaised = Color(0xFF2A2A2A)

    // Text
    val TextPrimary = Color(0xFFF5F5F5)
    val TextMuted = Color(0xFFB0B0B0)

    // Semantic
    val Hit = Color(0xFF009E73)
    val Miss = Color(0xFFCC3311)
    val Warning = Color(0xFFFF9900)

    // Game accents
    val Stormputt = Color(0xFF778DA5)
    val Twenty = Color(0xFFFB7232)
    val Fifty = Color(0xFFE87B86)
    val Jyly = Color(0xFF8A8A8A)
    val Froysa = Color(0xFFFFC14E)
    val Hundred = Color(0xFF7DDA91)
}

private val WearColorPalette = Colors(
    primary = DgputtColors.Yellow,
    onPrimary = DgputtColors.OnYellow,
    secondary = DgputtColors.Hit,
    onSecondary = DgputtColors.TextPrimary,
    background = DgputtColors.Background,
    onBackground = DgputtColors.TextPrimary,
    surface = DgputtColors.Surface,
    onSurface = DgputtColors.TextPrimary,
    error = DgputtColors.Miss,
    onError = DgputtColors.TextPrimary,
)

@Composable
fun DgputtWearTheme(content: @Composable () -> Unit) {
    MaterialTheme(colors = WearColorPalette, content = content)
}
