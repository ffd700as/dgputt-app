package com.erlendjohnsen.dgputt.wear.ui

import androidx.compose.runtime.Composable
import androidx.wear.compose.foundation.lazy.items
import com.erlendjohnsen.dgputt.wear.GameManager
import com.erlendjohnsen.dgputt.wear.data.WearTag
import com.erlendjohnsen.dgputt.wear.ui.theme.DgputtColors

@Composable
fun TagPickerScreen(vm: GameManager, onDone: () -> Unit) {
    val tags = vm.userState?.tags ?: WearTag.defaults
    WearList {
        item { ScreenTitle("Tags") }
        items(tags) { tag ->
            val selected = vm.chosenTags.contains(tag.title)
            MenuCard(
                title = tag.title,
                subtitle = tag.category,
                onClick = { vm.toggleTag(tag.title) },
                fill = if (selected) DgputtColors.Hit else DgputtColors.Surface,
                titleColor = if (selected) DgputtColors.OnAccent else DgputtColors.TextPrimary,
            )
        }
        item { PrimaryButton(label = "Done", onClick = onDone) }
    }
}
