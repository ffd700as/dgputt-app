import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

/// Which summary screen the guide describes.
///
/// Most games share one shape - a score placed in the player's normal range,
/// a breakdown strip, milestones. Cornhole and aim do not: one reads a match
/// against an opponent, the other a pattern of hitpoints, so each needs its
/// own explanation of what the colours and symbols mean.
enum SummaryGuideKind { range, cornhole, aim }

/// The colour roles the summary screens use, named once here so the guide
/// explains exactly the colours that are on screen.
enum SummaryGuideTone {
  /// Green - the expected good result.
  good,

  /// Blue - better than the player's own norm.
  better,

  /// Orange - the wrong side of it.
  worse,

  /// Brand yellow - a personal achievement badge.
  achievement,

  /// The game's own colour, for information that isn't a verdict.
  game,

  /// Muted - plain description with no colour to teach.
  neutral,
}

/// One explained element of a summary screen.
class SummaryGuideEntry {
  const SummaryGuideEntry({
    required this.title,
    required this.body,
    this.icon,
    this.tone = SummaryGuideTone.neutral,
  });

  final String title;
  final String body;

  /// The glyph as it appears on the summary itself, so the entry is
  /// recognisable rather than merely described.
  final IconData? icon;

  final SummaryGuideTone tone;
}

/// What each summary screen is telling the player.
///
/// The summary cards themselves stay clean of explanation and cross-referral -
/// they make their claim and stop. Everything about how to *read* them lives
/// here, one tap away under the app bar's info button, which is where a
/// player already looks to find out how a game works.
abstract final class SummaryGuide {
  /// The sheet's heading.
  static const String title = 'Reading your summary';

  /// The closing line every guide ends on: this screen is one round, and the
  /// long view lives in Progress.
  static const SummaryGuideEntry _progress = SummaryGuideEntry(
    title: 'The longer view',
    body:
        'This screen is about the round you just played. Progress keeps the '
        'history - every round, distance and trend over time, and the stats '
        'these verdicts are measured against.',
    icon: Icons.insights,
  );

  static List<SummaryGuideEntry> entriesFor(SummaryGuideKind kind) {
    switch (kind) {
      case SummaryGuideKind.range:
        return _range;
      case SummaryGuideKind.cornhole:
        return _cornhole;
      case SummaryGuideKind.aim:
        return _aim;
    }
  }

  static const List<SummaryGuideEntry> _range = [
    SummaryGuideEntry(
      title: 'Your round, up top',
      body:
          'The big number is what you scored, with the share of putts you '
          'made - and the distance you played from - underneath it.',
    ),
    SummaryGuideEntry(
      title: 'Green: a normal round for you',
      body:
          'The row under the score places this round against the range you '
          'usually post in this game. Green means it landed inside that '
          'range, which is where most of your rounds belong.',
      icon: Icons.check_circle_outline,
      tone: SummaryGuideTone.good,
    ),
    SummaryGuideEntry(
      title: 'Blue: above your usual',
      body:
          'You cleared the range you normally post. The arrow always points '
          'the way the result went, so in the games where a lower score is '
          'the better one it points down.',
      icon: Icons.trending_up,
      tone: SummaryGuideTone.better,
    ),
    SummaryGuideEntry(
      title: 'Orange: below your usual',
      body:
          'Under the range you normally post. Rounds land here regularly - '
          'the range is built to hold most of them, not all.',
      icon: Icons.trending_down,
      tone: SummaryGuideTone.worse,
    ),
    SummaryGuideEntry(
      title: 'Yellow: you earned something',
      body:
          'A yellow badge takes over that row when the round beat your own '
          'record rather than merely met it - a personal best, a flawless '
          'round, or a best for the month or year.',
      icon: Icons.emoji_events,
      tone: SummaryGuideTone.achievement,
    ),
    SummaryGuideEntry(
      title: 'The strip of tiles',
      body:
          'One tile per distance, or per stretch of the round for the games '
          'that stay put, carrying the same three colours. A star marks a set '
          'you made every putt in; the percentage under each tile is that '
          'tile\'s hit rate.',
      icon: Icons.star,
    ),
    SummaryGuideEntry(
      title: 'Milestones',
      body:
          'How far this round moved you toward today\'s putt goal and up '
          'the game\'s level ladder. A gold bar with a trophy means this '
          'round was the one that leveled you up.',
      icon: Icons.military_tech,
      tone: SummaryGuideTone.achievement,
    ),
    _progress,
  ];

  static const List<SummaryGuideEntry> _cornhole = [
    SummaryGuideEntry(
      title: 'The match, up top',
      body:
          'Your points against your opponent\'s, and the distance you both '
          'putted from.',
    ),
    SummaryGuideEntry(
      title: 'Green: the win you were meant to get',
      body:
          'The verdict row reads the result against the odds. Green is a '
          'win you were favoured to take.',
      icon: Icons.emoji_events,
      tone: SummaryGuideTone.good,
    ),
    SummaryGuideEntry(
      title: 'Blue: an upset',
      body:
          'A win over an opponent who was favoured to beat you. Rarer than '
          'a green one, and worth more.',
      icon: Icons.emoji_events,
      tone: SummaryGuideTone.better,
    ),
    SummaryGuideEntry(
      title: 'Orange: a loss',
      body:
          'The verdict is gentler on a loss to a stronger putter than on '
          'one you were expected to win.',
      icon: Icons.sports_mma,
      tone: SummaryGuideTone.worse,
    ),
    SummaryGuideEntry(
      title: 'The odds bar',
      body:
          'Before a putt was thrown, this is how often you beat this '
          'opponent over a full match - worked out from your own cornhole '
          'record at this distance against their skill level. Your share is '
          'the filled part of the bar.',
      icon: Icons.percent,
      tone: SummaryGuideTone.game,
    ),
    SummaryGuideEntry(
      title: 'Flame or snowflake',
      body:
          'Only appears when your opponent putted away from their usual '
          'level: a flame means they ran hot, a snowflake means they were '
          'off. It says how much of the result was them rather than you.',
      icon: Icons.local_fire_department,
    ),
    SummaryGuideEntry(
      title: 'Milestones',
      body:
          'How far this match moved you toward today\'s putt goal and up '
          'cornhole\'s level ladder. A gold bar with a trophy means this '
          'match was the one that leveled you up.',
      icon: Icons.military_tech,
      tone: SummaryGuideTone.achievement,
    ),
    _progress,
  ];

  static const List<SummaryGuideEntry> _aim = [
    SummaryGuideEntry(
      title: 'The chips',
      body:
          'Points, makes and hits, then the two that describe your stroke. '
          'Accuracy is where the middle of your group sat against your aim '
          'point; precision is how tightly the group held together. The small '
          'arrow under each compares it with your own average - green when '
          'you beat it, red when you did not.',
    ),
    SummaryGuideEntry(
      title: 'The reading',
      body:
          'One card names the loudest thing in this round\'s pattern rather '
          'than repeating every number, so you get one thing to work on '
          'instead of five.',
      icon: Icons.gps_fixed,
      tone: SummaryGuideTone.game,
    ),
    SummaryGuideEntry(
      title: 'Arrows: which way you leaned',
      body:
          'Your group centred off your aim point in that direction. Left '
          'and right are a line problem; high and low are pace. A lean is the '
          'cheapest thing in putting to fix - the same stroke, started '
          'somewhere else.',
      icon: Icons.arrow_back,
      tone: SummaryGuideTone.game,
    ),
    SummaryGuideEntry(
      title: 'Double arrows: the shape of your spread',
      body:
          'Side to side means your pace repeated but your line did not; up '
          'and down means the opposite. A group can be perfectly centred and '
          'still stretch one way.',
      icon: Icons.swap_horiz,
      tone: SummaryGuideTone.game,
    ),
    SummaryGuideEntry(
      title: 'Blue and orange',
      body:
          'When the round\'s grouping is the story, blue means a tighter '
          'group than you usually manage and orange a looser one.',
      icon: Icons.trending_up,
      tone: SummaryGuideTone.better,
    ),
    SummaryGuideEntry(
      title: 'The hit map',
      body:
          'Every putt you marked, on the basket. Green dots went in, red '
          'ones missed, the crosshair is your aim point, and the extra marker '
          'is the middle of your group - the gap between those two is your '
          'accuracy. Use the toggle to show hits or misses alone.',
      icon: Icons.center_focus_strong,
    ),
    SummaryGuideEntry(
      title: 'Per distance',
      body:
          'Under the map, the same round split by the distance each putt '
          'came from - where the points, the makes and the grouping went.',
      icon: Icons.table_rows,
    ),
    _progress,
  ];
}

/// The guide's entries as bottom-sheet content: a coloured glyph, the thing
/// it names, and what it means.
class SummaryGuideContent extends StatelessWidget {
  const SummaryGuideContent({
    super.key,
    required this.entries,
    required this.gameColor,
  });

  final List<SummaryGuideEntry> entries;

  /// The colour [SummaryGuideTone.game] resolves to - the playing game's own.
  final Color gameColor;

  Color _color(BuildContext context, SummaryGuideTone tone) {
    final colors = context.appColors;
    switch (tone) {
      case SummaryGuideTone.good:
        return colors.success;
      case SummaryGuideTone.better:
        return colors.secondary;
      case SummaryGuideTone.worse:
        return colors.warning;
      case SummaryGuideTone.achievement:
        return colors.primary;
      case SummaryGuideTone.game:
        return gameColor;
      case SummaryGuideTone.neutral:
        return colors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in entries) ...[
          _Entry(entry: entry, color: _color(context, entry.tone)),
          const VerticalGap.medium(),
        ],
      ],
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({required this.entry, required this.color});

  final SummaryGuideEntry entry;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final icon = entry.icon;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // A filled swatch even where there is no glyph, so the colour being
        // explained is always shown next to the words explaining it.
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: icon == null
              ? Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                )
              : Icon(icon, size: 15, color: color),
        ),
        const HorizontalGap.small(),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.bodySmall(
                entry.title,
                context: context,
                fontWeight: FontWeight.bold,
              ),
              const VerticalGap.tiny(),
              AppText.bodySmall(
                entry.body,
                context: context,
                color: context.appColors.textMuted,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
