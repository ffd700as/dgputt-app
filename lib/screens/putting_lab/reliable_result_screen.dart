import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/screens/putting_lab/widgets/setup_advice.dart';
import 'package:dgputt/services/putting_lab/distance_advice.dart';
import 'package:dgputt/services/putting_lab/test_advice.dart';
import 'package:material_ui/material_ui.dart';

/// What makes the answer of an experiment more reliable. Nothing here is a
/// rule in the app.
class ReliableResultScreen extends StatelessWidget {
  const ReliableResultScreen({super.key});

  static String _putts(int options) =>
      labThousands(TestAdvice.puttsForAnswer(options));

  @override
  Widget build(BuildContext context) {
    final List<(IconData, String, String)> tips = [
      (
        Icons.filter_2,
        'Fewer options',
        'Two options take about ${_putts(2)} putts for a clear answer, three '
            'about ${_putts(3)} and ten about '
            '${_putts(LabExperiment.maxOptions)}.',
      ),
      (
        Icons.add_circle,
        'More putts',
        'Small differences need many putts. Spread them over several days.',
      ),
      (
        Icons.my_location,
        'The right distance',
        'Putt from where you hit about '
            '${labPercent(DistanceAdvice.bestRate)}. If nearly everything '
            'goes in, all options look equally good.',
      ),
      (
        Icons.shuffle,
        'Mix the order',
        'You warm up and get tired. Mix your putters as you throw them, and '
            'switch often between other options, so that it counts the same '
            'for all.',
      ),
      (
        Icons.rule,
        'Change one thing only',
        'Only what you test should differ. Keep the distance, wind and '
            'routine the same.',
      ),
      (
        Icons.visibility_off,
        'Hide the results',
        'Knowing who leads can change how you putt. The setup has a switch '
            'that hides it until you ask.',
      ),
    ];
    return Scaffold(
      appBar: const PuttingLabAppBar(title: 'reliable result'),
      body: SafeArea(
        child: LabPage(
          buttons: [
            AppButton.primary(
              label: 'Got it',
              onPressed: () => Navigator.pop(context),
            ),
          ],
          children: [
            AppText.body(
              'Test what you like. These make the answer more reliable, the '
              'most important first.',
            ),
            const VerticalGap.medium(),
            LabCard(
              child: Column(
                spacing: context.appSpacing.verticalMd,
                children: [
                  for (final (IconData icon, String title, String body) in tips)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, color: context.gameColors.puttingLab),
                        const HorizontalGap.medium(),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText.body(title, fontWeight: FontWeight.bold),
                              AppText.bodySmall(body),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
