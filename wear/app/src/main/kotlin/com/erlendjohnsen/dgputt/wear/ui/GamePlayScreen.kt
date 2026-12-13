package com.erlendjohnsen.dgputt.wear.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.VerticalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.Text
import com.erlendjohnsen.dgputt.wear.GameManager
import com.erlendjohnsen.dgputt.wear.games.GameState
import com.erlendjohnsen.dgputt.wear.ui.theme.DgputtColors
import kotlinx.coroutines.launch
import kotlin.math.roundToInt

/**
 * 2D-paged gameplay, mirroring the watchOS layout:
 * - Horizontal: page 0 = controls, page 1 = gameplay (default focus).
 * - Vertical (within gameplay): page 0 = score entry, pages 1+ = stat pages.
 *
 * Each leaf page is a [WearList], so it has its own scrollbar and round-safe
 * padding (Wear quality guidelines).
 */
@Composable
fun GamePlayScreen(vm: GameManager) {
    val state = vm.uiState ?: return
    val gameId = vm.activeGameId ?: return

    var showTags by remember { mutableStateOf(false) }
    if (showTags) {
        TagPickerScreen(vm, onDone = { showTags = false })
        return
    }

    val horizontal = rememberPagerState(initialPage = 1, pageCount = { 2 })
    val scope = rememberCoroutineScope()

    HorizontalPager(state = horizontal, modifier = Modifier.fillMaxSize()) { page ->
        when (page) {
            0 -> ControlsPage(
                vm = vm,
                state = state,
                gameId = gameId,
                onTags = { showTags = true },
                onFinishEarly = {
                    vm.finishEarly()
                    scope.launch { horizontal.animateScrollToPage(1) }
                },
            )
            else -> GameplayPager(vm, state, gameId)
        }
    }
}

// --- Horizontal page 0: controls ---------------------------------------------

@Composable
private fun ControlsPage(
    vm: GameManager,
    state: GameState,
    gameId: String,
    onTags: () -> Unit,
    onFinishEarly: () -> Unit,
) {
    WearList {
        item {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text("ROUND", color = DgputtColors.TextMuted, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
                Text(
                    "${state.score} · ${state.percent.roundToInt()}%",
                    color = DgputtColors.TextPrimary,
                    fontSize = 18.sp,
                    fontWeight = FontWeight.Bold,
                )
            }
        }
        item {
            MenuCard(
                title = if (vm.chosenTags.isEmpty()) "Tags" else "Tags · ${vm.chosenTags.size}",
                onClick = onTags,
            )
        }
        if (gameId == "hundred" && state.gameInit > 0 && !state.isFinished) {
            item {
                MenuCard(
                    title = "Finish early",
                    onClick = onFinishEarly,
                    fill = DgputtColors.Warning,
                    titleColor = DgputtColors.OnYellow,
                )
            }
        }
        item {
            MenuCard(
                title = "Cancel",
                onClick = { vm.cancelRound() },
                fill = DgputtColors.Miss,
                titleColor = DgputtColors.OnAccent,
            )
        }
    }
}

// --- Horizontal page 1: gameplay + vertical stat pages -----------------------

@Composable
private fun GameplayPager(vm: GameManager, state: GameState, gameId: String) {
    val statPages = statPagesFor(gameId, state, vm.roundStats)
    val vertical = rememberPagerState(initialPage = 0, pageCount = { statPages.size + 1 })

    VerticalPager(state = vertical, modifier = Modifier.fillMaxSize()) { page ->
        if (page == 0) {
            ScoreEntryPage(vm, state, gameId)
        } else {
            statPages[page - 1]()
        }
    }
}

@Composable
private fun ScoreEntryPage(vm: GameManager, state: GameState, gameId: String) {
    val accent = GameCatalog.info(gameId)?.color ?: DgputtColors.Yellow
    val isHundred = gameId == "hundred"

    WearList {
        item {
            if (isHundred) {
                HitsProgressBar(hits = state.score, target = 100)
            } else {
                StationProgressBar(
                    total = state.finishedInit,
                    current = state.gameInit,
                    hitsPerStation = state.hitsPerSequence,
                    maxHits = state.maxHits,
                )
            }
        }

        if (state.isFinished) {
            item { Text("Round complete", color = DgputtColors.Hit, fontSize = 15.sp, fontWeight = FontWeight.Bold) }
            item {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    when (gameId) {
                        "jyly" -> {
                            StatTile("Score", "${state.score}", Modifier.weight(1f))
                            StatTile("Hits", "${state.hits}/${state.putts}", Modifier.weight(1f), DgputtColors.Yellow)
                        }
                        "hundred" -> {
                            StatTile("Hits", "${state.hits}/100", Modifier.weight(1f))
                            StatTile("Putts", "${state.putts}", Modifier.weight(1f), DgputtColors.Yellow)
                        }
                        else -> {
                            StatTile("Score", "${state.score}/${state.putts}", Modifier.weight(1f))
                            StatTile("Hit %", "${state.percent.roundToInt()}%", Modifier.weight(1f), DgputtColors.Yellow)
                        }
                    }
                }
            }
            item { PrimaryButton(label = "Save", onClick = { vm.finishRound() }, fill = DgputtColors.Hit, foreground = DgputtColors.OnAccent) }
            item { MenuCard(title = "Undo", onClick = { vm.undoLast() }, fill = DgputtColors.SurfaceRaised) }
        } else {
            item {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(roundLabel(state, gameId), color = DgputtColors.TextMuted, fontSize = 10.sp, fontWeight = FontWeight.SemiBold)
                    Text(state.currentDistanceLabel, color = DgputtColors.Yellow, fontSize = 22.sp, fontWeight = FontWeight.Black)
                }
            }
            item { GameplayScoreGrid(state, onScore = { vm.scoreHits(it) }, onUndo = { vm.undoLast() }) }
            item { Text(scoreLine(state, gameId), color = DgputtColors.TextMuted, fontSize = 11.sp, textAlign = TextAlign.Center) }
        }
    }
}

@Composable
private fun GameplayScoreGrid(state: GameState, onScore: (Int) -> Unit, onUndo: () -> Unit) {
    val values = (0..state.maxHits).toList()
    Column(modifier = Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(5.dp)) {
        values.chunked(3).forEach { row ->
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                row.forEach { hits ->
                    ScoreButton(
                        label = "$hits",
                        fill = scoreFill(hits, state.maxHits),
                        foreground = scoreForeground(hits, state.maxHits),
                        modifier = Modifier.weight(1f),
                    ) { onScore(hits) }
                }
                repeat(3 - row.size) { Box(Modifier.weight(1f)) }
            }
        }
        if (state.gameInit > 0) {
            ScoreButton(
                label = "Undo",
                fill = DgputtColors.SurfaceRaised,
                foreground = DgputtColors.Warning,
                modifier = Modifier.fillMaxWidth(),
            ) { onUndo() }
        }
    }
}

private fun scoreFill(hits: Int, maxHits: Int): Color = when {
    hits == 0 -> DgputtColors.Miss
    hits == maxHits -> DgputtColors.Hit
    else -> DgputtColors.Hit.copy(alpha = (0.12f + hits.toFloat() / maxHits * 0.5f))
}

private fun scoreForeground(hits: Int, maxHits: Int): Color =
    if (hits == 0 || hits == maxHits) DgputtColors.OnAccent else DgputtColors.TextPrimary

private fun roundLabel(state: GameState, gameId: String): String {
    if (gameId == "hundred") return "ROUND ${state.gameInit + 1}"
    val word = if (gameId == "stormputt") "STATION" else "ROUND"
    return "$word ${minOf(state.gameInit + 1, state.finishedInit)}/${state.finishedInit}"
}

private fun scoreLine(state: GameState, gameId: String): String = when (gameId) {
    "jyly" -> "Score ${state.score} · ${(state.finishedInit - state.gameInit) * 5} putts left"
    "hundred" -> "${state.hits}/100 hits · ${state.putts} putts"
    else -> "Score ${state.score} · ${state.percent.roundToInt()}%"
}
