package com.erlendjohnsen.dgputt.wear.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.Icon
import androidx.wear.compose.material.Text
import com.erlendjohnsen.dgputt.wear.ui.theme.DgputtColors

/** A game entry card with a colored icon chip and title. */
@Composable
fun GameCard(info: GameInfo, onClick: () -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(DgputtColors.Surface)
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Box(
            modifier = Modifier
                .size(34.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(info.color),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = info.icon,
                contentDescription = info.title,
                tint = DgputtColors.OnYellow,
                modifier = Modifier.size(20.dp),
            )
        }
        Text(
            text = info.title,
            color = DgputtColors.TextPrimary,
            fontSize = 16.sp,
            fontWeight = FontWeight.SemiBold,
        )
    }
}

/** A plain tappable surface card with a title and optional subtitle. */
@Composable
fun MenuCard(
    title: String,
    onClick: () -> Unit,
    subtitle: String? = null,
    fill: Color = DgputtColors.Surface,
    titleColor: Color = DgputtColors.TextPrimary,
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .background(fill)
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 10.dp),
    ) {
        Text(text = title, color = titleColor, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
        if (subtitle != null) {
            Text(text = subtitle, color = DgputtColors.TextMuted, fontSize = 12.sp)
        }
    }
}

/** Full-width primary action button. */
@Composable
fun PrimaryButton(
    label: String,
    onClick: () -> Unit,
    fill: Color = DgputtColors.Yellow,
    foreground: Color = DgputtColors.OnYellow,
) {
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(22.dp))
            .background(fill)
            .clickable(onClick = onClick)
            .padding(vertical = 12.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(text = label, color = foreground, fontSize = 16.sp, fontWeight = FontWeight.Bold)
    }
}

/** Small centered screen title. */
@Composable
fun ScreenTitle(text: String) {
    Text(
        text = text,
        color = DgputtColors.TextPrimary,
        fontSize = 18.sp,
        fontWeight = FontWeight.Bold,
    )
}
