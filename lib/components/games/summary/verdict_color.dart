import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/services/data/normal_range_service.dart';
import 'package:material_ui/material_ui.dart';

/// The colour a result carries when read against the player's normal range:
/// green inside it, orange on the wrong side of it, blue on the good side,
/// muted when there isn't enough history to judge.
///
/// Blue rather than a second green for beating the band: clearing your own
/// norm is a different thing from meeting it, and the summary says so at a
/// glance. [lowerIsBetter] swaps which side is which without moving the
/// value - in hundred, needing *fewer* putts than usual is the good round.
Color verdictColor(
  BuildContext context,
  RangeVerdict? verdict, {
  bool lowerIsBetter = false,
}) {
  final colors = context.appColors;
  switch (verdict) {
    case RangeVerdict.below:
      return lowerIsBetter ? colors.secondary : colors.warning;
    case RangeVerdict.normal:
      return colors.success;
    case RangeVerdict.above:
      return lowerIsBetter ? colors.warning : colors.secondary;
    case null:
      return colors.textMuted;
  }
}
