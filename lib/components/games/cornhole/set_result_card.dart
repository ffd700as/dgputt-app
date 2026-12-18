import 'package:dgputt/design_system/app_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/components/games/cornhole/flip_reveal.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class SetResultCard extends StatelessWidget {
  final int setNumber;
  final int playerHits;
  final int opponentHits;
  final bool opponentRevealed;
  final String opponentName;
  final bool focused;
  final Duration animDuration;
  final bool colored;
  final Color? winColor;
  final Color? loseColor;
  final Color? tieColor;

  const SetResultCard({
    super.key,
    required this.setNumber,
    required this.playerHits,
    required this.opponentHits,
    required this.opponentRevealed,
    required this.opponentName,
    this.colored = false,
    this.winColor,
    this.loseColor,
    this.tieColor,
    this.focused = false,
    this.animDuration = const Duration(milliseconds: 300),
  });

  @override
  Widget build(BuildContext context) {
    final resolvedWinColor = winColor ?? context.appColors.success;
    final resolvedLoseColor = loseColor ?? context.appColors.error;
    final resolvedTieColor = tieColor ?? context.appColors.gameStormputt;

    final resultColor = playerHits > opponentHits
        ? resolvedWinColor
        : (playerHits < opponentHits ? resolvedLoseColor : resolvedTieColor);

    final neutral = Colors.black.withValues(alpha: 0.08);

    Color on(Color bg) =>
        bg.computeLuminance() > 0.45 ? Colors.black87 : Colors.white;

    return TweenAnimationBuilder<Color?>(
      duration: const Duration(milliseconds: 350),
      tween: ColorTween(begin: neutral, end: colored ? resultColor : neutral),
      builder: (_, bg, __) {
        final onColor = on(bg!);

        return AnimatedContainer(
          duration: animDuration,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: bg, // 🔹 solid background
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: onColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: onColor.withValues(alpha: 0.18),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: AppText.body(
                          'Set $setNumber',
                          color: onColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  _OutcomeChip(
                    win: playerHits > opponentHits,
                    tie: playerHits == opponentHits,
                    textStyle: context.appText.bodySmall.copyWith(
                      color: onColor,
                    ),
                    iconColor: onColor,
                    bgColor: onColor.withValues(alpha: 0.12),
                    borderColor: onColor.withValues(alpha: 0.25),
                  ),
                ],
              ),

              // Middle block that can compress
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _RowScore(
                      label: 'You',
                      hits: playerHits,
                      textColor: onColor,
                      valueTextStyle: context.appText.body
                          .copyWith(
                            fontWeight: FontWeight.bold,
                            color: context.appColors.onSecondary,
                          )
                          .copyWith(fontSize: 24),
                      leadingIcon: Icons.person,
                      iconColor: onColor,
                    ),
                    const VerticalGap.small(),
                    _RowScoreOpponent(
                      label: opponentName,
                      hits: opponentHits,
                      revealed: opponentRevealed,
                      textColor: onColor,
                      valueTextStyle: context.appText.body
                          .copyWith(
                            fontWeight: FontWeight.bold,
                            color: context.appColors.onSecondary,
                          )
                          .copyWith(fontSize: 24),
                      iconColor: onColor,
                    ),
                    const VerticalGap.small(),
                    _PuttsPips(
                      you: playerHits,
                      opp: opponentHits,
                      activeColor: onColor,
                      inactiveColor: onColor.withValues(alpha: 0.25),
                    ),
                  ],
                ),
              ),
              const VerticalGap.small(),
            ],
          ),
        );
      },
    );
  }
}

class _OutcomeChip extends StatelessWidget {
  final bool win;
  final bool tie;
  final TextStyle textStyle;
  final Color? iconColor;
  final Color? bgColor;
  final Color? borderColor;

  const _OutcomeChip({
    required this.win,
    required this.tie,
    required this.textStyle,
    this.iconColor,
    this.bgColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final label = win ? 'WIN' : (tie ? 'TIE' : 'LOSS');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor ?? Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color:
              borderColor ??
              context.appColors.onSecondary.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            win ? Icons.emoji_events : (tie ? Icons.handshake : Icons.close),
            size: 16,
            color: iconColor ?? context.appColors.onSecondary,
          ),
          const HorizontalGap.small(),
          Text(label, style: textStyle),
        ],
      ),
    );
  }
}

class _RowScore extends StatelessWidget {
  final String label;
  final int hits;
  final Color textColor;
  final TextStyle valueTextStyle;
  final IconData leadingIcon;
  final Color? iconColor;

  const _RowScore({
    required this.label,
    required this.hits,
    required this.textColor,
    required this.valueTextStyle,
    required this.leadingIcon,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(leadingIcon, color: iconColor ?? textColor),
        const HorizontalGap.small(),
        Expanded(
          child: Text(
            label,
            style: context.appText.body
                .copyWith(
                  fontWeight: FontWeight.bold,
                  color: context.appColors.onSecondary,
                )
                .copyWith(color: textColor),
          ),
        ),
        Text('$hits', style: valueTextStyle.copyWith(color: textColor)),
      ],
    );
  }
}

class _RowScoreOpponent extends StatelessWidget {
  final String label;
  final int hits;
  final bool revealed;
  final Color textColor;
  final TextStyle valueTextStyle;
  final Color? iconColor;

  const _RowScoreOpponent({
    required this.label,
    required this.hits,
    required this.revealed,
    required this.textColor,
    required this.valueTextStyle,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.account_circle, color: iconColor ?? textColor),
        const HorizontalGap.small(),
        Expanded(
          child: Text(
            label,
            style: context.appText.body
                .copyWith(
                  fontWeight: FontWeight.bold,
                  color: context.appColors.onSecondary,
                )
                .copyWith(color: textColor),
          ),
        ),
        FlipReveal(
          revealed: revealed,
          front: Text('?', style: valueTextStyle.copyWith(color: textColor)),
          back: Text('$hits', style: valueTextStyle.copyWith(color: textColor)),
        ),
      ],
    );
  }
}

class _PuttsPips extends StatelessWidget {
  final int you; // 0..2
  final int opp; // 0..2
  final Color activeColor;
  final Color inactiveColor;

  const _PuttsPips({
    required this.you,
    required this.opp,
    required this.activeColor,
    required this.inactiveColor,
  });

  Widget _pip(bool active, {double size = 10}) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: active ? activeColor : inactiveColor,
      shape: BoxShape.circle,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Row(
          children: [
            _pip(you >= 1),
            const HorizontalGap.small(),
            _pip(you >= 2),
          ],
        ),
        const Spacer(),
        Row(
          children: [
            _pip(opp >= 1),
            const HorizontalGap.small(),
            _pip(opp >= 2),
          ],
        ),
      ],
    );
  }
}
