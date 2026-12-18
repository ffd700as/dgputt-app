import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';

class CountdownDisplay extends StatelessWidget {
  const CountdownDisplay({super.key});
  @override
  Widget build(BuildContext context) {
    LeagueEventProvider v = Provider.of<LeagueEventProvider>(context);
    int days = v.days;
    int hours = v.hours;
    int minutes = v.minutes;
    return Column(
      children: [
        AppText.body('The event starts in:', fontWeight: FontWeight.bold),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            days == 0
                ? Container()
                : Row(
                    children: [
                      TimeColumn(
                        value: '$days',
                        unit: days == 1 ? 'day' : 'days',
                      ),
                      const VerticalDivider(width: 48),
                    ],
                  ),
            days == 0 && hours == 0
                ? Container()
                : Row(
                    children: [
                      TimeColumn(
                        value: '$hours',
                        unit: hours == 1 ? 'hour' : 'hours',
                      ),
                      const VerticalDivider(width: 48),
                    ],
                  ),
            TimeColumn(
              value: '${minutes + 1}',
              unit: minutes == 1 ? 'minute' : 'minutes',
            ),
          ],
        ),
      ],
    );
  }
}

class TimeColumn extends StatelessWidget {
  final String unit;
  final String value;

  const TimeColumn({super.key, required this.unit, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(children: [AppText.heading1(value), AppText.bodySmall(unit)]);
  }
}
