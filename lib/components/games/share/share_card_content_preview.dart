import 'package:dgputt/components/games/share/share_card.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/share/share_card_shell.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

/// A share card's middle block, shown in-app at whatever width it is given.
///
/// The same [ShareCardContent] the exported image draws, under the same locked
/// light palette and pinned text scaling, so what a player sees in a result
/// dialog and what they post are the same drawing. Sharing then adds only the
/// chrome: the border, the brand mark, the flag, `@dgputt` and the date, all
/// of which live in [ShareCardShell].
///
/// The palette is locked here for the same reason the card locks it: the block
/// is authored for a light surface, and resolving its tokens against a dark
/// theme would leave it unreadable. The light ground travels with it.
class ShareCardContentPreview extends StatelessWidget {
  const ShareCardContentPreview({
    super.key,
    required this.data,
    this.padding = const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
    this.borderRadius = 24,
  });

  final ShareCardData data;
  final EdgeInsets padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final ThemeData base = Theme.of(context);
    final List<ThemeExtension<dynamic>> extensions =
        List<ThemeExtension<dynamic>>.from(base.extensions.values)
          ..removeWhere((e) => e is AppColorsTheme)
          ..add(AppColorsTheme.light());

    return Theme(
      data: base.copyWith(extensions: extensions),
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
        child: Builder(
          builder: (context) => Container(
            decoration: BoxDecoration(
              color: context.appColors.surface,
              borderRadius: BorderRadius.circular(borderRadius),
            ),
            padding: padding,
            // Authored at the card's own content width, then scaled down to
            // whatever the dialog gives it. Scaling rather than restyling is
            // what keeps it identical to the exported image.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: ShareCardShell.contentWidth,
                child: ShareCardContent(data: data),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
