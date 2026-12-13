package com.erlendjohnsen.dgputt.wear.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.Text
import com.erlendjohnsen.dgputt.wear.data.RoundStats
import com.erlendjohnsen.dgputt.wear.games.FroysaGame
import com.erlendjohnsen.dgputt.wear.games.GameState
import com.erlendjohnsen.dgputt.wear.ui.theme.DgputtColors
import kotlin.math.roundToInt

/**
 * The vertical stat pages shown below the gameplay page, chosen per game to
 * mirror the watchOS layout. Each returned lambda renders a full-screen page
 * (a [WearList] with its own scrollbar and round-safe padding).
 */
fun statPagesFor(
    gameId: String,
    state: GameState,
    roundStats: RoundStats?,
): List<@Composable () -> Unit> = when (gameId) {
    "hundred" -> listOf(
        { HundredPacePage(state, roundStats) },
        { HundredRoundsPage(state) },
    )
    "jyly" -> listOf(
        { PacePage(state, roundStats) },
        { JylyDistancePage(state) },
        { JylyRoundsPage(state) },
    )
    "froysa" -> listOf(
        { PacePage(state, roundStats) },
        { FroysaDistancePage(state) },
        { FroysaSetsPage(state) },
    )
    "stormputt" -> listOf(
        { PacePage(state, roundStats) },
        { StormputtDistancePage(state) },
    )
    "twenty", "fifty" -> listOf(
        { PacePage(state, roundStats) },
        { RoundSheetPage(state) },
    )
    else -> listOf({ PacePage(state, roundStats) })
}

@Composable
private fun StatHeader(title: String) {
    Text(
        text = title,
        color = DgputtColors.TextMuted,
        fontSize = 10.sp,
        fontWeight = FontWeight.SemiBold,
        modifier = Modifier.fillMaxWidth(),
        textAlign = TextAlign.Center,
    )
}

@Composable
private fun FootNote(text: String) {
    Text(text = text, color = DgputtColors.TextMuted, fontSize = 11.sp, textAlign = TextAlign.Center)
}

// --- Distance / round grids --------------------------------------------------

private data class DistanceEntry(val label: String, val hits: Int, val putts: Int, val current: Boolean)

@Composable
private fun DistanceGrid(entries: List<DistanceEntry>) {
    GridLayout(entries, columns = 2) { e ->
        val played = e.putts > 0
        Column(
            modifier = Modifier
                .weight(1f)
                .heightIn(min = 44.dp)
                .clip(RoundedCornerShape(9.dp))
                .background(DgputtColors.Surface)
                .then(
                    if (e.current) {
                        Modifier.border(1.dp, DgputtColors.Yellow.copy(alpha = 0.7f), RoundedCornerShape(9.dp))
                    } else {
                        Modifier
                    },
                )
                .padding(vertical = 4.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
        ) {
            Text(
                text = if (played) "${e.hits}/${e.putts}" else "–",
                color = if (played) ratioColor(e.hits, e.putts) else DgputtColors.TextMuted,
                fontSize = 15.sp,
                fontWeight = FontWeight.SemiBold,
            )
            Text(
                text = e.label,
                color = if (e.current) DgputtColors.Yellow else DgputtColors.TextMuted,
                fontSize = 11.sp,
                fontWeight = if (e.current) FontWeight.Bold else FontWeight.Medium,
            )
        }
    }
}

@Composable
private fun RoundSheetGrid(
    rounds: Int,
    completed: Int,
    hitsPerRound: List<Int>,
    maxHits: Int,
    columns: Int,
) {
    GridLayout((0 until rounds).toList(), columns = columns, spacing = 3.dp) { i ->
        val done = i < completed
        val current = i == completed
        val hits = if (done && i < hitsPerRound.size) hitsPerRound[i] else 0
        val ratio = if (maxHits > 0) hits.toFloat() / maxHits else 0f
        Box(
            modifier = Modifier
                .weight(1f)
                .heightIn(min = 24.dp)
                .clip(RoundedCornerShape(6.dp))
                .background(
                    if (done) DgputtColors.Hit.copy(alpha = 0.15f + 0.55f * ratio) else DgputtColors.Surface,
                )
                .then(
                    if (current) {
                        Modifier.border(1.dp, DgputtColors.Yellow, RoundedCornerShape(6.dp))
                    } else {
                        Modifier
                    },
                )
                .padding(2.dp),
            contentAlignment = Alignment.Center,
        ) {
            Text(
                text = if (done) "$hits" else "·",
                color = if (done) DgputtColors.TextPrimary else DgputtColors.TextMuted,
                fontSize = 13.sp,
                fontWeight = FontWeight.SemiBold,
            )
        }
    }
}

/** Lays [items] out in rows of [columns], padding short rows to keep cell widths even. */
@Composable
private fun <T> GridLayout(
    items: List<T>,
    columns: Int,
    spacing: Dp = 5.dp,
    cell: @Composable RowScope.(T) -> Unit,
) {
    Column(
        modifier = Modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(spacing),
    ) {
        items.chunked(columns).forEach { row ->
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(spacing),
            ) {
                row.forEach { item -> cell(item) }
                repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

// --- Pace pages --------------------------------------------------------------

@Composable
private fun PacePage(state: GameState, roundStats: RoundStats?) {
    val stats = roundStats?.takeIf { it.statsKey == state.statsKey }
    val projected: Double? = if (state.gameInit > 0 && !state.isFinished) {
        state.score.toDouble() / state.gameInit * state.finishedInit
    } else {
        null
    }
    WearList {
        item { StatHeader("PACE") }
        item {
            Text("${state.score}", color = DgputtColors.TextPrimary, fontSize = 26.sp, fontWeight = FontWeight.Black)
        }
        item {
            Text(
                text = when {
                    state.isFinished -> "Final score"
                    projected != null -> "On pace for ${projected.roundToInt()}"
                    else -> "of max ${state.maxScore}"
                },
                color = when {
                    state.isFinished -> DgputtColors.Hit
                    projected != null -> DgputtColors.Yellow
                    else -> DgputtColors.TextMuted
                },
                fontSize = 11.sp,
                fontWeight = FontWeight.Medium,
            )
        }
        item {
            PaceBar(
                score = state.score,
                projected = projected,
                maxScore = state.maxScore,
                avg = stats?.avgScore,
                pb = stats?.pbScore,
            )
        }
        item {
            if (stats != null) {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    LegendDot(DgputtColors.TextMuted, "Avg ${stats.avgScore.roundToInt()}")
                    if (stats.pbScore > 0) LegendDot(DgputtColors.Yellow, "PB ${stats.pbScore}")
                }
            } else {
                Text("Avg & PB sync from phone", color = DgputtColors.TextMuted.copy(alpha = 0.7f), fontSize = 10.sp)
            }
        }
    }
}

@Composable
private fun HundredPacePage(state: GameState, roundStats: RoundStats?) {
    val stats = roundStats?.takeIf { it.statsKey == state.statsKey }
    WearList {
        item { StatHeader("PACE") }
        item { Text("${state.score}/100", color = DgputtColors.TextPrimary, fontSize = 24.sp, fontWeight = FontWeight.Black) }
        item { Text("${state.putts} putts used", color = DgputtColors.TextMuted, fontSize = 11.sp) }
        item { PaceBar(score = state.score, projected = null, maxScore = 100, avg = null, pb = null) }
        item {
            if (stats != null) {
                FootNote(
                    if (stats.pbScore > 0) {
                        "Avg ${stats.avgScore.roundToInt()} putts · PB ${stats.pbScore} putts"
                    } else {
                        "Avg ${stats.avgScore.roundToInt()} putts"
                    },
                )
            } else {
                Text("Avg & PB sync from phone", color = DgputtColors.TextMuted.copy(alpha = 0.7f), fontSize = 10.sp)
            }
        }
    }
}

@Composable
private fun PaceBar(score: Int, projected: Double?, maxScore: Int, avg: Double?, pb: Int?) {
    fun frac(v: Double): Float = if (maxScore > 0) (v / maxScore).coerceIn(0.0, 1.0).toFloat() else 0f
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(16.dp)
            .clip(RoundedCornerShape(8.dp))
            .background(DgputtColors.SurfaceRaised),
    ) {
        projected?.let {
            Box(
                Modifier.fillMaxWidth(frac(it)).fillMaxHeight()
                    .clip(RoundedCornerShape(8.dp)).background(DgputtColors.Hit.copy(alpha = 0.25f)),
            )
        }
        if (score > 0) {
            Box(
                Modifier.fillMaxWidth(frac(score.toDouble()).coerceAtLeast(0.03f)).fillMaxHeight()
                    .clip(RoundedCornerShape(8.dp)).background(DgputtColors.Hit),
            )
        }
        avg?.let { if (it > 0) PaceMarker(frac(it), DgputtColors.TextMuted) }
        pb?.let { if (it > 0) PaceMarker(frac(it.toDouble()), DgputtColors.Yellow) }
    }
}

@Composable
private fun PaceMarker(fraction: Float, color: Color) {
    Row(Modifier.fillMaxSize()) {
        Spacer(Modifier.weight(fraction.coerceIn(0.001f, 0.999f)))
        Box(Modifier.width(2.5.dp).fillMaxHeight().background(color))
        Spacer(Modifier.weight((1f - fraction).coerceIn(0.001f, 0.999f)))
    }
}

@Composable
private fun LegendDot(color: Color, label: String) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(3.dp)) {
        Box(Modifier.width(5.dp).height(5.dp).clip(RoundedCornerShape(3.dp)).background(color))
        Text(label, color = DgputtColors.TextMuted, fontSize = 10.sp, fontWeight = FontWeight.Medium)
    }
}

// --- Per-game stat pages -----------------------------------------------------

@Composable
private fun StormputtDistancePage(state: GameState) {
    val entries = (0 until state.finishedInit).map { i ->
        DistanceEntry(
            label = state.distances.getOrElse(i) { "${i + 1}" },
            hits = state.hitsPerDst.getOrElse(i + 1) { 0 },
            putts = state.puttsPerDst.getOrElse(i + 1) { 0 },
            current = i == state.gameInit && !state.isFinished,
        )
    }
    WearList {
        item { StatHeader("PER DISTANCE") }
        item { DistanceGrid(entries) }
    }
}

@Composable
private fun RoundSheetPage(state: GameState) {
    WearList {
        item { StatHeader("ROUNDS · ${state.currentDistanceLabel}") }
        item {
            RoundSheetGrid(
                rounds = state.finishedInit,
                completed = state.gameInit,
                hitsPerRound = state.hitsPerSequence,
                maxHits = state.maxHits,
                columns = 5,
            )
        }
        item { FootNote("Score ${state.score}/${state.putts} · ${state.percent.roundToInt()}%") }
    }
}

@Composable
private fun JylyDistancePage(state: GameState) {
    val entries = (0 until 6).map { i ->
        val idx = i + 1 + 5 * state.dstIndex
        DistanceEntry(
            label = state.distances.getOrElse(i) { "${i + 1}" },
            hits = state.hitsPerDst.getOrElse(idx) { 0 },
            putts = state.puttsPerDst.getOrElse(idx) { 0 },
            current = i == state.currentDstLabelIndex && !state.isFinished,
        )
    }
    WearList {
        item { StatHeader("PER DISTANCE") }
        item { DistanceGrid(entries) }
    }
}

@Composable
private fun JylyRoundsPage(state: GameState) {
    val puttsLeft = (state.finishedInit - state.gameInit) * 5
    WearList {
        item { StatHeader("ROUNDS") }
        item {
            RoundSheetGrid(
                rounds = 20,
                completed = state.gameInit,
                hitsPerRound = state.hitsPerSequence,
                maxHits = state.maxHits,
                columns = 5,
            )
        }
        item { FootNote(if (puttsLeft > 0) "$puttsLeft putts left" else "Score ${state.score} · ${state.percent.roundToInt()}%") }
    }
}

@Composable
private fun FroysaDistancePage(state: GameState) {
    val entries = FroysaGame.patternIndices.map { dstIndex ->
        DistanceEntry(
            label = state.distances.getOrElse(dstIndex) { "$dstIndex" },
            hits = state.hitsPerDst.getOrElse(dstIndex) { 0 },
            putts = state.puttsPerDst.getOrElse(dstIndex) { 0 },
            current = !state.isFinished && FroysaGame.dstIndexForRound(state.gameInit) == dstIndex,
        )
    }
    WearList {
        item { StatHeader("PER DISTANCE") }
        item { DistanceGrid(entries) }
    }
}

@Composable
private fun FroysaSetsPage(state: GameState) {
    val currentSet = minOf(state.gameInit / 4, 4)
    val puttsLeft = (state.finishedInit - state.gameInit) * 5
    val entries = (0 until 5).map { set ->
        val start = set * 4
        val hits = (start until minOf(start + 4, 20)).sumOf { state.hitsPerSequence.getOrElse(it) { 0 } }
        val complete = state.gameInit >= (set + 1) * 4
        val current = set == currentSet && !state.isFinished
        DistanceEntry(
            label = "Set ${set + 1}",
            hits = hits,
            putts = if (complete || hits > 0 || current) 20 else 0,
            current = current,
        )
    }
    WearList {
        item { StatHeader("SETS") }
        item { DistanceGrid(entries) }
        item { FootNote(if (puttsLeft > 0) "$puttsLeft putts left" else "Score ${state.score} · ${state.percent.roundToInt()}%") }
    }
}

@Composable
private fun HundredRoundsPage(state: GameState) {
    val total = state.gameInit
    val window = 15
    val start = maxOf(0, total - window)
    WearList {
        item { StatHeader(if (total > window) "ROUNDS ${start + 1}–$total" else "ROUNDS") }
        if (total == 0) {
            item { Text("No putts yet", color = DgputtColors.TextMuted, fontSize = 11.sp) }
        } else {
            item {
                val hits = (start until total).map { state.hitsPerSequence.getOrElse(it) { 0 } }
                val putts = (start until total).map { state.puttsPerSequence.getOrElse(it) { 0 } }
                GridLayout(hits.indices.toList(), columns = 5, spacing = 3.dp) { i ->
                    val ratio = if (putts[i] > 0) hits[i].toFloat() / putts[i] else 0f
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .heightIn(min = 24.dp)
                            .clip(RoundedCornerShape(6.dp))
                            .background(DgputtColors.Hit.copy(alpha = 0.15f + 0.55f * ratio))
                            .padding(2.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text("${hits[i]}", color = DgputtColors.TextPrimary, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                    }
                }
            }
        }
        item { FootNote("${state.score}/100 hits · ${state.putts} putts") }
    }
}

// --- Shared -----------------------------------------------------------------

fun ratioColor(hits: Int, putts: Int): Color {
    val ratio = if (putts > 0) hits.toDouble() / putts else 0.0
    return when {
        ratio >= 0.8 -> DgputtColors.Hit
        ratio >= 0.5 -> DgputtColors.TextPrimary
        else -> DgputtColors.Miss
    }
}
