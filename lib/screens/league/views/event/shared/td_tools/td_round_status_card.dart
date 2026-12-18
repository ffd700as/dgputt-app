import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

/// The state of a round at a glance, at the top of the TD page: "Round 2 is
/// live", how long it has run, and the actions that apply to it right now.
class TdRoundStatusCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color accent;

  /// Shown at the right of the title, such as the round's running time.
  final Widget? trailing;
  final List<Widget> actions;

  const TdRoundStatusCard({
    super.key,
    required this.title,
    required this.icon,
    required this.accent,
    this.subtitle,
    this.trailing,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        border: Border(left: BorderSide(color: accent, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, color: accent),
              const HorizontalGap.small(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText.heading2(title),
                    if (subtitle != null)
                      AppText.label(subtitle!, color: colors.textMuted),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          if (actions.isNotEmpty) ...[
            const VerticalGap.small(),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ],
      ),
    );
  }
}
