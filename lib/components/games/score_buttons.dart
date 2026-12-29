import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class ScoreButtons extends StatelessWidget {
  final int? gameInit;
  final int? finishedInit;
  final Function? setScore;
  final Function? goBack;
  final Function? finishGame;
  final Function? updateTags;
  final int? crossAxisCount;
  final double? childAspectRatio;
  final int? itemCount;
  final String? maxHits;
  final bool? isLoading;
  final Widget? finishContent;

  /// Optional "made first" / "made last" toggles in the top row, for
  /// stations with a first- or last-putt bonus. Null hides the toggle;
  /// true/false is its current state.
  final bool? madeFirst;
  final bool? madeLast;
  final VoidCallback? onToggleFirst;
  final VoidCallback? onToggleLast;

  /// Misses entry (Survival): the buttons count misses, so 0 is the good
  /// result (green) and the max button, the miss that costs the last life,
  /// is red. Layout and sizes are unchanged.
  final bool missesMode;

  /// Optional small line under a button's number, for what that many hits
  /// (or misses) does: "-2 lives".
  final String? Function(int value)? captionFor;

  const ScoreButtons({
    super.key,
    this.gameInit,
    this.setScore,
    this.goBack,
    this.finishGame,
    this.updateTags,
    this.crossAxisCount,
    this.childAspectRatio,
    this.itemCount,
    this.maxHits,
    this.isLoading,
    this.finishedInit,
    this.finishContent,
    this.madeFirst,
    this.madeLast,
    this.onToggleFirst,
    this.onToggleLast,
    this.missesMode = false,
    this.captionFor,
  });

  /// A button's number, with its caption when it has one.
  Widget _label(BuildContext context, int value, String text, Color color) {
    final number = AppText.heading2(text, context: context, color: color);
    final caption = captionFor?.call(value);
    if (caption == null) return number;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: context.appSpacing.verticalXs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            number,
            AppText.bodySmall(caption, context: context, color: color),
          ],
        ),
      ),
    );
  }

  bool get _hasBonusToggles => madeFirst != null || madeLast != null;

  /// Top row with bonus toggles: [made first] [made last] [0] [backspace].
  /// Each toggle is as wide as a number button in a row of 5 and as tall as
  /// the 0 button; 0 and backspace share what is left equally.
  Widget _bonusTopRow(BuildContext context) {
    final colors = context.appColors;
    final double gap = context.appSpacing.verticalXs;
    final int toggles =
        (madeFirst != null ? 1 : 0) + (madeLast != null ? 1 : 0);
    return Padding(
      padding: EdgeInsets.all(gap),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double inner = constraints.maxWidth;
          // Same maths as the grids: a 5-wide number cell, and the 0 button's
          // height from the original 2-wide row at aspect 4.
          final double toggleWidth =
              (inner - gap * (_maxRowButtons - 1)) / _maxRowButtons;
          final double height = ((inner - gap) / 2) / 4;
          final double sideWidth =
              (inner - toggles * (toggleWidth + gap) - gap) / 2;
          return SizedBox(
            height: height,
            child: Row(
              children: [
                if (madeFirst != null) ...[
                  SizedBox(
                    width: toggleWidth,
                    child: MadePuttToggle(
                      label: 'Made\nfirst',
                      selected: madeFirst!,
                      onTap: onToggleFirst,
                    ),
                  ),
                  SizedBox(width: gap),
                ],
                if (madeLast != null) ...[
                  SizedBox(
                    width: toggleWidth,
                    child: MadePuttToggle(
                      label: 'Made\nlast',
                      selected: madeLast!,
                      onTap: onToggleLast,
                    ),
                  ),
                  SizedBox(width: gap),
                ],
                SizedBox(
                  width: sideWidth,
                  child: ScoreButton(
                    color: missesMode ? colors.success : colors.error,
                    child: _label(
                      context,
                      0,
                      '0',
                      missesMode ? colors.onCtaPrimary : colors.onError,
                    ),
                    press: () => setScore?.call(0),
                  ),
                ),
                SizedBox(width: gap),
                SizedBox(
                  width: sideWidth,
                  child: ScoreButton(
                    color: colors.background,
                    press: goBack,
                    child: Icon(Icons.backspace, color: colors.textPrimary),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Most number buttons in one row. Up to 6 putts (5 number buttons) the
  /// layout is unchanged; above that it switches to [_wideLayout].
  static const int _maxRowButtons = 5;

  /// Layout for 7-10 putts. The 1-5 row is exactly the 6-putt row. Buttons
  /// from 6 up go in a second row at the same size, and the max button
  /// (still green) takes whatever is left of that row, shrinking until at
  /// 10 putts it is the same size as the others.
  List<Widget> _wideLayout(BuildContext context) {
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final double gap = spacing.verticalXs;
    const double numberAspect = 6 / _maxRowButtons;
    final int extra = (itemCount ?? 0) - _maxRowButtons;

    Widget numberButton(int value) => ScoreButton(
      color: colors.successMuted,
      child: _label(context, value, '$value', colors.textPrimary),
      press: () => setScore?.call(value),
    );

    return [
      GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.all(gap),
        shrinkWrap: true,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: _maxRowButtons,
          childAspectRatio: numberAspect,
          mainAxisSpacing: gap,
          crossAxisSpacing: gap,
        ),
        itemCount: _maxRowButtons,
        itemBuilder: (_, index) => numberButton(index + 1),
      ),
      Padding(
        padding: EdgeInsets.all(gap),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Same cell maths as the grid above, so the columns line up.
            final double cell =
                (constraints.maxWidth - gap * (_maxRowButtons - 1)) /
                _maxRowButtons;
            final double height = cell / numberAspect;
            final double maxWidth = constraints.maxWidth - extra * (cell + gap);
            return SizedBox(
              height: height,
              child: Row(
                children: [
                  for (int i = 0; i < extra; i++) ...[
                    SizedBox(
                      width: cell,
                      child: numberButton(_maxRowButtons + 1 + i),
                    ),
                    SizedBox(width: gap),
                  ],
                  SizedBox(
                    width: maxWidth,
                    child: ScoreButton(
                      color: missesMode ? colors.error : colors.success,
                      child: _label(
                        context,
                        itemCount! + 1,
                        maxHits!,
                        missesMode ? colors.onError : colors.onCtaPrimary,
                      ),
                      press: () => setScore?.call(itemCount! + 1),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final dimensions = context.appDimensions;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(dimensions.radiusSheet),
          topRight: Radius.circular(dimensions.radiusSheet),
        ),
      ),
      child: gameInit != finishedInit
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_hasBonusToggles)
                  _bonusTopRow(context)
                else
                  GridView(
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.all(spacing.verticalXs),
                    shrinkWrap: true,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 4,
                      crossAxisSpacing: spacing.verticalXs,
                      mainAxisSpacing: spacing.verticalXs,
                    ),
                    children: [
                      ScoreButton(
                        color: missesMode ? colors.success : colors.error,
                        child: _label(
                          context,
                          0,
                          '0',
                          missesMode ? colors.onCtaPrimary : colors.onError,
                        ),
                        press: () => setScore?.call(0),
                      ),
                      ScoreButton(
                        color: colors.background,
                        press: goBack,
                        child: Icon(Icons.backspace, color: colors.textPrimary),
                      ),
                    ],
                  ),
                if ((itemCount ?? 0) > _maxRowButtons)
                  ..._wideLayout(context)
                else ...[
                  GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.all(spacing.verticalXs),
                    shrinkWrap: true,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount!,
                      childAspectRatio: childAspectRatio!,
                      mainAxisSpacing: spacing.verticalXs,
                      crossAxisSpacing: spacing.verticalXs,
                    ),
                    itemCount: itemCount,
                    itemBuilder: (BuildContext ctx, index) {
                      return ScoreButton(
                        color: colors.successMuted,
                        child: _label(
                          context,
                          index + 1,
                          '${index + 1}',
                          colors.textPrimary,
                        ),
                        press: () => setScore?.call(index + 1),
                      );
                    },
                  ),
                  GridView(
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.all(spacing.verticalXs),
                    shrinkWrap: true,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 1,
                      childAspectRatio: 5,
                      mainAxisSpacing: spacing.verticalXs,
                    ),
                    children: [
                      ScoreButton(
                        color: missesMode ? colors.error : colors.success,
                        child: _label(
                          context,
                          itemCount! + 1,
                          maxHits!,
                          missesMode ? colors.onError : colors.onCtaPrimary,
                        ),
                        press: () => setScore?.call(itemCount! + 1),
                      ),
                    ],
                  ),
                ],
              ],
            )
          : Padding(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.verticalSm,
                vertical: spacing.verticalXl,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (finishContent != null) ...[
                    finishContent!,
                    const VerticalGap.large(),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: AppButton.primary(
                      label: 'Save & Finish',
                      onPressed: finishGame as VoidCallback?,
                      isLoading: isLoading ?? false,
                    ),
                  ),
                  const VerticalGap.large(),
                  AppButton.outlined(
                    label: 'Go Back',
                    onPressed: goBack as VoidCallback?,
                  ),
                ],
              ),
            ),
    );
  }
}

class ScoreButton extends StatelessWidget {
  final Widget? child;
  final Function? press;
  final Color? color;

  const ScoreButton({super.key, this.color, this.press, this.child});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final dimensions = context.appDimensions;
    return Padding(
      padding: EdgeInsets.all(spacing.verticalXs / 2),
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) => FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color ?? colors.surface,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(dimensions.radiusButton),
            ),
          ),
          onPressed: () async {
            if (settings.vibrate! == 'heavy') {
              await HapticFeedback.vibrate();
            } else if (settings.vibrate! == 'light') {
              await HapticFeedback.heavyImpact();
            }
            press?.call();
          },
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// "Made first" / "Made last" toggle for the score buttons' top row. Off it
/// reads as a quiet two-line label; on it fills green and a check pops in.
class MadePuttToggle extends StatelessWidget {
  const MadePuttToggle({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final dimensions = context.appDimensions;
    final Duration duration = spacing.animationDuration;
    return Padding(
      padding: EdgeInsets.all(spacing.verticalXs / 2),
      child: Semantics(
        button: true,
        toggled: selected,
        label: label.replaceAll('\n', ' '),
        child: Consumer<SettingsProvider>(
          builder: (context, settings, _) => Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(dimensions.radiusButton),
              onTap: onTap == null
                  ? null
                  : () async {
                      if (settings.vibrate == 'heavy') {
                        await HapticFeedback.vibrate();
                      } else if (settings.vibrate == 'light') {
                        await HapticFeedback.selectionClick();
                      }
                      onTap!();
                    },
              child: AnimatedContainer(
                duration: duration,
                curve: Curves.easeOut,
                decoration: BoxDecoration(
                  color: selected ? colors.success : colors.surfaceMuted,
                  borderRadius: BorderRadius.circular(dimensions.radiusButton),
                  border: Border.all(
                    color: selected ? colors.success : colors.textMuted,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: AppText.bodySmall(
                        label,
                        textAlign: TextAlign.center,
                        fontWeight: FontWeight.bold,
                        maxLines: 2,
                        color: selected ? colors.onSuccess : colors.textPrimary,
                      ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: AnimatedScale(
                        scale: selected ? 1 : 0,
                        duration: duration * 1.5,
                        curve: Curves.elasticOut,
                        child: Icon(
                          Icons.check_circle,
                          size: 16,
                          color: colors.onSuccess,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
