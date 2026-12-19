import 'dart:math' as math;

import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/badge_progress.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// A badge: a disc in the game's colour, with the level read off its rim.
///
/// Every measurement is a fraction of the disc's own diameter, so one badge
/// draws correctly at any size - 84px in the grid, 132px in the detail dialog.
///
/// The rim carries one mark per level on the ladder and fills them clockwise
/// from the top; the plate in the middle holds the game's glyph.
/// A badge therefore says how far along it is before any text does, which a
/// grid of numbers cannot.
///
/// Three states, meant to be told apart across a room:
///
///  * **unearned** - level 0, before the first threshold: the disc greys out,
///    no mark filled. There is no badge yet, only the shape of one.
///  * **earned** - the game's colour, one white mark per level.
///  * **mastered** - the top level. The marks close into one solid white ring,
///    the plate flips from white to the game's colour with a white glyph, a
///    brand-yellow ring rims the plate, and the shadow deepens. It is the one
///    state that changes the badge's construction rather than its count,
///    because reaching it is the one thing on the ladder that cannot repeat.
class BadgeDisc extends StatelessWidget {
  const BadgeDisc({
    super.key,
    required this.color,
    required this.icon,
    required this.progress,
    required this.size,
    this.iconAsset,
  });

  /// The game's accent colour; the career badge borrows the CTA colour.
  final Color color;

  final IconData icon;

  /// An SVG drawn in place of [icon], filling the plate rather than sitting on
  /// it - the career badge wears the dgputt mark, which belongs to no game.
  final String? iconAsset;

  final BadgeProgress progress;

  /// Diameter of the disc. Everything else is a fraction of it.
  final double size;

  /// The plate is inset this much from the disc's edge, leaving it Ø 0.66.
  static const double _plateInset = 0.17;

  /// Glyph size, and the band the rim marks live in.
  static const double _glyphFraction = 0.34;
  static const double _markInset = 0.045;
  static const double _markLength = 0.08;
  static const double _markWidth = 0.05;

  /// The mastered badge's ring at the plate edge.
  static const double _masteredRing = 0.028;

  /// Brand yellow, held here rather than taken from the theme's primary: this
  /// ring means "mastered" on any badge, in either theme, so it does not move
  /// with the surface it sits on.
  static const Color masteredRingColor = Color(0xFFFDD700);

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final earned = progress.earned;
    final mastered = progress.mastered;

    final disc = earned
        ? color
        : Color.alphaBlend(
            colors.textMuted.withValues(alpha: 0.3),
            colors.surface,
          );
    final glyphColor = mastered ? Colors.white : disc;
    final glyphSize = size * _glyphFraction;
    final plateDiameter = size * (1 - _plateInset * 2);
    final asset = iconAsset;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // The highlight is baked into the fill rather than laid over it: a
        // gradient and a colour cannot share a BoxDecoration.
        gradient: RadialGradient(
          center: const Alignment(-0.4, -0.52),
          radius: 0.8,
          colors: [
            Color.alphaBlend(Colors.white.withValues(alpha: 0.42), disc),
            disc,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: mastered ? 0.20 : 0.14),
            blurRadius: mastered ? 9 : 5,
            offset: Offset(0, mastered ? 3 : 2),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _BadgeDiscPainter(
          marks: progress.maxLevel,
          earned: progress.level,
          plate: mastered ? disc : Colors.white,
          ring: mastered ? masteredRingColor : null,
          solidRim: mastered,
        ),
        child: Center(
          child: asset == null
              ? Icon(icon, size: glyphSize, color: glyphColor)
              : SvgPicture.asset(
                  asset,
                  // The mark fills the plate instead of sitting on it, and
                  // keeps its own blue on the white one.
                  width: plateDiameter,
                  height: plateDiameter,
                  colorFilter: mastered
                      ? const ColorFilter.mode(Colors.white, BlendMode.srcIn)
                      : null,
                ),
        ),
      ),
    );
  }
}

class _BadgeDiscPainter extends CustomPainter {
  const _BadgeDiscPainter({
    required this.marks,
    required this.earned,
    required this.plate,
    required this.ring,
    required this.solidRim,
  });

  final int marks;
  final int earned;
  final Color plate;

  /// Drawn at the plate's edge when the badge is mastered.
  final Color? ring;

  final bool solidRim;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final radius = s / 2;
    final center = Offset(radius, radius);
    final markLength = s * BadgeDisc._markLength;
    // Centre of the band the marks sit in, measured from the disc's centre.
    final bandRadius = radius - s * BadgeDisc._markInset - markLength / 2;

    if (solidRim) {
      canvas.drawCircle(
        center,
        bandRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = markLength
          ..color = Colors.white,
      );
    } else {
      final markWidth = s * BadgeDisc._markWidth;
      final filled = Paint()..color = Colors.white;
      final empty = Paint()..color = Colors.white.withValues(alpha: 0.3);
      final step = 2 * math.pi / marks;
      for (var i = 0; i < marks; i++) {
        canvas.save();
        canvas.translate(center.dx, center.dy);
        // Clockwise from twelve o'clock, so the first mark earned is the one
        // the eye lands on first.
        canvas.rotate(i * step);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(0, -bandRadius),
              width: markWidth,
              height: markLength,
            ),
            Radius.circular(markWidth / 2),
          ),
          i < earned ? filled : empty,
        );
        canvas.restore();
      }
    }

    final plateRadius = radius - s * BadgeDisc._plateInset;
    canvas.drawCircle(center, plateRadius, Paint()..color = plate);

    final ringColor = ring;
    if (ringColor != null) {
      final width = s * BadgeDisc._masteredRing;
      canvas.drawCircle(
        center,
        plateRadius - width / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = ringColor,
      );
    } else {
      // Hairline, so the white plate keeps an edge against a pale disc.
      canvas.drawCircle(
        center,
        plateRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.black.withValues(alpha: 0.05),
      );
    }
  }

  @override
  bool shouldRepaint(_BadgeDiscPainter old) =>
      old.marks != marks ||
      old.earned != earned ||
      old.plate != plate ||
      old.ring != ring ||
      old.solidRim != solidRim;
}
