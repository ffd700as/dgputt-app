import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/home_screen_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

class AboutDgputt extends StatelessWidget {
  const AboutDgputt({super.key});

  static void show(BuildContext context) {
    bottomSheetScrollcontrolled(
      context: context,
      header: 'About dgputt',
      height: 0.9,
      content: [
        AppText.body('dgputt', fontWeight: FontWeight.bold),
        const AppVersionText(),
        const VerticalGap.small(),
        AppText.body(
          'dgputt is basically a set of drills to help you improve your putting skills.\n'
          'Alongside you can follow your progress and see how you improve over time.\n'
          'You will need a basket and ideally 6 putters for a smooth experience.',
        ),
        const VerticalGap.medium(),
        AppText.body('The drills', fontWeight: FontWeight.bold),
        const VerticalGap.tiny(),
        AppText.body(
          'The circles indicate the number of putters you need for the drill.\n'
          'The clock indicates the time you need to complete the drill, although this varies.\n'
          'The description will tell you how to do the drill. This can also be found when you start a drill.',
        ),
        const VerticalGap.medium(),
        const AboutGames(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () {
        AboutDgputt.show(context);
      },
      icon: Icon(Icons.info_outline, color: context.appColors.textPrimary),
    );
  }
}

/// The app's version, e.g. 'Version 5.14.0'.
class AppVersionText extends StatefulWidget {
  const AppVersionText({super.key, this.localVersion = _pubspecVersion});

  /// The version in pubspec.yaml, given by `flutter run`. Used instead of the
  /// installed one: on iOS that is only right in builds made for release,
  /// where the release job writes it into the Xcode project.
  final String localVersion;

  static const String _pubspecVersion = kReleaseMode
      ? ''
      : String.fromEnvironment('FLUTTER_BUILD_NAME');

  @override
  State<AppVersionText> createState() => _AppVersionTextState();
}

class _AppVersionTextState extends State<AppVersionText> {
  final Future<PackageInfo> _info = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) => FutureBuilder<PackageInfo>(
    future: _info,
    builder: (context, snapshot) {
      final version = widget.localVersion.isNotEmpty
          ? widget.localVersion
          : snapshot.data?.version;
      if (version == null) return const SizedBox.shrink();
      return AppText.bodySmall(
        'Version $version',
        color: context.appColors.textMuted,
      );
    },
  );
}

class AboutGames extends StatelessWidget {
  const AboutGames({super.key});

  @override
  Widget build(BuildContext context) {
    final games = Provider.of<HomeScreenProvider>(context).games;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.6,
      child: ListView.builder(
        itemCount: games.length,
        shrinkWrap: true,
        itemBuilder: (context, index) {
          final game = games[index];
          final gameColor = context.gameColors.colorForKey(game.dbString);
          final spacing = context.appSpacing;
          final radius = BorderRadius.circular(
            context.appDimensions.radiusCard,
          );
          return Card(
            color: context.appColors.surface,
            shape: RoundedRectangleBorder(borderRadius: radius),
            child: ExpansionTile(
              tilePadding: EdgeInsets.symmetric(
                horizontal: spacing.verticalMd,
                vertical: spacing.verticalSm,
              ),
              iconColor: gameColor,
              collapsedIconColor: gameColor,
              title: AppText.body(
                game.title,
                color: gameColor,
                fontWeight: FontWeight.bold,
              ),
              subtitle: Row(
                children: [
                  ...List.generate(
                    int.parse(game.putters),
                    (index) => Icon(
                      Icons.circle,
                      size: 12,
                      color: context.appColors.textMuted,
                    ),
                  ),
                  const HorizontalGap.small(),
                  ...List.generate(
                    game.time,
                    (index) => Icon(
                      Icons.schedule,
                      size: 12,
                      color: context.appColors.textMuted,
                    ),
                  ),
                ],
              ),
              children: [
                ListView.builder(
                  itemCount: game.description.length,
                  shrinkWrap: true,
                  itemBuilder: (context, i) {
                    return Padding(
                      padding: EdgeInsets.only(bottom: spacing.verticalSm),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: spacing.verticalMd,
                            height: spacing.verticalMd,
                            alignment: Alignment.center,
                            margin: EdgeInsets.only(right: spacing.verticalSm),
                            decoration: BoxDecoration(
                              color: context.appColors.secondary,
                              shape: BoxShape.circle,
                            ),
                            child: AppText.bodySmall(
                              '${i + 1}',
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Flexible(
                            child: AppText.body(
                              game.description[i],
                              color: context.appColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
