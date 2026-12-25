import 'package:dgputt/components/games/share/recap_parts.dart';
import 'package:dgputt/components/games/share/share_card_shell.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// The yearly recap as a share card: the year's putts over its highlights.
/// Like every shared image it carries gains, never drops.
class YearRecapCard extends StatelessWidget {
  const YearRecapCard({super.key, required this.recap, this.flag});

  final Recap recap;

  /// Optional country flag emoji from the player's profile.
  final String? flag;

  static const double _rowHeight = 88;

  @override
  Widget build(BuildContext context) =>
      ShareCardShell(date: recap.endDate, flag: flag, contentBuilder: _content);

  Widget _content(BuildContext context) {
    final colors = context.appColors;
    final divider = ShareCardShell.divider(context);
    final highlights = recap.yearHighlights;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(child: RecapTitlePill(recap: recap)),
        const VerticalGap.xLarge(),
        RecapHeadline(recap: recap),
        const VerticalGap.xLarge(),
        Container(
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
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, highlight) in highlights.indexed) ...[
                if (i > 0) Divider(height: 1, color: divider),
                SizedBox(
                  height: _rowHeight,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          highlight.label,
                          style: context.appText.body.copyWith(
                            fontSize: 36,
                            height: 1,
                            color: colors.textMuted,
                          ),
                        ),
                      ),
                      Text(
                        highlight.value,
                        style: context.appText.heading2.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 44,
                          height: 1,
                          color: colors.textPrimary,
                        ),
                      ),
                      if (highlight.gain != null) ...[
                        const HorizontalGap.medium(),
                        ?RecapChange.forHitPct(highlight.gain, fontSize: 34),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const VerticalGap.medium(),
      ],
    );
  }
}
