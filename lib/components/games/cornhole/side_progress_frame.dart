import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class SideProgressFrame extends StatelessWidget {
  final Widget child; // midt-innholdet (kolonnen din)
  final int playerScore;
  final int opponentScore;
  final int target; // 11
  final double barWidth; // 10–12 funker bra
  final Color playerColor;
  final Color opponentColor;

  const SideProgressFrame({
    super.key,
    required this.child,
    required this.playerScore,
    required this.opponentScore,
    required this.playerColor,
    required this.opponentColor,
    this.target = 11,
    this.barWidth = 10,
  });

  double _pct(int v) => (v / target).clamp(0, 1).toDouble();

  @override
  Widget build(BuildContext context) {
    final p = _pct(playerScore);
    final o = _pct(opponentScore);

    // Win-by-2 logikk
    final diff = (playerScore - opponentScore).abs();
    final winBy2Active =
        diff >= 2 && (playerScore >= target || opponentScore >= target);
    final leftWinsBy2 =
        winBy2Active && (playerScore > opponentScore) && playerScore >= target;
    final rightWinsBy2 =
        winBy2Active &&
        (opponentScore > playerScore) &&
        opponentScore >= target;

    // IntrinsicHeight gjør at søylene tar samme høyde som midt-kolonnen,
    // uten unbounded/inf height issues.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GaugeBar(
            width: barWidth,
            progress: p,
            activeColor: playerColor,
            showTopDotActive: leftWinsBy2,
          ),
          const HorizontalGap.small(),
          // Ikke bruk Flexible/Expanded inne i IntrinsicHeight - la child bestemme høyde selv.
          Expanded(child: child),
          const HorizontalGap.small(),
          _GaugeBar(
            width: barWidth,
            progress: o,
            activeColor: opponentColor,
            showTopDotActive: rightWinsBy2,
          ),
        ],
      ),
    );
  }
}

class _GaugeBar extends StatelessWidget {
  final double width;
  final double progress; // 0..1
  final Color activeColor;
  final bool showTopDotActive;

  const _GaugeBar({
    required this.width,
    required this.progress,
    required this.activeColor,
    required this.showTopDotActive,
  });

  @override
  Widget build(BuildContext context) {
    // Hele tracket er synlig. Ingen LayoutBuilder.
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: 56,
      ), // fallback hvis header er veldig liten
      child: SizedBox(
        width: width,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            // Track (full høyde, synlig topp/bunn)
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: context.appColors.onSecondary.withValues(
                      alpha: 0.12,
                    ),
                    border: Border.all(
                      color: context.appColors.onSecondary.withValues(
                        alpha: 0.18,
                      ),
                      width: 1,
                    ),
                  ),
                ),
              ),
            ),

            // Mållinje (øverst)
            Positioned(
              top: 6,
              left: -3, // litt bredere enn tracket
              right: -3,
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  color: context.appColors.onSecondary.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),

            // Win-by-2 prikk ved toppen
            Positioned(
              top: 0,
              left: -2,
              right: -2,
              child: AnimatedScale(
                duration: const Duration(milliseconds: 220),
                scale: showTopDotActive ? 1.0 : 0.8,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  opacity: showTopDotActive ? 1.0 : 0.35,
                  child: Container(
                    height: width + 4,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: showTopDotActive
                          ? activeColor
                          : context.appColors.onSecondary.withValues(
                              alpha: 0.25,
                            ),
                      boxShadow: [
                        if (showTopDotActive)
                          BoxShadow(
                            color: activeColor.withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Fyll (animert fra bunnen - prosent av hele søylen)
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                    heightFactor: progress,
                    widthFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            activeColor.withValues(alpha: 0.95),
                            activeColor.withValues(alpha: 0.65),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: activeColor.withValues(alpha: 0.28),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
