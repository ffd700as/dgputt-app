import 'package:dgputt/components/games/share/share_card_frame.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

/// The chrome every share card wears: the raised light surface, the brand mark
/// and nationality flag along the top, and the `@dgputt` / date footer under a
/// hairline.
///
/// Only the middle of a card is its own - the session card's score block, the
/// recap's month table. Everything around it is what makes the two read as the
/// same object posted twice, so it lives here rather than being kept in step by
/// hand in each card.
///
/// [contentBuilder] is called *below* the [ShareCardFrame], so a card's content
/// resolves `context.appColors` against the frame's locked light palette rather
/// than the viewer's theme.
class ShareCardShell extends StatelessWidget {
  const ShareCardShell({
    super.key,
    required this.date,
    required this.contentBuilder,
    this.flag,
    this.contentAlignment = Alignment.center,
  });

  /// Date stamped in the footer.
  final DateTime date;

  /// Country flag emoji shown top-right, when the player has a nationality set.
  final String? flag;

  /// Where the content block sits in the space between header and footer.
  final Alignment contentAlignment;

  /// Builds the card's own middle block, laid out against [contentWidth].
  final WidgetBuilder contentBuilder;

  /// Width the content is authored against: the canvas less the shell's own
  /// horizontal padding.
  static const double contentWidth = ShareCardFrame.canvasWidth - 64;

  /// The neutral hairline the cards rule their tables with, derived from the
  /// content colour token so it tracks the locked palette.
  static Color divider(BuildContext context) =>
      context.appColors.textPrimary.withValues(alpha: 0.08);

  /// The card's date stamp, e.g. `31 Jul 2026`.
  ///
  /// Deliberately English-only rather than locale-formatted: a card is a shared
  /// image that must read identically for everyone who sees it, not app chrome
  /// that follows the viewer's locale.
  static String formatDate(DateTime d) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    return ShareCardFrame(child: Builder(builder: _card));
  }

  Widget _card(BuildContext context) {
    final colors = context.appColors;
    // Subtle neutral hairline/divider derived from the content colour token
    // (the reference used a translucent near-black; textPrimary is its token).
    final hairline = colors.textPrimary.withValues(alpha: 0.14);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: hairline, width: 2),
        boxShadow: [
          BoxShadow(
            color: colors.textPrimary.withValues(alpha: 0.16),
            blurRadius: 48,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      padding: EdgeInsets.all(context.appSpacing.verticalXl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: brand mark (square asset clipped to a circle) top-left,
          // and the player's nationality flag top-right when set.
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ClipOval(
                child: Image.asset(
                  'assets/images/dgp_logo.png',
                  width: 99,
                  height: 99,
                  fit: BoxFit.cover,
                ),
              ),
              if (flag != null && flag!.trim().isNotEmpty)
                Text(flag!, style: const TextStyle(fontSize: 84, height: 1)),
            ],
          ),
          // The content is sized for its fullest case; scale-down guards the
          // edge cases rather than letting the card overflow.
          Expanded(
            child: Align(
              alignment: contentAlignment,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: contentWidth,
                  child: Builder(builder: contentBuilder),
                ),
              ),
            ),
          ),
          // Footer: divider + @dgputt / date.
          Container(height: 1, color: divider(context)),
          const VerticalGap.custom(14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '@dgputt',
                style: context.appText.body.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 51,
                  color: colors.textPrimary,
                ),
              ),
              Text(
                formatDate(date),
                style: context.appText.body.copyWith(
                  fontWeight: FontWeight.w500,
                  fontSize: 36,
                  color: colors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
