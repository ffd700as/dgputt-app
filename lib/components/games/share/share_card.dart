import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/share/share_card_shell.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The fixed, designed SQUARE card - the "sticker" composited on the 9:16
/// background. Identical on every share; only the background behind it changes.
///
/// Implements the drill session card design using design-system tokens
/// (`context.appColors` for colour, `context.appText` for typography, gap
/// widgets for spacing), matching how the design reference itself tokenised
/// colours and fonts while keeping the bespoke graphic geometry as fixed px.
/// Wears the common [ShareCardShell], which owns the surface, the brand
/// header, the footer and the 1080 logical canvas.
class ShareCard extends StatelessWidget {
  const ShareCard({super.key, required this.data});

  final ShareCardData data;

  /// Evergreen fallback so the descriptor is never empty/negative.
  static const String _fallbackHighlight = 'PUTTING IN THE EFFORT';

  /// Hero size for a single drill score - as large as the canvas allows.
  static const double _singleScoreFontSize = 400;

  /// An ordinal tail's share of the hero size.
  static const double _ordinalScale = 0.3;

  /// Base size for a subordinate score unit, before a card's own
  /// `scoreUnitScale`.
  static const double _subordinateUnitSize = 86;

  /// Small caps label under a figure on the score line - the "PLACE" under a
  /// placement. One size for every caption there, so they read as one row of
  /// labels however different the figures above them are.
  static const double _captionSize = 44;

  /// The air between a figure and its caption. Small: the two are one stat.
  static const double _captionGap = 18;

  /// The rule between two labelled figures on the score line.
  static const double _scoreRuleWidth = 3;
  static const double _scoreRuleGap = 44;

  /// Finds the rule between two labelled figures on the score line.
  static const Key scoreRuleKey = Key('shareCardScoreRule');

  /// The hero size for [score], which for a scoreline shrinks as it lengthens
  /// so it fits the card's 1080px canvas on its own line.
  ///
  /// Cornhole's "11-7" is four characters; jyly pairs two three-digit scores
  /// ("571-406") and needs roughly half that size. Sized off the string rather
  /// than the game so any format lands somewhere sensible without being listed
  /// here - the card's FittedBox is a backstop, not the plan, since it scales
  /// the whole block and would shrink everything else along with the score.
  static double scoreFontSize(String score, ShareScoreLayout layout) {
    if (layout == ShareScoreLayout.single) return _singleScoreFontSize;
    return switch (score.length) {
      <= 3 => 360,
      4 => 320,
      5 => 280,
      6 => 240,
      7 => 200,
      _ => 170,
    };
  }

  @override
  Widget build(BuildContext context) {
    return ShareCardShell(
      date: data.date,
      flag: data.flag,
      // The block sits a touch above centre, so the identity mark and score
      // read as the middle of the card once the footer is accounted for.
      contentAlignment: const Alignment(0, -0.12),
      contentBuilder: (context) => ShareCardContent(data: data),
    );
  }
}

/// The card's middle block on its own: identity mark, score, descriptor and
/// support stats.
///
/// Split out from [ShareCard] so the same block can be shown in-app without
/// the shell's chrome. What a player sees in a result dialog and what they
/// post are then the same drawing, not two implementations kept in step by
/// hand - see [ShareCardContentPreview].
class ShareCardContent extends StatelessWidget {
  const ShareCardContent({super.key, required this.data});

  final ShareCardData data;

  /// Evergreen fallback so the descriptor is never empty/negative.
  static const String _fallbackHighlight = ShareCard._fallbackHighlight;

  static const double _contentW = ShareCardShell.contentWidth;

  @override
  Widget build(BuildContext context) => _content(context);

  static double scoreFontSize(String score, ShareScoreLayout layout) =>
      ShareCard.scoreFontSize(score, layout);

  Widget _content(BuildContext context) {
    // Per-game accent from the DS (single source of truth); icon from the
    // design's icon map.
    final accent =
        data.color ?? GameIdentity.colorForKey(context, data.gameKey);
    final icon = data.iconData ?? GameIdentity.iconForKey(data.gameKey);
    final descriptor = (data.highlight?.trim().isNotEmpty ?? false)
        ? data.highlight!
        : _fallbackHighlight;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _identity(context, icon, accent),
        const VerticalGap.xLarge(),
        data.aimResult == null
            ? _score(context)
            : _aimResult(context, data.aimResult!),
        const VerticalGap.xLarge(),
        _descriptor(context, descriptor),
        if (data.stat != null || data.secondaryStat != null) ...[
          const VerticalGap.xLarge(),
          _supportStats(context),
        ],
      ],
    );
  }

  Widget _identity(BuildContext context, IconData icon, Color accent) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 170,
          height: 170,
          decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          alignment: Alignment.center,
          // White glyph on the saturated game accent - a brand identity mark,
          // intentionally constant across light/dark (per the reference).
          child: data.iconAsset == null
              ? Icon(icon, size: 90, color: Colors.white)
              : SvgPicture.asset(
                  data.iconAsset!,
                  width: 90,
                  height: 90,
                  colorFilter: const ColorFilter.mode(
                    Colors.white,
                    BlendMode.srcIn,
                  ),
                ),
        ),
        const VerticalGap.medium(),
        Text(
          data.title.toUpperCase(),
          textAlign: TextAlign.center,
          style: context.appText.heading2.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 52,
            letterSpacing: 0.1 * 52,
            color: accent,
          ),
        ),
        if (data.scoreSubtitle?.trim().isNotEmpty ?? false) ...[
          const VerticalGap.small(),
          Text(
            data.scoreSubtitle!,
            textAlign: TextAlign.center,
            style: context.appText.body.copyWith(
              fontWeight: FontWeight.w600,
              // A match's standing line ("I BEAT SAM") is the headline the
              // scoreline supports, so it is set larger than a drill's.
              fontSize: data.scoreLayout == ShareScoreLayout.scoreline
                  ? 60
                  : 40,
              color: context.appColors.textMuted,
            ),
          ),
        ],
      ],
    );
  }

  Widget _score(BuildContext context) {
    final colors = context.appColors;
    final scoreSize = scoreFontSize(data.score, data.scoreLayout);
    final attached = data.scoreUnitStyle == ShareScoreUnitStyle.attached;
    final scoreCaption = data.scoreCaption?.trim() ?? '';
    // An attached unit is part of the number it trails, so it is never a
    // labelled figure of its own.
    final unitCaption = attached ? '' : (data.scoreUnitCaption?.trim() ?? '');

    final TextStyle scoreStyle = context.appText.heading1.copyWith(
      fontWeight: FontWeight.w700,
      fontSize: scoreSize,
      height: 1,
      letterSpacing: -0.02 * scoreSize,
      color: colors.textPrimary,
    );

    final Widget hero = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(data.score, style: scoreStyle),
        if (data.scoreOrdinal != null)
          Text(
            data.scoreOrdinal!,
            style: context.appText.heading1.copyWith(
              fontWeight: FontWeight.w700,
              // Tight against the number and well under it: the letters
              // spell how to read the figure, they are not the figure.
              fontSize: scoreSize * ShareCard._ordinalScale,
              height: 1,
              color: colors.textPrimary,
            ),
          ),
      ],
    );

    // Two labelled figures are two stats standing side by side, so a rule
    // divides them; an unlabelled unit is still a qualifier of the score and
    // just trails it.
    final bool ruled =
        data.scoreUnit != null &&
        scoreCaption.isNotEmpty &&
        unitCaption.isNotEmpty;

    // Both figures rest on one line, and so do both labels. A label hangs a
    // fixed gap under its figure's line box, and a big figure's box reaches
    // further below its baseline than a small one's - so the smaller figure's
    // gap makes that difference up. Measured off the two faces rather than
    // assumed, since the drop is the font's own.
    final double descentGap = ruled
        ? _descentOf(context, data.score, scoreStyle) -
              _descentOf(
                context,
                data.scoreUnit!,
                _unitStyle(context, scoreSize, attached: attached, ruled: true),
              )
        : 0;

    final Widget scoreBlock = _captioned(context, hero, scoreCaption);
    final Widget? unitBlock = data.scoreUnit == null
        ? null
        : _captioned(
            context,
            Text(
              data.scoreUnit!,
              style: _unitStyle(
                context,
                scoreSize,
                attached: attached,
                ruled: ruled,
              ),
            ),
            unitCaption,
            extraGap: descentGap > 0 ? descentGap : 0,
          );

    // A long hero shrinks itself rather than the whole card. The single-score
    // size is a flat 400, tuned for a drill's one or two digits; a longer
    // value ("10th" beside "100%") would otherwise overflow the canvas and
    // drag every other element down with it through the shell's own scale-down.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: ruled
          ? _ruledScore(
              context,
              scoreBlock,
              unitBlock!,
              scoreSize,
              scoreCaption,
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              // One baseline down the score line. Where a figure carries a
              // caption it is the caption's baseline that lands on it, so
              // every label sits on the same line whatever it labels.
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                scoreBlock,
                if (unitBlock != null) ...[
                  HorizontalGap.custom(attached ? 0 : 20),
                  unitBlock,
                ],
              ],
            ),
    );
  }

  /// Two labelled figures with the rule between them.
  ///
  /// The halves are held to one width, so the rule falls on the card's own
  /// centre line however wide either figure is, and each figure sits against
  /// it rather than drifting out to the card's edges.
  Widget _ruledScore(
    BuildContext context,
    Widget scoreBlock,
    Widget unitBlock,
    double scoreSize,
    String scoreCaption,
  ) {
    Widget half(Widget child, MainAxisAlignment alignment) => Row(
      mainAxisAlignment: alignment,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [child],
    );

    return IntrinsicWidth(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(child: half(scoreBlock, MainAxisAlignment.end)),
          const HorizontalGap.custom(ShareCard._scoreRuleGap),
          _scoreRule(context, height: scoreSize + _captionExtent(scoreCaption)),
          const HorizontalGap.custom(ShareCard._scoreRuleGap),
          Expanded(child: half(unitBlock, MainAxisAlignment.start)),
        ],
      ),
    );
  }

  /// A figure with its small caps label beneath it.
  ///
  /// Laid out bottom up, which puts the caption first in child order - and a
  /// Column hands its parent that first child's baseline. So the score line
  /// aligns on the labels rather than on the figures above them, with no
  /// measuring of descents.
  ///
  /// [extraGap] is added under the figure, to bring a smaller figure's
  /// baseline up onto the line a taller one rests on.
  Widget _captioned(
    BuildContext context,
    Widget figure,
    String caption, {
    double extraGap = 0,
  }) {
    if (caption.isEmpty) return figure;
    final Widget label = Text(
      caption.toUpperCase(),
      style: context.appText.label.copyWith(
        fontWeight: FontWeight.w600,
        fontSize: ShareCard._captionSize,
        height: 1,
        letterSpacing: 0.06 * ShareCard._captionSize,
        color: context.appColors.textMuted,
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      verticalDirection: VerticalDirection.up,
      children: [
        label,
        VerticalGap.custom(ShareCard._captionGap + extraGap),
        figure,
      ],
    );
  }

  /// How far [text] reaches below its baseline in [style].
  double _descentOf(BuildContext context, String text, TextStyle style) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final double descent =
        painter.height -
        painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    painter.dispose();
    return descent;
  }

  /// What a caption adds under the figure it labels - nothing when there is
  /// none. Lets the rule span exactly the block beside it.
  double _captionExtent(String caption) =>
      caption.isEmpty ? 0 : ShareCard._captionGap + ShareCard._captionSize;

  Widget _scoreRule(BuildContext context, {required double height}) {
    return Container(
      key: ShareCard.scoreRuleKey,
      width: ShareCard._scoreRuleWidth,
      height: height,
      // The same neutral hairline the card rules its footer with.
      color: ShareCardShell.divider(context),
    );
  }

  /// How the unit trailing the hero score is set.
  TextStyle _unitStyle(
    BuildContext context,
    double scoreSize, {
    required bool attached,
    required bool ruled,
  }) {
    final colors = context.appColors;
    return context.appText.heading1.copyWith(
      fontWeight: FontWeight.w700,
      // A ruled unit is a figure of its own standing beside the score, so it
      // is set with the score's ordinal: the two read as one line of type.
      // An attached unit is part of the number, so it is set just under it;
      // a subordinate one sits well below.
      fontSize: ruled
          ? scoreSize * ShareCard._ordinalScale
          : attached
          ? scoreSize * 0.6
          : ShareCard._subordinateUnitSize * data.scoreUnitScale,
      height: 1,
      // The card is locked to the light surface, where the brand yellow reads
      // at ~1.4:1 - invisible. textMuted keeps a subordinate unit legible
      // while staying under the hero score, and is the same token the card's
      // other secondary text uses.
      color: attached ? colors.textPrimary : colors.textMuted,
    );
  }

  Widget _aimResult(BuildContext context, ShareAimResult result) {
    final colors = context.appColors;
    return SizedBox(
      width: _contentW,
      height: 470,
      child: Row(
        children: [
          Expanded(flex: 2, child: _aimBasket(context, result)),
          const HorizontalGap.large(),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _aimMetric(
                  context,
                  value: '${result.score}',
                  label: 'SCORE',
                  color: result.score >= 0 ? colors.success : colors.error,
                  fontSize: 96,
                ),
                _aimMetric(
                  context,
                  value: '${result.accuracy.round()}%',
                  label: 'ACCURACY',
                  color: colors.textPrimary,
                  fontSize: 84,
                ),
                _aimMetric(
                  context,
                  value: '${result.precision.round()}%',
                  label: 'PRECISION',
                  color: colors.textPrimary,
                  fontSize: 84,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _aimBasket(BuildContext context, ShareAimResult result) {
    final colors = context.appColors;
    final totalShots = result.hitOffsets.length + result.missOffsets.length;
    final dotRadius = totalShots <= 18 ? 12.0 : 8.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: LayoutBuilder(
        builder: (context, constraints) => Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/basket.png',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            ),
            for (final offset in result.hitOffsets)
              Positioned(
                left:
                    offset.dx.clamp(0.0, 1.0).toDouble() *
                        constraints.maxWidth -
                    dotRadius,
                top:
                    offset.dy.clamp(0.0, 1.0).toDouble() *
                        constraints.maxHeight -
                    dotRadius,
                child: Container(
                  width: dotRadius * 2,
                  height: dotRadius * 2,
                  decoration: BoxDecoration(
                    color: colors.success,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            for (final offset in result.missOffsets)
              Positioned(
                left:
                    offset.dx.clamp(0.0, 1.0).toDouble() *
                        constraints.maxWidth -
                    dotRadius,
                top:
                    offset.dy.clamp(0.0, 1.0).toDouble() *
                        constraints.maxHeight -
                    dotRadius,
                child: Container(
                  width: dotRadius * 2,
                  height: dotRadius * 2,
                  decoration: BoxDecoration(
                    color: colors.error,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _aimMetric(
    BuildContext context, {
    required String value,
    required String label,
    required Color color,
    required double fontSize,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: context.appText.heading2.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: fontSize,
              height: 1,
              color: color,
            ),
          ),
        ),
        const VerticalGap.tiny(),
        Text(
          label,
          textAlign: TextAlign.center,
          style: context.appText.label.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 28,
            letterSpacing: 0.06 * 28,
            color: context.appColors.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _descriptor(BuildContext context, String descriptor) {
    final colors = context.appColors;
    // The star is reserved for the all-time personal best - the highest
    // highlight - so it stays a special mark rather than decorating every badge.
    final showStar = descriptor.trim().toUpperCase() == 'PERSONAL BEST';
    final showDiamond = descriptor.trim().toUpperCase() == 'FLAWLESS';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showStar) ...[
            Icon(Icons.star, size: 38, color: colors.textPrimary),
            const HorizontalGap.custom(12),
          ],
          if (showDiamond) ...[
            Icon(Icons.diamond, size: 38, color: colors.textPrimary),
            const HorizontalGap.custom(12),
          ],
          Text(
            descriptor.toUpperCase(),
            style: context.appText.label.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 42,
              letterSpacing: 0.08 * 42,
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _supportStats(BuildContext context) {
    final stats = [data.stat, data.secondaryStat].whereType<ShareStat>();
    if (stats.length == 1) return _support(context, stats.first);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final stat in stats) Expanded(child: _support(context, stat)),
      ],
    );
  }

  Widget _support(BuildContext context, ShareStat stat) {
    final colors = context.appColors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // A stat shares its half of the row with another, so a long value and
        // its suffix ("1509" beside "(+12)") shrink to fit rather than
        // overflowing into the neighbour.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                stat.value,
                style: context.appText.heading2.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 80,
                  height: 1,
                  color: colors.textPrimary,
                ),
              ),
              if (stat.valueSuffix != null) ...[
                const HorizontalGap.custom(10),
                Text(
                  stat.valueSuffix!,
                  style: context.appText.heading2.copyWith(
                    fontWeight: FontWeight.w700,
                    // 60% of the value: subordinate at a glance, still legible
                    // once the card is scaled down into a story. Muted for the
                    // same reason the hero score's unit is.
                    fontSize: 48,
                    height: 1,
                    color: colors.textMuted,
                  ),
                ),
              ],
              if (stat.icon != null) ...[
                const HorizontalGap.custom(10),
                Icon(
                  stat.icon,
                  size: 68,
                  color: stat.iconColor ?? colors.textPrimary,
                ),
              ],
            ],
          ),
        ),
        const VerticalGap.custom(6),
        Text(
          stat.label.toUpperCase(),
          style: context.appText.label.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 32,
            letterSpacing: 0.06 * 32,
            color: colors.textMuted,
          ),
        ),
      ],
    );
  }
}
