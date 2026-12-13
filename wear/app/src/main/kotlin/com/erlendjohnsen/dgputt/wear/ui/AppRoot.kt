package com.erlendjohnsen.dgputt.wear.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import com.erlendjohnsen.dgputt.wear.GameManager
import com.erlendjohnsen.dgputt.wear.Screen

@Composable
fun AppRoot(vm: GameManager) {
    KeepScreenOn(active = vm.screen == Screen.PLAYING)

    LaunchedEffect(vm.screen) { vm.refreshReachability() }

    when (vm.screen) {
        Screen.WAITING -> WaitingScreen(vm)
        Screen.PLAYING -> GamePlayScreen(vm)
        Screen.COMPLETE -> RoundCompleteScreen(vm)
    }
}
