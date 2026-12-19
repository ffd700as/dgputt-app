import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/finish_event_flow.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/td_tools/cornhole_create_new_round.dart';
import 'package:dgputt/services/league/cornhole_round_guidance.dart';
import 'package:dgputt/services/league/swiss_rematch_planner.dart';
import 'package:material_ui/material_ui.dart';

/// Shown once the newest round is fully scored: says whether this is a good
/// place to stop, and offers the next round and Finish event side by side.
///
/// The advice depends on the pairing system:
/// - Swiss: progress against the minimum, recommended and maximum rounds, plus
///   what the standings say (one unbeaten leader, or not yet).
/// - Swiss with no fresh matchups left: a preview of a round with rematches.
/// - Round Robin: rounds left in the cycle, or that the cycle is complete.
/// - Floating teams: no natural end, so both choices are equal.
class CornholeNextStepCard extends StatelessWidget {
  final LeagueEventProvider value;
  final int index;
  final int entrantCount;
  final PageController pageController;

  const CornholeNextStepCard({
    super.key,
    required this.value,
    required this.index,
    required this.entrantCount,
    required this.pageController,
  });

  @override
  Widget build(BuildContext context) {
    final _Advice advice = _adviceFor();
    final colors = context.appColors;

    void create({bool allowRematches = false}) => createNextCornholeRound(
      context: context,
      value: value,
      index: index,
      pageController: pageController,
      allowRematches: allowRematches,
    );
    void finish() => finishEventWithProgress(context, value);

    final AppButton createButton = advice.createPrimary
        ? AppButton.primary(
            label: advice.createLabel,
            icon: advice.createIcon,
            onPressed: () => create(allowRematches: advice.rematches != null),
          )
        : AppButton.outlined(
            label: advice.createLabel,
            icon: advice.createIcon,
            onPressed: () => create(allowRematches: advice.rematches != null),
          );
    final AppButton finishButton = advice.createPrimary
        ? AppButton.outlined(
            label: 'Finish event',
            icon: Icons.flag_outlined,
            onPressed: finish,
          )
        : AppButton.primary(
            label: 'Finish event',
            icon: Icons.flag_outlined,
            onPressed: finish,
          );

    return Container(
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        border: Border.all(color: colors.surfaceMutedStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(advice.icon, color: advice.iconColor(colors)),
              const HorizontalGap.small(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText.body(advice.title, fontWeight: FontWeight.bold),
                    if (advice.subtitle != null)
                      AppText.label(advice.subtitle!, color: colors.textMuted),
                  ],
                ),
              ),
            ],
          ),
          if (advice.progress != null) ...[
            const VerticalGap.small(),
            _SwissProgress(progress: advice.progress!),
          ],
          const VerticalGap.small(),
          AppText.bodySmall(advice.body),
          if (advice.rematches != null) ...[
            const VerticalGap.small(),
            _RematchPreview(preview: advice.rematches!, roundIndex: index + 1),
          ],
          const VerticalGap.medium(),
          if (advice.createPrimary) ...[
            createButton,
            const VerticalGap.small(),
            finishButton,
          ] else ...[
            finishButton,
            const VerticalGap.small(),
            createButton,
          ],
        ],
      ),
    );
  }

  _Advice _adviceFor() {
    final int nextRound = index + 2;
    if (value.isFloatingTeams) {
      return _Advice(
        icon: Icons.task_alt,
        title: 'Round ${index + 1} done',
        body:
            'Floating teams have no natural end. Draw another round or finish '
            'when time is up.',
        createLabel: 'Draw teams and create round $nextRound',
        createIcon: Icons.shuffle,
        createPrimary: true,
      );
    }

    if (value.pairingMode == PairingMode.roundRobin) {
      final int size = value.rrEpochSize > 0
          ? value.rrEpochSize
          : CornholeRoundGuidance.roundRobinRounds(entrantCount);
      final int played = (index - value.rrEpochStartRound + 1).clamp(0, size);
      final int left = size - played;
      if (left <= 0) {
        return _Advice(
          icon: Icons.emoji_events_outlined,
          title: 'Round Robin complete',
          subtitle: '$size of $size rounds',
          body:
              'Everyone has played everyone once, so the standings are final. '
              'A second cycle plays every matchup again: $size more rounds.',
          createLabel: 'Start a second cycle',
          createIcon: Icons.replay,
          createPrimary: false,
        );
      }
      return _Advice(
        icon: Icons.task_alt,
        title: 'Round ${index + 1} done',
        subtitle: 'Round $played of $size in this Round Robin',
        body: left == 1
            ? '1 round left until everyone has played everyone.'
            : '$left rounds left until everyone has played everyone.',
        createLabel: 'Create round $nextRound',
        createIcon: Icons.add_circle_outline,
        createPrimary: true,
      );
    }

    // Swiss.
    final int played = index + 1;
    final int sMin = CornholeRoundGuidance.swissMin(entrantCount);
    final int sRec = CornholeRoundGuidance.swissRecommended(entrantCount);
    final int sMax = CornholeRoundGuidance.swissMax(entrantCount);
    final progress = _Progress(played: played, min: sMin, rec: sRec, max: sMax);

    if (!value.canGenerateNextRoundCached) {
      final SwissRematchPreview? preview = value.previewSwissRematchRound(
        index + 1,
      );
      return _Advice(
        icon: Icons.sync_problem,
        warning: true,
        title: 'Fresh matchups are used up',
        subtitle: 'Round $played of max $sMax',
        body:
            'Round $nextRound can\'t be paired without someone meeting an '
            'opponent again. To keep playing, allow rematches: players are '
            'still paired by record, and each rematch is against the opponent '
            'they met longest ago.',
        rematches: preview,
        createLabel: 'Create round $nextRound with rematches',
        createIcon: Icons.sync,
        createPrimary: false,
      );
    }

    final List<CornholeRecord> records = cornholeRecords(
      value.matchesPerRound,
      index,
    );
    final List<CornholeRecord> unbeaten = records
        .where((r) => r.losses == 0 && r.wins > 0)
        .toList();
    final String standing = unbeaten.length == 1
        ? '${unbeaten.first.name} is ${unbeaten.first.wins}-0 and leads '
              'outright, so finishing now gives a clear winner.'
        : unbeaten.length > 1
        ? '${unbeaten.length} are still unbeaten. Another round separates '
              'them.'
        : 'Nobody is unbeaten. The recommended rounds settle the top places.';

    if (played < sMin) {
      final int more = sMin - played;
      return _Advice(
        icon: Icons.task_alt,
        title: 'Round ${index + 1} done',
        subtitle: '$played of $sRec recommended rounds played',
        progress: progress,
        body: more == 1
            ? '1 more round is needed before a clear winner can emerge.'
            : '$more more rounds are needed before a clear winner can emerge.',
        createLabel: 'Create round $nextRound',
        createIcon: Icons.add_circle_outline,
        createPrimary: true,
      );
    }
    if (played < sRec) {
      return _Advice(
        icon: Icons.task_alt,
        title: 'Keep playing or finish?',
        subtitle: '$played of $sRec recommended rounds played',
        progress: progress,
        body: '$standing Round $nextRound also settles the places behind.',
        createLabel: 'Create round $nextRound',
        createIcon: Icons.add_circle_outline,
        createPrimary: true,
      );
    }
    return _Advice(
      icon: Icons.emoji_events_outlined,
      title: played >= sMax
          ? 'Maximum rounds played'
          : 'Recommended rounds played',
      subtitle: '$played rounds played, max $sMax',
      progress: progress,
      body: played >= sMax
          ? 'The standings are settled. More rounds add playing time but '
                'rarely change who wins.'
          : '$standing More rounds are fine if there is time.',
      createLabel: 'Create round $nextRound',
      createIcon: Icons.add_circle_outline,
      createPrimary: false,
    );
  }
}

class _Progress {
  final int played;
  final int min;
  final int rec;
  final int max;

  const _Progress({
    required this.played,
    required this.min,
    required this.rec,
    required this.max,
  });
}

class _Advice {
  final IconData icon;
  final bool warning;
  final String title;
  final String? subtitle;
  final String body;
  final _Progress? progress;
  final SwissRematchPreview? rematches;
  final String createLabel;
  final IconData createIcon;

  /// True when playing on is the advice; false when finishing is.
  final bool createPrimary;

  const _Advice({
    required this.icon,
    required this.title,
    required this.body,
    required this.createLabel,
    required this.createIcon,
    required this.createPrimary,
    this.warning = false,
    this.subtitle,
    this.progress,
    this.rematches,
  });

  Color iconColor(AppColorsTheme colors) =>
      warning ? colors.warning : colors.success;
}

/// A bar from round 0 to the maximum, with ticks at the minimum and the
/// recommended count.
class _SwissProgress extends StatelessWidget {
  final _Progress progress;

  const _SwissProgress({required this.progress});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final int max = progress.max < 1 ? 1 : progress.max;
    final double filled = (progress.played / max).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: filled,
            minHeight: 8,
            color: colors.primary,
            backgroundColor: colors.surfaceMuted,
          ),
        ),
        const VerticalGap.tiny(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            AppText.label('min ${progress.min}', color: colors.textMuted),
            AppText.label(
              'recommended ${progress.rec}',
              fontWeight: FontWeight.bold,
            ),
            AppText.label('max ${progress.max}', color: colors.textMuted),
          ],
        ),
      ],
    );
  }
}

class _RematchPreview extends StatelessWidget {
  final SwissRematchPreview preview;
  final int roundIndex;

  const _RematchPreview({required this.preview, required this.roundIndex});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppText.label(
            'Round ${roundIndex + 1} preview · ${preview.matches.length} '
            '${preview.matches.length == 1 ? 'match' : 'matches'}',
            fontWeight: FontWeight.bold,
          ),
          const VerticalGap.tiny(),
          for (final m in preview.matches)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: AppText.bodySmall(
                      '${m.nameA} v ${m.nameB}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  AppText.label(
                    m.lastMetRound == null
                        ? 'first meeting'
                        : 'last met R${m.lastMetRound! + 1}',
                    color: colors.textMuted,
                  ),
                ],
              ),
            ),
          if (preview.byeName != null)
            AppText.label(
              '${preview.byeName} has the bye',
              color: colors.textMuted,
            ),
        ],
      ),
    );
  }
}
