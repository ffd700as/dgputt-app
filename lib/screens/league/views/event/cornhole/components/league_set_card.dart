import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class LeagueSetCard extends StatelessWidget {
  final int index;
  final String leftName;
  final String rightName;
  final int? leftHits; // 0..2 or null
  final int? rightHits; // 0..2 or null
  final bool leftActive;
  final bool rightActive;
  final bool leftStarter;
  final bool rightStarter;
  final VoidCallback onTapLeft;
  final VoidCallback onTapRight;
  final bool isUpdatingLeft;
  final bool isUpdatingRight;
  final Duration animDuration;
  final bool showRemoveButton;
  final bool removeEnabled;
  final VoidCallback? onRemove;
  final String? leftDistanceLabel;
  final String? rightDistanceLabel;
  final bool showSideNames;

  const LeagueSetCard({
    super.key,
    required this.index,
    required this.leftName,
    required this.rightName,
    required this.leftHits,
    required this.rightHits,
    required this.leftActive,
    required this.rightActive,
    required this.leftStarter,
    required this.rightStarter,
    required this.onTapLeft,
    required this.onTapRight,
    this.isUpdatingLeft = false,
    this.isUpdatingRight = false,
    this.animDuration = const Duration(milliseconds: 250),
    this.showRemoveButton = false,
    this.removeEnabled = true,
    this.onRemove,
    this.leftDistanceLabel,
    this.rightDistanceLabel,
    this.showSideNames = true,
  });

  @override
  Widget build(BuildContext context) {
    final both = leftHits != null && rightHits != null;

    // name colors only (no bg outcome color)
    Color leftNameColor = context.appColors.textPrimary;
    Color rightNameColor = context.appColors.textPrimary;
    if (both) {
      if (leftHits! > rightHits!) {
        leftNameColor = context.appColors.success; // winner
        rightNameColor = context.appColors.error; // loser
      } else if (leftHits! < rightHits!) {
        leftNameColor = context.appColors.error;
        rightNameColor = context.appColors.success;
      } else {
        final tieColor = context.gameColors.stormputt;
        leftNameColor = tieColor; // tie
        rightNameColor = tieColor;
      }
    }

    // neutral solid bg
    Color cardBg = context.appColors.surface;
    final spacing = context.appSpacing;
    final dimensions = context.appDimensions;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.verticalSm,
        vertical: spacing.verticalSm,
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: animDuration,
            curve: Curves.easeOutCubic,
            padding: dimensions.paddingLarge,
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(dimensions.radiusCard),
              boxShadow: [
                BoxShadow(
                  color: context.appColors.textPrimary.withValues(alpha: 0.10),
                  blurRadius: 10,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: spacing.verticalSm,
                        vertical: spacing.verticalXs,
                      ),
                      decoration: BoxDecoration(
                        color: context.gameColors.cornholeAccent.withValues(
                          alpha: 0.1,
                        ),
                        borderRadius: BorderRadius.circular(
                          dimensions.radiusButton,
                        ),
                      ),
                      child: AppText.body(
                        'Set ${index + 1}',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const VerticalGap.small(),

                // Sides
                Row(
                  children: [
                    Expanded(
                      child: _Side(
                        name: leftName,
                        nameColor: leftNameColor,
                        hits: leftHits,
                        active: leftActive,
                        isStarter: leftStarter,
                        onTap: onTapLeft,
                        showSpinner: isUpdatingLeft,
                        distanceLabel: leftDistanceLabel,
                        showName: showSideNames,
                      ),
                    ),
                    const HorizontalGap.tiny(),
                    AppText.bodySmall('vs', fontWeight: FontWeight.bold),
                    const HorizontalGap.tiny(),
                    Expanded(
                      child: _Side(
                        name: rightName,
                        nameColor: rightNameColor,
                        hits: rightHits,
                        active: rightActive,
                        isStarter: rightStarter,
                        onTap: onTapRight,
                        showSpinner: isUpdatingRight,
                        distanceLabel: rightDistanceLabel,
                        showName: showSideNames,
                      ),
                    ),
                  ],
                ),

                const VerticalGap.tiny(),

                // Hit dots row
                Row(
                  children: [
                    _HitDots(hits: leftHits), // left player's two dots
                    const Spacer(),
                    _HitDots(hits: rightHits), // right player's two dots
                  ],
                ),
              ],
            ),
          ),
          if (showRemoveButton && onRemove != null)
            Positioned(
              top: -6,
              right: -6,
              child: _RemoveSetButton(
                onTap: removeEnabled ? onRemove : null,
                enabled: removeEnabled,
              ),
            ),
        ],
      ),
    );
  }
}

class _Side extends StatelessWidget {
  final String name;
  final Color nameColor;
  final int? hits;
  final bool active;
  final bool isStarter;
  final VoidCallback onTap;
  final bool showSpinner;
  final String? distanceLabel;
  final bool showName;

  const _Side({
    required this.name,
    required this.nameColor,
    required this.hits,
    required this.active,
    required this.isStarter,
    required this.onTap,
    this.showSpinner = false,
    this.distanceLabel,
    this.showName = true,
  });

  @override
  Widget build(BuildContext context) {
    final int points = hits == 2 ? 3 : (hits ?? 0);
    final display = hits == null ? '-' : points.toString();
    final bool hasDistanceLabel = distanceLabel != null;
    final bool hasHeaderContent = showName || hasDistanceLabel;
    final dimensions = context.appDimensions;
    final spacing = context.appSpacing;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(dimensions.radiusMedium),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: double.infinity,
            constraints: BoxConstraints(
              minHeight: showName && hasDistanceLabel
                  ? dimensions.buttonHeight * 3
                  : dimensions.buttonHeight * 2.5,
            ),
            padding: dimensions.paddingLarge,
            decoration: BoxDecoration(
              color: active
                  ? context.appColors.primary.withValues(alpha: 0.69)
                  : context.appColors.background,
              border: Border.all(
                color: active
                    ? context.appColors.textPrimary
                    : context.appColors.background.withValues(alpha: 0),
                width: spacing.verticalXs,
              ),
              borderRadius: BorderRadius.circular(dimensions.radiusMedium),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (hasHeaderContent) ...[
                  if (showName)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        return FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.center,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth,
                            ),
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: context.appText.body
                                  .copyWith(fontWeight: FontWeight.bold)
                                  .copyWith(color: nameColor),
                            ),
                          ),
                        );
                      },
                    ),
                  if (hasDistanceLabel) ...[
                    if (showName) const VerticalGap.tiny(),
                    AppText.bodySmall(
                      'Putt from',
                      color: context.appColors.textMuted,
                    ),
                    AppText.bodySmall(
                      distanceLabel!,
                      fontWeight: FontWeight.bold,
                      color: context.gameColors.cornholeAccent,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const VerticalGap.tiny(),
                ],
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  child: showSpinner
                      ? SizedBox(
                          key: const ValueKey('spinner'),
                          height: 32,
                          child: Center(
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator.adaptive(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  context.appColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        )
                      : Text(
                          display,
                          key: ValueKey('score-$display'),
                          style: context.appText.heading2.copyWith(
                            color: context.appColors.textPrimary,
                          ),
                        ),
                ),
                const VerticalGap.tiny(),
                AppText.label('POINTS'),
              ],
            ),
          ),
          if (isStarter)
            Positioned(
              top: -context.appSpacing.verticalSm,
              right: -context.appSpacing.verticalSm,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.appSpacing.verticalSm,
                  vertical: context.appSpacing.verticalXs,
                ),
                decoration: BoxDecoration(
                  color: context.appColors.success,
                  borderRadius: BorderRadius.circular(
                    context.appDimensions.radiusButton,
                  ),
                ),
                child: AppText.label(
                  'Putts first',
                  color: context.appColors.onSuccess,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RemoveSetButton extends StatelessWidget {
  final VoidCallback? onTap;
  final bool enabled;

  const _RemoveSetButton({required this.onTap, required this.enabled});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.appColors.background.withValues(alpha: 0),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusMedium),
        child: Icon(
          Icons.remove_circle,
          size: 24,
          color: context.appColors.error,
        ),
      ),
    );
  }
}

class _HitDots extends StatelessWidget {
  final int? hits;

  const _HitDots({required this.hits});

  @override
  Widget build(BuildContext context) {
    // We always show two dots (two putts).
    // If hits is null, show both faded placeholders.
    final int count = (hits ?? 0).clamp(0, 2);

    final Color filled = context.gameColors.cornholeAccent; // full color = hit
    final Color empty = context.gameColors.cornholeAccent.withValues(
      alpha: 0.25,
    );

    Widget dot(bool active) => Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: active ? filled : empty,
        shape: BoxShape.circle,
      ),
    );

    return Row(
      children: [dot(count >= 1), const HorizontalGap.tiny(), dot(count >= 2)],
    );
  }
}
