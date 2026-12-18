import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/what_now/countdown_display.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class EventStartsIn extends StatelessWidget {
  final LeagueEventProvider v;
  const EventStartsIn({super.key, required this.v});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: context.appColors.primary.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: v.days == 0 && v.hours == 0 && v.minutes == 0
          ? AppText.body(
              'The event starts shortly!',
              textAlign: TextAlign.center,
              fontWeight: FontWeight.bold,
            )
          : const CountdownDisplay(),
    );
  }
}
