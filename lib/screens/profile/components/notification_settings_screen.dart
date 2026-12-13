import 'package:dgputt/providers/notification_settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

/// Settings screen for managing notification preferences.
class NotificationSettings extends StatefulWidget {
  const NotificationSettings({super.key});

  @override
  State<NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<NotificationSettings> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<NotificationSettingsProvider>().loadSettings();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appColors.background,
      appBar: AppBar(title: AppText.heading1('Notifications')),
      body: Consumer<NotificationSettingsProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return Center(
              child: CircularProgressIndicator.adaptive(
                valueColor: AlwaysStoppedAnimation<Color>(
                  context.appColors.secondary,
                ),
              ),
            );
          }

          if (provider.errorMessage != null) {
            return Center(
              child: Padding(
                padding: context.appDimensions.paddingPage,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 48,
                      color: context.appColors.error,
                    ),
                    const VerticalGap.medium(),
                    AppText.body(
                      'Could not load notification settings',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          final settings = provider.settings;

          return ListView(
            padding: context.appDimensions.paddingPage,
            children: [
              // Section header
              AppText.heading2('Leagues'),
              const VerticalGap.small(),

              // New events in favorite leagues
              _NotificationToggleTile(
                icon: Icons.event,
                title: 'New events',
                description: 'When a new event is created in a favorite league',
                enabled: settings.newEventsInFavorites,
                onToggle: provider.toggleNewEventsInFavorites,
              ),

              const VerticalGap.small(),

              // New rounds in events I play
              _NotificationToggleTile(
                icon: Icons.replay,
                title: 'New rounds',
                description:
                    'When a new round starts in a flex event I\'m registered for',
                enabled: settings.newRoundsInEvents,
                onToggle: provider.toggleNewRoundsInEvents,
              ),

              const VerticalGap.small(),

              // TD messages
              _NotificationToggleTile(
                icon: Icons.campaign,
                title: 'TD messages',
                description: 'Messages from TD in events I\'m registered for',
                enabled: settings.tdMessages,
                onToggle: provider.toggleTdMessages,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Individual toggle tile for a notification setting.
class _NotificationToggleTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final bool enabled;
  final VoidCallback onToggle;

  const _NotificationToggleTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.enabled,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        child: Padding(
          padding: context.appDimensions.paddingCard,
          child: Row(
            children: [
              Icon(
                icon,
                size: 24,
                color: enabled
                    ? context.gameColors.jyly
                    : context.appColors.textMuted,
              ),
              const HorizontalGap.medium(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText.body(
                      title,
                      fontWeight: FontWeight.w600,
                      color: enabled
                          ? context.appColors.textPrimary
                          : context.appColors.textMuted,
                    ),
                    AppText.bodySmall(
                      description,
                      color: context.appColors.textMuted,
                    ),
                  ],
                ),
              ),
              const HorizontalGap.small(),
              Switch.adaptive(
                value: enabled,
                onChanged: (_) => onToggle(),
                activeTrackColor: context.appColors.secondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
