package com.erlendjohnsen.dgputt.wear.ui

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Diamond
import androidx.compose.material.icons.filled.DonutLarge
import androidx.compose.material.icons.filled.Lightbulb
import androidx.compose.material.icons.filled.Paid
import androidx.compose.material.icons.filled.PieChart
import androidx.compose.material.icons.filled.Thunderstorm
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import com.erlendjohnsen.dgputt.wear.data.WearUserState
import com.erlendjohnsen.dgputt.wear.ui.theme.DgputtColors

/**
 * A game that can be started directly from the watch. Icons and colors mirror
 * the Flutter/watchOS game list.
 */
data class GameInfo(
    val id: String,
    val title: String,
    val icon: ImageVector,
    val color: Color,
    val free: Boolean,
)

object GameCatalog {
    val all: List<GameInfo> = listOf(
        GameInfo("stormputt", "StormPutt", Icons.Filled.Thunderstorm, DgputtColors.Stormputt, free = true),
        GameInfo("twenty", "Twenty", Icons.Filled.PieChart, DgputtColors.Twenty, free = true),
        GameInfo("fifty", "Fifty", Icons.Filled.DonutLarge, DgputtColors.Fifty, free = true),
        GameInfo("jyly", "JYLY", Icons.Filled.Diamond, DgputtColors.Jyly, free = true),
        GameInfo("froysa", "Frøysa", Icons.Filled.Lightbulb, DgputtColors.Froysa, free = true),
        // Requires full access, like in the app.
        GameInfo("hundred", "Hundred", Icons.Filled.Paid, DgputtColors.Hundred, free = false),
    )

    fun info(id: String): GameInfo? = all.firstOrNull { it.id == id }

    fun available(userState: WearUserState?): List<GameInfo> =
        all.filter { it.free || (userState?.fullAccess == true) }
}
