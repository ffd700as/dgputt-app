import 'dart:math' as math;

import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/providers/putting_lab/experiment_setup_provider.dart';
import 'package:dgputt/screens/putting_lab/reliable_result_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/services/putting_lab/test_advice.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// `1,400`.
String labThousands(int number) =>
    NumberFormat.decimalPattern('en').format(number);

/// What to expect of the experiment as it is set up now. Advice only: the
/// player can test as many options for as long as they like.
class SetupAdvice extends StatelessWidget {
  const SetupAdvice({super.key, required this.setup});

  final ExperimentSetupProvider setup;

  @override
  Widget build(BuildContext context) {
    final Color color = context.gameColors.puttingLab;
    final (String title, String body, String? tip) = setup.isBattle
        ? _battle()
        : _comparison();
    return LabCard(
      tint: color,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            setup.isBattle ? Icons.emoji_events : Icons.insights,
            color: color,
            size: 28,
          ),
          const HorizontalGap.medium(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText.body(title, fontWeight: FontWeight.bold),
                const VerticalGap.tiny(),
                AppText.bodySmall(body),
                if (tip != null) ...[
                  const VerticalGap.tiny(),
                  AppText.bodySmall(tip, fontWeight: FontWeight.bold),
                ],
                AppButton.text(
                  label: 'How to get a reliable result',
                  size: AppButtonSize.compact,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const ReliableResultScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  int get _options => setup.rows.length;

  /// Putts in a round, whichever the option.
  int get _round => _options * setup.puttsPerSet;

  (String, String, String?) _comparison() {
    final int putts = TestAdvice.puttsForAnswer(_options);
    return (
      'About ${labThousands(putts)} putts for a clear answer',
      'That is about ${labThousands((putts / _round).round())} rounds of '
          '${labCount(_round, 'putt')}, if the best ${setup.parameter.single} '
          'is ${TestAdvice.extraPer100} putts per 100 better than the others. '
          'You can stop earlier.',
      _options > LabExperiment.minOptions
          ? 'With two options it takes about '
                '${TestAdvice.puttsForAnswer(LabExperiment.minOptions)}.'
          : null,
    );
  }

  (String, String, String?) _battle() {
    int wins(int rounds) =>
        (10 * TestAdvice.battleWin(_options, rounds * setup.puttsPerSet))
            .round();
    final int rounds = setup.rounds;
    final int more = math.min(2 * rounds, ExperimentSetupProvider.maxRounds);
    final int now = wins(rounds);
    final int then = wins(more);
    final String one = setup.parameter.single;
    return (
      labCount(_round * rounds, 'putt'),
      '$_options ${setup.parameter.plural}, '
          '${labCount(setup.puttsPerSet, 'putt')} each, $rounds rounds. If '
          'one $one is ${TestAdvice.extraPer100} per 100 better than the '
          'rest, it wins about $now of 10 battles like this.',
      then > now ? 'With $more rounds it wins $then of 10.' : null,
    );
  }
}
