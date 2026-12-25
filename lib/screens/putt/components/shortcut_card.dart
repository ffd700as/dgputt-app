import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/models/practice_home.dart';
import 'package:dgputt/providers/practice_home_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Something from another tab, such as the next league event.
class ShortcutCard extends StatelessWidget {
  const ShortcutCard({super.key, required this.shortcut, this.onTap});

  final HomeShortcut shortcut;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(context.appDimensions.radiusCard);
    final provider = context.watch<PracticeHomeProvider>();
    final info = provider.infoOf(shortcut);
    final loaded = provider.isLoaded(shortcut);
    return Card(
      color: colors.surface,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: radius),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(context.appSpacing.verticalSm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(shortcut.icon, size: 18, color: colors.ctaPrimary),
                  const HorizontalGap.tiny(),
                  Expanded(
                    child: AppText.bodySmall(
                      info?.title ?? shortcut.label,
                      color: colors.textMuted,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AppText.heading2(info?.value ?? '-'),
                ),
              ),
              AppText.bodySmall(
                info?.detail ?? (loaded ? "Couldn't be loaded" : 'Loading'),
                color: colors.textMuted,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
