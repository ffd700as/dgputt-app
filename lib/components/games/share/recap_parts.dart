import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// The pieces a recap is built from, shared by the share card and the
/// in-app popup.
///
/// The two surfaces are drawn at different sizes - the card against its fixed
/// 1080px canvas, the popup at reading size - but they are the same recap and
/// have to say the same thing the same way. Each part takes a [scale] and is
/// authored at the card's size, so the popup gets the card's proportions by
/// construction rather than by keeping a second copy of the layout in step.
///
/// The type scale below is the card's. It is public because the popup derives
/// its own scale factor from [RecapType.title].
abstract final class RecapType {
  static const double title = 68;
  static const double putts = 190;
  static const double puttsLabel = 32;
  static const double activity = 46;
  static const double puttsGain = 34;
  static const double activityGain = 38;
}

/// The "July recap" badge: brand-yellow pill with a dark calendar disc.
///
/// [AppColorsTheme.onPrimary] keeps the content dark on the yellow in both
/// themes; on the card's locked light palette it resolves to the same value the
/// body text uses.
class RecapTitlePill extends StatelessWidget {
  const RecapTitlePill({super.key, required this.recap, this.scale = 1});

  final Recap recap;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final fontSize = RecapType.title * scale;
    return Container(
      padding: EdgeInsets.fromLTRB(
        14 * scale,
        14 * scale,
        32 * scale,
        14 * scale,
      ),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 88 * scale,
            height: 88 * scale,
            decoration: BoxDecoration(
              color: colors.onPrimary,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.calendar_month,
              size: 48 * scale,
              color: colors.primary,
            ),
          ),
          HorizontalGap.custom(16 * scale),
          Text(
            recap.title,
            style: context.appText.heading1.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: fontSize,
              height: 1,
              letterSpacing: -0.01 * fontSize,
              color: colors.onPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// The period's putt count, what it counts, and the gain on the period before.
class RecapHeadline extends StatelessWidget {
  const RecapHeadline({super.key, required this.recap, this.scale = 1});

  final Recap recap;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final puttsFontSize = RecapType.putts * scale;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          recap.puttsText,
          style: context.appText.heading1.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: puttsFontSize,
            height: 1,
            letterSpacing: -0.02 * puttsFontSize,
            color: colors.textPrimary,
          ),
        ),
        VerticalGap.custom(8 * scale),
        Text(
          recap.puttsLabel,
          style: context.appText.bodySmall.copyWith(
            fontSize: RecapType.puttsLabel * scale,
            color: colors.textPrimary,
          ),
        ),
        if (recap.puttsDelta != null) ...[
          VerticalGap.custom(8 * scale),
          RecapChange(
            '${recap.puttsDeltaText} vs ${recap.previousName}',
            fontSize: RecapType.puttsGain * scale,
          ),
        ],
      ],
    );
  }
}

/// How often the player putted in the period, and the gain on the period
/// before.
class RecapActivityPill extends StatelessWidget {
  const RecapActivityPill({super.key, required this.recap, this.scale = 1});

  final Recap recap;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final fontSize = RecapType.activity * scale;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 40 * scale,
        vertical: 18 * scale,
      ),
      decoration: BoxDecoration(
        color: colors.textPrimary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.event_available, size: fontSize, color: colors.textMuted),
          HorizontalGap.custom(16 * scale),
          Text(
            recap.activityLabel,
            style: context.appText.heading2.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: fontSize,
              height: 1,
              color: colors.textPrimary,
            ),
          ),
          if (recap.activityDelta != null) ...[
            HorizontalGap.custom(16 * scale),
            RecapChange(
              '${recap.activityDelta}',
              fontSize: RecapType.activityGain * scale,
            ),
          ],
        ],
      ),
    );
  }
}

/// A comparison: the arrow, then the amount. The arrow is the sign, so the text
/// needs no plus or minus.
///
/// With [fontSize] set it draws at that fixed size, for the card's canvas and
/// the popup's scaled headline. Left null it follows the app's own body type,
/// for the popup's table where the surrounding text scales with the reader's
/// settings.
class RecapChange extends StatelessWidget {
  const RecapChange(this.text, {super.key, this.fontSize, this.isDrop = false});

  final String text;

  /// Points the arrow down, in the error color.
  final bool isDrop;
  final double? fontSize;

  /// The change on a distance's baseline, or nothing when it didn't clearly
  /// move.
  static Widget? forHitPct(double? delta, {double? fontSize}) {
    if (delta == null) return null;
    return RecapChange(
      '${delta.abs().round()}%',
      fontSize: fontSize,
      isDrop: delta < 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = isDrop ? context.appColors.error : context.appColors.success;
    final size = fontSize;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isDrop ? Icons.arrow_downward : Icons.arrow_upward,
          size: size ?? 14,
          color: color,
          semanticLabel: isDrop ? 'Down' : 'Up',
        ),
        HorizontalGap.custom(size == null ? 0 : 4),
        if (size == null)
          AppText.bodySmall(text, color: color, fontWeight: FontWeight.bold)
        else
          Text(
            text,
            style: context.appText.body.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: size,
              height: 1,
              color: color,
            ),
          ),
      ],
    );
  }
}

/// One line of the distance table, so the header and the data rows share a
/// column grid on both surfaces.
///
/// The gain against the rolling average gets a column of its own rather than
/// trailing the hit rate: the percentages then land on the same right edge down
/// the whole table whether or not a distance improved, which is what makes the
/// column scannable.
class RecapTableRow extends StatelessWidget {
  const RecapTableRow({
    super.key,
    required this.distance,
    required this.putts,
    required this.hitPct,
    this.delta,
    this.deltaInset = 8,
  });

  final Widget distance;
  final Widget putts;
  final Widget hitPct;

  /// The change marker, absent on any distance that didn't clearly move. On the
  /// header row, what the changes are measured against.
  final Widget? delta;

  /// Space between the hit-rate column and the gain beside it.
  final double deltaInset;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(flex: 11, child: distance),
        Expanded(
          flex: 11,
          child: Align(alignment: Alignment.centerRight, child: putts),
        ),
        Expanded(
          flex: 9,
          child: Align(alignment: Alignment.centerRight, child: hitPct),
        ),
        Expanded(
          flex: 7,
          child: Padding(
            padding: EdgeInsets.only(left: deltaInset),
            child: Align(
              alignment: Alignment.centerLeft,
              child: delta ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }
}
