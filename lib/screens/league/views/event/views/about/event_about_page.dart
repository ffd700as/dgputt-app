import 'dart:io';

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/views/about/widgets/about_section_card.dart';
import 'package:dgputt/services/league/event_about_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// About page for a league event, opened from the player menu.
class EventAboutPage extends StatelessWidget {
  const EventAboutPage({
    super.key,
    required this.event,
    required this.eventFormat,
    required this.eventType,
  });

  final LeagueEvent event;
  final EventFormat eventFormat;
  final EventType eventType;

  @override
  Widget build(BuildContext context) {
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final EventAboutContent content = const EventAboutService().build(
      event,
      standardDistances: settings.dst,
      format: eventFormat,
      type: eventType,
      use12HourClock: Platform.localeName.endsWith('US'),
    );

    return Scaffold(
      appBar: AppBar(title: AppText.heading2('About Event')),
      body: SingleChildScrollView(
        padding: context.appDimensions.paddingPage,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.heading2(content.title),
            if (content.description != null) ...[
              const VerticalGap.small(),
              AppText.bodySmall(
                content.description!,
                color: context.appColors.textMuted,
              ),
            ],
            for (final EventAboutSection section in content.sections) ...[
              const VerticalGap.medium(),
              AboutSectionCard(section: section),
            ],
            const VerticalGap.large(),
          ],
        ),
      ),
    );
  }
}
