import 'package:dgputt/components/games/share/monthly_recap_parts.dart';
import 'package:dgputt/components/games/share/share_card_shell.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/monthly_recap.dart';
import 'package:material_ui/material_ui.dart';

/// The month's recap as a share card - the same fixed sticker the session cards
/// use, with the month's headline numbers over a distance breakdown.
///
/// Wears the common [ShareCardShell] like every share card, so it renders
/// identically in the preview and the 1080px export regardless of the viewer's
/// theme or text-size settings. The headline pieces come from
/// [monthly_recap_parts], which the in-app popup draws from too.
class MonthlyRecapCard extends StatelessWidget {
  const MonthlyRecapCard({super.key, required this.recap, this.flag});

  final MonthlyRecap recap;

  /// Optional country flag emoji from the player's profile.
  final String? flag;

  /// Height of one distance row. Fixed so the table reads the same whether the
  /// month filled all six rows or only two.
  static const double _rowHeight = 78;

  @override
  Widget build(BuildContext context) {
    return ShareCardShell(
      date: recap.endOfMonth,
      flag: flag,
      contentBuilder: _content,
    );
  }

  Widget _content(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(child: RecapMonthPill(month: recap.month)),
        const VerticalGap.xLarge(),
        RecapHeadline(recap: recap),
        const VerticalGap.large(),
        Center(child: RecapDaysPill(recap: recap)),
        const VerticalGap.large(),
        _table(context),
        const VerticalGap.medium(),
      ],
    );
  }

  /// The distance breakdown, on its own raised surface.
  Widget _table(BuildContext context) {
    final colors = context.appColors;
    final divider = ShareCardShell.divider(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: colors.textPrimary.withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(28, 18, 28, 18),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: divider)),
            ),
            child: RecapTableRow(
              distance: _header(context, 'DISTANCE', TextAlign.left),
              putts: _header(context, 'PUTTS', TextAlign.right),
              hitPct: _header(context, 'HIT %', TextAlign.right),
              deltaInset: 16,
            ),
          ),
          for (var i = 0; i < recap.rows.length; i++)
            Container(
              height: _rowHeight,
              padding: const EdgeInsets.symmetric(horizontal: 28),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: i == recap.rows.length - 1
                        ? Colors.transparent
                        : divider,
                  ),
                ),
              ),
              child: RecapTableRow(
                distance: Text(
                  recap.rows[i].distance,
                  style: context.appText.heading2.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 44,
                    height: 1,
                    color: colors.textPrimary,
                  ),
                ),
                putts: _value(
                  context,
                  '${recap.rows[i].putts}',
                  FontWeight.w600,
                ),
                hitPct: _value(
                  context,
                  '${recap.rows[i].hitPct.round()}%',
                  FontWeight.w700,
                ),
                delta: RecapGain.forHitPct(
                  recap.rows[i].hitPctDelta,
                  fontSize: 30,
                ),
                deltaInset: 16,
              ),
            ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, String label, TextAlign align) {
    return Text(
      label,
      textAlign: align,
      style: context.appText.label.copyWith(
        fontWeight: FontWeight.w700,
        fontSize: 26,
        height: 1,
        letterSpacing: 0.04 * 26,
        color: context.appColors.textMuted,
      ),
    );
  }

  /// A table value.
  Widget _value(BuildContext context, String value, FontWeight weight) {
    return Text(
      value,
      style: context.appText.heading2.copyWith(
        fontWeight: weight,
        fontSize: 42,
        height: 1,
        color: context.appColors.textPrimary,
      ),
    );
  }
}
