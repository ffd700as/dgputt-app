import 'dart:math' as math;

import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_option.dart';
import 'package:material_ui/material_ui.dart';

/// What to putt with now, readable from the putting spot.
class LabNext extends StatelessWidget {
  const LabNext({
    super.key,
    required this.option,
    required this.name,
    required this.above,
    required this.below,
  });

  final int option;
  final String name;
  final String above;
  final String below;

  @override
  Widget build(BuildContext context) {
    final Color on = onLabOptionColor(context, option);
    return Semantics(
      liveRegion: true,
      child: AnimatedContainer(
        duration: context.appSpacing.animationDuration,
        padding: context.appDimensions.paddingCard,
        decoration: BoxDecoration(
          color: labOptionColor(context, option),
          borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        ),
        child: Column(
          children: [
            AppText.body(above, color: on),
            SizedBox(
              height: 80,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  name,
                  style: context.appText.heading1.copyWith(
                    fontSize: 64,
                    color: on,
                  ),
                ),
              ),
            ),
            AppText.body(below, color: on, fontWeight: FontWeight.bold),
          ],
        ),
      ),
    );
  }
}

/// Takes the score of a set: a key for every number of hits, or made and
/// missed when it is one putt.
class SetPad extends StatelessWidget {
  const SetPad({super.key, required this.putts, required this.onHits});

  final int putts;
  final ValueChanged<int> onHits;

  @override
  Widget build(BuildContext context) => Material(
    color: context.appColors.surface,
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(context.appDimensions.radiusSheet),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.all(context.appSpacing.verticalSm),
        child: putts == 1 ? _onePutt(context) : _keys(context),
      ),
    ),
  );

  Widget _onePutt(BuildContext context) {
    final colors = context.appColors;
    Widget putt(String label, IconData icon, int hits, Color c, Color on) =>
        Expanded(
          child: SizedBox(
            height: 128,
            child: ScoreButton(
              color: c,
              press: () => onHits(hits),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 44, color: on),
                    AppText.heading2(label, color: on),
                  ],
                ),
              ),
            ),
          ),
        );
    return Row(
      children: [
        putt('Missed', Icons.close, 0, colors.error, colors.onError),
        putt('Made', Icons.check, 1, colors.success, colors.onSuccess),
      ],
    );
  }

  Widget _keys(BuildContext context) {
    final colors = context.appColors;
    Widget key(int hits, Color color, Color onColor, double height) => SizedBox(
      height: height,
      child: ScoreButton(
        color: color,
        press: () => onHits(hits),
        child: Semantics(
          label: '$hits made',
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: AppText.heading2('$hits', color: onColor),
          ),
        ),
      ),
    );
    // Everything between none and all, in rows of at most five.
    final List<int> between = [for (int i = 1; i < putts; i++) i];
    final int perRow = between.length <= 5 ? 5 : (between.length / 2).ceil();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText.bodySmall(
          'How many went in?',
          fontWeight: FontWeight.bold,
          textAlign: TextAlign.center,
        ),
        const VerticalGap.tiny(),
        key(0, colors.error, colors.onError, 56),
        for (int i = 0; i < between.length; i += perRow)
          Row(
            children: [
              for (final int hits in between.sublist(
                i,
                math.min(i + perRow, between.length),
              ))
                Expanded(
                  child: key(hits, colors.successMuted, colors.textPrimary, 60),
                ),
            ],
          ),
        key(putts, colors.success, colors.onSuccess, 64),
      ],
    );
  }
}

/// One set among those before and after it.
class SetChip extends StatelessWidget {
  const SetChip({
    super.key,
    required this.option,
    required this.text,
    required this.isNow,
  });

  final int option;

  /// Empty when there is nothing to say yet.
  final String text;
  final bool isNow;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: EdgeInsets.all(context.appSpacing.verticalSm),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusMedium),
        border: Border.all(
          color: isNow ? colors.textPrimary : colors.surface,
          width: 2,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          LabOptionBadge(option, size: 20),
          if (text.isNotEmpty) ...[
            const HorizontalGap.tiny(),
            Flexible(
              child: AppText.label(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
