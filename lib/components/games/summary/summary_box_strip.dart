import 'package:dgputt/components/games/summary/summary_section.dart';
import 'package:dgputt/components/games/summary/verdict_color.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:material_ui/material_ui.dart';

/// The round's breakdown strip - one tile per box, coloured by how that box
/// compares with what the player normally posts there.
///
/// The boxes are distances for the games that move between them and slices of
/// the round for the ones that stay put, which is what [title] names.
class SummaryBoxStrip extends StatelessWidget {
  const SummaryBoxStrip({super.key, required this.boxes, required this.title});

  final List<RoundBox> boxes;
  final String title;

  /// Tiles are sized as though there were always this many, so a four-box
  /// game and a six-box game show the same square. Fewer boxes spread out
  /// rather than growing, which keeps the strip reading as one component
  /// across games instead of resizing itself per screen.
  static const int _referenceBoxes = 6;

  @override
  Widget build(BuildContext context) {
    final gap = context.appSpacing.verticalXs;

    return SummarySection(
      title: title,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Past the reference count there is no spare width to give away, so
          // fall back to sharing what there is.
          if (boxes.length >= _referenceBoxes || !constraints.hasBoundedWidth) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < boxes.length; i++) ...[
                  if (i > 0) HorizontalGap.custom(gap),
                  Expanded(child: _BoxTile(box: boxes[i])),
                ],
              ],
            );
          }

          final tile =
              (constraints.maxWidth - gap * (_referenceBoxes - 1)) /
              _referenceBoxes;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            // Ends flush with the cards above and below; the slack goes
            // between the tiles.
            mainAxisAlignment: boxes.length > 1
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.center,
            children: [
              for (final box in boxes)
                SizedBox(
                  width: tile,
                  child: _BoxTile(box: box),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _BoxTile extends StatelessWidget {
  const _BoxTile({required this.box});

  final RoundBox box;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final color = verdictColor(
      context,
      box.verdict,
      lowerIsBetter: box.lowerIsBetter,
    );

    return Semantics(
      label: '${box.semanticLabel}: ${box.hits} of ${box.putts} made',
      child: Column(
        children: [
          AppText.bodySmall(
            // A space, not an empty string: the unlabelled middle boxes still
            // need to reserve the line so every tile starts at the same y.
            box.label.isEmpty ? ' ' : box.label,
            context: context,
            fontWeight: FontWeight.w600,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const VerticalGap.tiny(),
          // Square, not just a short bar, so a perfect set's star has room to
          // sit above the fraction instead of overlapping it.
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(dimensions.radiusSmall),
              ),
              // The fraction is centred on its own, independent of the star,
              // so it sits in the exact same spot whether the set was
              // perfect or not - stacking both in one centred Column would
              // push the fraction down whenever the star is added.
              child: Stack(
                children: [
                  Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AppText.bodySmall(
                        '${box.hits}/${box.putts}',
                        context: context,
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  // A perfect set is starred whatever the colour underneath:
                  // green when the player clears the whole set often enough
                  // for it to be normal, blue when it's a step above their
                  // own norm.
                  if (box.perfect)
                    Positioned(
                      top: 4,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Icon(Icons.star, size: 12, color: color),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const VerticalGap.tiny(),
          AppText.label(
            '${box.percent.round()}%',
            context: context,
            color: colors.textMuted,
          ),
        ],
      ),
    );
  }
}
