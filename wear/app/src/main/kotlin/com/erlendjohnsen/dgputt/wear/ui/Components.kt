package com.erlendjohnsen.dgputt.wear.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.Text
import com.erlendjohnsen.dgputt.wear.ui.theme.DgputtColors

/** Keeps the screen on while [active] (mirrors the watchOS extended runtime session). */
@Composable
fun KeepScreenOn(active: Boolean) {
    val view = LocalView.current
    DisposableEffect(active) {
        view.keepScreenOn = active
        onDispose { view.keepScreenOn = false }
    }
}

/** Tactile score button mirroring the watchOS ScoreButtonStyle. */
@Composable
fun ScoreButton(
    label: String,
    fill: Color,
    foreground: Color,
    modifier: Modifier = Modifier,
    onClick: () -> Unit,
) {
    Box(
        modifier = modifier
            .heightIn(min = 42.dp)
            .clip(RoundedCornerShape(11.dp))
            .background(fill)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = label,
            color = foreground,
            fontWeight = FontWeight.SemiBold,
            fontSize = 18.sp,
        )
    }
}

/** Thin segmented progress bar showing per-station hit quality. */
@Composable
fun StationProgressBar(
    total: Int,
    current: Int,
    hitsPerStation: List<Int>,
    maxHits: Int,
    modifier: Modifier = Modifier,
) {
    val spacing = if (total > 10) 1.5.dp else 3.dp
    Row(
        modifier = modifier.fillMaxWidth().height(4.dp),
        horizontalArrangement = Arrangement.spacedBy(spacing),
    ) {
        for (i in 0 until maxOf(total, 1)) {
            val color = when {
                i < current -> {
                    val hits = hitsPerStation.getOrElse(i) { 0 }
                    val ratio = if (maxHits > 0) hits.toDouble() / maxHits else 0.0
                    DgputtColors.Hit.copy(alpha = (0.3 + 0.7 * ratio).toFloat())
                }
                i == current -> DgputtColors.Yellow
                else -> DgputtColors.TextMuted.copy(alpha = 0.22f)
            }
            Box(
                modifier = Modifier
                    .weight(1f)
                    .height(4.dp)
                    .clip(RoundedCornerShape(2.dp))
                    .background(color),
            )
        }
    }
}

/** Thin bar showing progress toward a hit target (open-ended games). */
@Composable
fun HitsProgressBar(hits: Int, target: Int, modifier: Modifier = Modifier) {
    val fraction = if (target > 0) (hits.toFloat() / target).coerceIn(0f, 1f) else 0f
    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(4.dp)
            .clip(RoundedCornerShape(2.dp))
            .background(DgputtColors.TextMuted.copy(alpha = 0.22f)),
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth(fraction)
                .height(4.dp)
                .clip(RoundedCornerShape(2.dp))
                .background(DgputtColors.Hit),
        )
    }
}

/** A labelled statistic in a compact card. */
@Composable
fun StatTile(
    label: String,
    value: String,
    modifier: Modifier = Modifier,
    accent: Color = DgputtColors.TextPrimary,
) {
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(12.dp))
            .background(DgputtColors.Surface)
            .padding(vertical = 6.dp, horizontal = 4.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(
            text = label.uppercase(),
            color = DgputtColors.TextMuted,
            fontSize = 10.sp,
            fontWeight = FontWeight.SemiBold,
            textAlign = TextAlign.Center,
        )
        Text(
            text = value,
            color = accent,
            fontSize = 18.sp,
            fontWeight = FontWeight.Bold,
            textAlign = TextAlign.Center,
        )
    }
}
