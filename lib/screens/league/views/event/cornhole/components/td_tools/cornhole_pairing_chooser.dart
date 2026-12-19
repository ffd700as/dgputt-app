import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/league/cornhole_round_guidance.dart';
import 'package:material_ui/material_ui.dart';

/// Round one of a fixed-team cornhole event: pick Swiss or Round Robin.
///
/// Each option is a card with its round counts up front and its trade-off
/// inline, so the TD decides without opening a help dialog.
class CornholePairingChooser extends StatelessWidget {
  final int entrantCount;
  final String unitLabel;
  final bool roundRobinSelected;
  final ValueChanged<bool> onSelectRoundRobin;
  final VoidCallback onSetup;
  final bool canSetup;
  final String? setupBlocker;
  final bool isLoading;

  const CornholePairingChooser({
    super.key,
    required this.entrantCount,
    required this.unitLabel,
    required this.roundRobinSelected,
    required this.onSelectRoundRobin,
    required this.onSetup,
    required this.canSetup,
    required this.isLoading,
    this.setupBlocker,
  });

  @override
  Widget build(BuildContext context) {
    final int n = entrantCount;
    final int rr = CornholeRoundGuidance.roundRobinRounds(n);
    final int sMin = CornholeRoundGuidance.swissMin(n);
    final int sRec = CornholeRoundGuidance.swissRecommended(n);
    final int sMax = CornholeRoundGuidance.swissMax(n);
    final bool rrRecommended = CornholeRoundGuidance.recommendsRoundRobin(n);
    final bool swissSameAsRr = sRec >= rr;

    final swiss = _OptionCard(
      title: 'Swiss',
      recommended: !rrRecommended,
      selected: !roundRobinSelected,
      onTap: () => onSelectRoundRobin(false),
      description:
          'Each round pairs $unitLabel with a similar record. The best rise '
          'to the top in a few rounds.',
      numbers: swissSameAsRr
          ? _Numbers.single(sRec, 'rounds, the same as a full Round Robin')
          : _Numbers.triple(sMin, sRec, sMax),
      note: 'Late arrivals can join from the next round.',
      noteIcon: Icons.person_add_alt,
    );
    final roundRobin = _OptionCard(
      title: 'Round Robin',
      recommended: rrRecommended,
      selected: roundRobinSelected,
      onTap: () => onSelectRoundRobin(true),
      description:
          'Everyone plays everyone once. The fairest result, but the longest '
          'event.',
      numbers: _Numbers.single(rr, 'rounds to play everyone once'),
      note:
          'Adding a player later rebuilds the schedule and can repeat '
          'matchups. Pick it only when the roster is final.',
      noteIcon: Icons.warning_amber_rounded,
    );

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: context.appDimensions.paddingPage,
              children: [
                AppText.heading2('How should matches be paired?'),
                const VerticalGap.tiny(),
                AppText.bodySmall(
                  'Picked once for the whole event. Based on $n checked-in '
                  '$unitLabel.',
                  color: context.appColors.textMuted,
                ),
                const VerticalGap.medium(),
                // The recommended system goes first.
                if (rrRecommended) roundRobin else swiss,
                const VerticalGap.small(),
                if (rrRecommended) swiss else roundRobin,
                const VerticalGap.medium(),
                AppText.bodySmall(
                  'We recommend Round Robin for 4 or fewer, Swiss above that.',
                  color: context.appColors.textMuted,
                ),
              ],
            ),
          ),
          Padding(
            padding: context.appDimensions.paddingPage,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (setupBlocker != null) ...[
                  AppText.bodySmall(
                    setupBlocker!,
                    textAlign: TextAlign.center,
                    color: context.appColors.error,
                  ),
                  const VerticalGap.small(),
                ],
                AppButton.primary(
                  isLoading: isLoading,
                  disabled: !canSetup,
                  icon: roundRobinSelected
                      ? Icons.format_list_numbered_rounded
                      : Icons.shuffle,
                  label: roundRobinSelected
                      ? 'Set up round 1 with Round Robin'
                      : 'Set up round 1 with Swiss',
                  onPressed: onSetup,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Numbers {
  final List<(int, String, bool)> cells;
  final String? caption;

  _Numbers.triple(int min, int rec, int max)
    : cells = [
        (min, 'minimum', false),
        (rec, 'recommended', true),
        (max, 'maximum', false),
      ],
      caption = null;

  _Numbers.single(int value, String this.caption) : cells = [(value, '', true)];
}

class _OptionCard extends StatelessWidget {
  final String title;
  final bool recommended;
  final bool selected;
  final VoidCallback onTap;
  final String description;
  final _Numbers numbers;
  final String note;
  final IconData noteIcon;

  const _OptionCard({
    required this.title,
    required this.recommended,
    required this.selected,
    required this.onTap,
    required this.description,
    required this.numbers,
    required this.note,
    required this.noteIcon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(context.appDimensions.radiusCard);
    return Material(
      color: colors.surface,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          padding: context.appDimensions.paddingCard,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: selected ? colors.primary : colors.surfaceMutedStrong,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: selected ? colors.primary : colors.textMuted,
                  ),
                  const HorizontalGap.small(),
                  Expanded(child: AppText.heading2(title)),
                  if (recommended)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.successMuted,
                        borderRadius: BorderRadius.circular(
                          context.appDimensions.radiusCard,
                        ),
                      ),
                      child: AppText.label(
                        'Recommended',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
              const VerticalGap.small(),
              AppText.bodySmall(description),
              const VerticalGap.small(),
              _numbersRow(context),
              const VerticalGap.small(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(noteIcon, size: 16, color: colors.textMuted),
                  const HorizontalGap.tiny(),
                  Expanded(child: AppText.label(note, color: colors.textMuted)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _numbersRow(BuildContext context) {
    final colors = context.appColors;
    final box = BoxDecoration(
      color: colors.surfaceMuted,
      borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
    );
    if (numbers.caption != null) {
      final (value, _, _) = numbers.cells.first;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: box,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            AppText.heading1('$value'),
            const HorizontalGap.small(),
            Expanded(
              child: AppText.label(numbers.caption!, color: colors.textMuted),
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: box,
      child: Row(
        children: [
          for (final (value, label, highlight) in numbers.cells)
            Expanded(
              child: Column(
                children: [
                  AppText.heading1(
                    '$value',
                    color: highlight ? colors.primary : null,
                  ),
                  AppText.label(label, color: colors.textMuted),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
