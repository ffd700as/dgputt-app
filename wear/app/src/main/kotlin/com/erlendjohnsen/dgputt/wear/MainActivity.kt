package com.erlendjohnsen.dgputt.wear

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.lifecycle.viewmodel.compose.viewModel
import com.erlendjohnsen.dgputt.wear.ui.AppRoot
import com.erlendjohnsen.dgputt.wear.ui.theme.DgputtWearTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            DgputtWearTheme {
                val vm: GameManager = viewModel()
                AppRoot(vm)
            }
        }
    }
}
