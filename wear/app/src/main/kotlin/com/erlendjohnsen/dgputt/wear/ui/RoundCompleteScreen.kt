package com.erlendjohnsen.dgputt.wear.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.Icon
import androidx.wear.compose.material.Text
import com.erlendjohnsen.dgputt.wear.GameManager
import com.erlendjohnsen.dgputt.wear.ui.theme.DgputtColors
import kotlin.math.roundToInt

@Composable
fun RoundCompleteScreen(vm: GameManager) {
    val result = vm.lastResult
    val info = result?.game?.let { GameCatalog.info(vm.activeGameId ?: it) }
    val isHundred = result?.game == "Hundred"

    WearList {
        item {
            Icon(
                imageVector = Icons.Filled.CheckCircle,
                contentDescription = null,
                tint = DgputtColors.Hit,
                modifier = Modifier.size(40.dp),
            )
        }
        item { ScreenTitle(info?.title ?: (result?.game ?: "Done")) }

        if (result != null) {
            item {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    if (isHundred) {
                        StatTile("Putts", result.putts.toString(), Modifier.weight(1f), DgputtColors.Hit)
                        StatTile("Hits", result.hits.toString(), Modifier.weight(1f))
                    } else {
                        StatTile("Score", result.score.toString(), Modifier.weight(1f), DgputtColors.Hit)
                        StatTile("Hit %", "${result.percent.roundToInt()}", Modifier.weight(1f))
                    }
                }
            }
        }

        item {
            Text(
                // The result is always queued locally; only delivery depends on the phone.
                text = if (vm.reachable) "Saved to phone" else "Saved · syncs when your phone is near",
                color = DgputtColors.TextMuted,
                fontSize = 12.sp,
                textAlign = TextAlign.Center,
            )
        }
        item { PrimaryButton(label = "Done", onClick = { vm.reset() }) }
    }
}
