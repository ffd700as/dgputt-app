package com.erlendjohnsen.dgputt.wear.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.sp
import androidx.wear.compose.foundation.lazy.items
import androidx.wear.compose.foundation.lazy.itemsIndexed
import androidx.wear.compose.material.Text
import com.erlendjohnsen.dgputt.wear.GameManager
import com.erlendjohnsen.dgputt.wear.data.WearUserState
import com.erlendjohnsen.dgputt.wear.data.string
import com.erlendjohnsen.dgputt.wear.ui.theme.DgputtColors

@Composable
fun WaitingScreen(vm: GameManager) {
    val pending = vm.pendingConfig
    if (pending != null) {
        ReadyToStart(vm, pending)
    } else {
        StartRoundScreen(vm)
    }
}

@Composable
private fun ReadyToStart(vm: GameManager, config: Map<String, Any?>) {
    val info = config.string("game")?.let { GameCatalog.info(it) }
    WearList {
        item {
            Text(
                text = "Ready on phone",
                color = DgputtColors.TextMuted,
                fontSize = 13.sp,
                textAlign = TextAlign.Center,
            )
        }
        item { ScreenTitle(info?.title ?: (config.string("game") ?: "Game")) }
        item { PrimaryButton(label = "Start", onClick = { vm.startGame(config) }) }
        item { MenuCard(title = "Not now", onClick = { vm.dismissPendingConfig() }) }
    }
}

@Composable
private fun StartRoundScreen(vm: GameManager) {
    // The app is standalone: without a synced phone we fall back to the default
    // distances so the free games are playable straight out of the box.
    val userState = vm.userState ?: WearUserState.standaloneDefault

    var selected by remember { mutableStateOf<GameInfo?>(null) }
    val current = selected

    if (current == null) {
        WearList {
            item { ScreenTitle("dgputt") }
            items(GameCatalog.available(userState)) { info ->
                GameCard(info) {
                    when (info.id) {
                        "stormputt", "froysa" -> vm.startGame(localConfig(info.id, userState, 0))
                        else -> selected = info
                    }
                }
            }
        }
    } else {
        GameOptions(current, userState, onBack = { selected = null }) { config ->
            vm.startGame(config)
        }
    }
}

@Composable
private fun GameOptions(
    info: GameInfo,
    userState: WearUserState,
    onBack: () -> Unit,
    onStart: (Map<String, Any?>) -> Unit,
) {
    WearList {
        item { ScreenTitle(info.title) }
        if (info.id == "jyly") {
            item {
                MenuCard(title = "Normal · Rated", subtitle = "5–10 m", onClick = {
                    onStart(jylyConfig(userState, dstIndex = 0, rated = true))
                })
            }
            item {
                MenuCard(title = "Normal · Unrated", subtitle = "5–10 m", onClick = {
                    onStart(jylyConfig(userState, dstIndex = 0, rated = false))
                })
            }
            item {
                MenuCard(title = "Long · Rated", subtitle = "10–15 m", onClick = {
                    onStart(jylyConfig(userState, dstIndex = 1, rated = true))
                })
            }
        } else {
            // Distance picker over the full distance list (twenty/fifty/hundred).
            itemsIndexed(userState.dstFull) { index, label ->
                MenuCard(title = label, onClick = {
                    onStart(localConfig(info.id, userState, index))
                })
            }
        }
        item { MenuCard(title = "Back", onClick = onBack, fill = DgputtColors.SurfaceRaised) }
    }
}

// --- Local (standalone) config builders --------------------------------------

private fun localConfig(gameId: String, us: WearUserState, dstIndex: Int): Map<String, Any?> =
    when (gameId) {
        "stormputt" -> mapOf("game" to "stormputt", "distances" to ArrayList(us.dstNormal))
        "froysa" -> mapOf("game" to "froysa", "distances" to ArrayList(us.dstFull))
        "twenty", "fifty", "hundred" -> mapOf(
            "game" to gameId,
            "dstIndex" to dstIndex,
            "dstLabel" to us.dstFull.getOrElse(dstIndex) { "" },
            "distances" to ArrayList(us.dstFull),
        )
        else -> mapOf("game" to gameId)
    }

private fun jylyConfig(us: WearUserState, dstIndex: Int, rated: Boolean): Map<String, Any?> =
    mapOf(
        "game" to "jyly",
        "dstIndex" to dstIndex,
        "rated" to rated,
        "distances" to ArrayList(if (dstIndex == 0) us.dstNormal else us.dstLong),
    )
