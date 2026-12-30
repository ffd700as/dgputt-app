import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/more/components/more_tile.dart';
import 'package:dgputt/screens/profile/views/favourite_putter_screen.dart';
import 'package:dgputt/screens/profile/components/notification_settings_screen.dart';
import 'package:dgputt/screens/profile/components/tag_settings.dart.dart';
import 'package:dgputt/utils/string_extensions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class Settings extends StatefulWidget {
  const Settings({super.key});

  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
  late SettingsProvider settingsProvider;

  @override
  void didChangeDependencies() {
    settingsProvider = Provider.of<SettingsProvider>(context);
    super.didChangeDependencies();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: AppText.heading1('Settings')),
      body: ListView(
        children: [
          SetUnitsTile(settingsProvider: settingsProvider),
          SetVibrationTile(settingsProvider: settingsProvider),
          ThemeModeTile(settingsProvider: settingsProvider),
          Consumer<ProfileProvider>(
            builder: (context, profile, _) => MoreTile(
              leading: Icon(
                Icons.favorite,
                color: context.appColors.onSecondary,
                size: 20,
              ),
              color: context.gameColors.jyly,
              title: 'Favourite putter',
              subtitle:
                  profile.favouritePutter?.name ?? 'Shown on your profile',
              press: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => FavouritePutterScreen(
                    selectedId: profile.favouritePutter?.id,
                    onPick: profile.saveFavouritePutter,
                  ),
                ),
              ),
              trailing: Icons.adaptive.arrow_forward,
            ),
          ),
          MoreTile(
            leading: Icon(
              Icons.local_offer,
              color: context.appColors.onSecondary,
              size: 20,
            ),
            color: context.gameColors.jyly,
            title: 'Tags',
            press: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TagSettings()),
            ),
            trailing: Icons.adaptive.arrow_forward,
          ),
          MoreTile(
            leading: Icon(
              Icons.notifications,
              color: context.appColors.onSecondary,
              size: 20,
            ),
            color: context.gameColors.jyly,
            title: 'Notifications',
            press: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationSettings()),
            ),
            trailing: Icons.adaptive.arrow_forward,
          ),
        ],
      ),
    );
  }
}

class SetUnitsTile extends StatelessWidget {
  const SetUnitsTile({super.key, this.settingsProvider});

  final dynamic settingsProvider;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Container(
          height: 30,
          width: 30,
          decoration: BoxDecoration(
            color: context.gameColors.jyly,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Icon(
            Icons.ad_units,
            color: context.appColors.onSecondary,
            size: 20,
          ),
        ),
        title: AppText.body('Set units', context: context),
        trailing: DropdownButton<String>(
          borderRadius: BorderRadius.circular(8),
          value: settingsProvider.units,
          onChanged: (String? value) {
            settingsProvider.setUnits(value);
          },
          items: <String>['Feet', 'Meter'].map<DropdownMenuItem<String>>((
            String value,
          ) {
            return DropdownMenuItem<String>(
              value: value,
              child: AppText.body(value),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class SetVibrationTile extends StatelessWidget {
  const SetVibrationTile({super.key, this.settingsProvider});

  final dynamic settingsProvider;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Container(
          height: 30,
          width: 30,
          decoration: BoxDecoration(
            color: context.gameColors.jyly,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Icon(
            Icons.vibration,
            color: context.appColors.onSecondary,
            size: 20,
          ),
        ),
        title: AppText.body('Score Button vibration', context: context),
        trailing: DropdownButton<String>(
          borderRadius: BorderRadius.circular(8),
          value: settingsProvider.vibrate,
          onChanged: (String? value) async {
            if (value == 'light') {
              await HapticFeedback.heavyImpact();
            } else if (value == 'heavy') {
              await HapticFeedback.vibrate();
            }
            settingsProvider.changeVibration(value);
          },
          items: <String>['none', 'light', 'heavy']
              .map<DropdownMenuItem<String>>((String value) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: AppText.body(value.capitalizeFirst),
                );
              })
              .toList(),
        ),
      ),
    );
  }
}

class ThemeModeTile extends StatelessWidget {
  const ThemeModeTile({super.key, this.settingsProvider});

  final dynamic settingsProvider;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = settingsProvider.themeMode == ThemeMode.dark;

    return Card(
      child: SwitchListTile.adaptive(
        activeTrackColor: colors.secondary,
        title: AppText.body('Dark mode', context: context),
        subtitle: AppText.bodySmall(
          'Override system appearance',
          context: context,
          color: colors.textMuted,
        ),
        value: isDark,
        onChanged: (value) {
          settingsProvider.setThemeMode(
            value ? ThemeMode.dark : ThemeMode.light,
          );
        },
        secondary: Icon(
          isDark ? Icons.dark_mode : Icons.light_mode,
          color: colors.secondary,
        ),
      ),
    );
  }
}
