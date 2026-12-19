import 'package:dgputt/design_system/app_icons.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/services/data/badge_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

/// How a badge is dressed and described, in the one place both the grid tile
/// and the detail dialog read it from.
extension BadgeVisuals on PlayerBadge {
  /// Rounded, because the badge is built entirely out of circles.
  IconData get icon => game?.iconRounded ?? Icons.sports_golf_rounded;

  /// The career badge answers to no single game, so it wears the dgputt mark
  /// rather than any game's glyph. Null everywhere else, where [icon] serves.
  String? get iconAsset => game == null ? AppIcons.logoMark : null;

  /// The game's accent colour, or the CTA colour for the career badge - which
  /// belongs to every game and so can borrow none of their colours.
  Color color(BuildContext context) =>
      game?.color(context) ?? context.appColors.ctaPrimary;

  /// "level 4", the end of the ladder, or an invitation where nothing has been
  /// counted yet.
  String get levelLabel {
    if (!progress.started) return 'not started';
    if (progress.mastered) return 'level ${progress.level} · mastered';
    return 'level ${progress.level}';
  }

  /// What is left of this level, or that there is nothing left of the ladder.
  String get nextLabel {
    final toNext = progress.toNext;
    if (toNext == null) return 'Top level reached';
    return '${formatBadgeCount(toNext)} ${unit.count(toNext)} '
        'to level ${progress.level + 1}';
  }
}

/// Thousands split by a space rather than a comma, as the profile's own
/// counters are - the badges quote figures into the millions, where an
/// unbroken run of digits stops being readable.
String formatBadgeCount(int value) =>
    NumberFormat('#,###', 'en_US').format(value).replaceAll(',', ' ');
