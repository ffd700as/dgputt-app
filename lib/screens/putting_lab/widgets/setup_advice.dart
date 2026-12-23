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

  /// With fewer than two there is nothing to test yet.
  int get _options => setup.optionCount < LabExperiment.minOptions
      ? LabExperiment.minOptions
      : setup.optionCount;

  String get _noun => setup.parameter.noun;

  (String, String, String?) _comparison() => (
    'About ${labThousands(TestAdvice.puttsForAnswer(_options))} putts for a '
        'clear answer',
    'That is if the best $_noun is ${TestAdvice.extraPer100} putts per 100 '
        'better than the others. You can stop earlier, and see how sure it is.',
    _options > LabExperiment.minOptions
        ? 'With two options it takes about '
              '${TestAdvice.puttsForAnswer(LabExperiment.minOptions)}.'
        : null,
  );

  (String, String, String?) _battle() {
    int wins(int rounds) =>
        (10 * TestAdvice.battleWin(_options, rounds)).round();
    const int most = ExperimentSetupProvider.maxRounds;
    final int now = wins(setup.rounds);
    final int best = wins(most);
    final int count = setup.optionCount;
    return (
      '${count == 1 ? '1 option' : '$count ${setup.parameter.plural}'}, '
          '${labCount(count * setup.rounds, 'putt')}',
      'A fun result, ${now <= 6 ? 'mostly luck' : 'not proof'}. If one is '
          '${TestAdvice.extraPer100} per 100 better than the rest, it wins '
          'about $now of 10 battles like this.',
      best > now ? 'With $most rounds it wins $best of 10.' : null,
    );
  }
}
