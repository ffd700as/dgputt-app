import 'dart:async';

import 'package:dgputt/components/database_reconnector.dart';
import 'package:dgputt/components/app_version/app_version_gate.dart';
import 'package:dgputt/components/keyboard_dismiss_scope.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/custom_games_provider.dart';
import 'package:dgputt/providers/practice_home_provider.dart';
import 'package:dgputt/providers/home_screen_provider.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/notification_settings_provider.dart';
import 'package:dgputt/providers/pdga_provider.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/round/course_provider.dart';
import 'package:dgputt/providers/round/course_layout_provider.dart';
import 'package:dgputt/providers/round/round_provider.dart';
import 'package:dgputt/providers/round/round_type_provider.dart';
import 'package:dgputt/providers/watch_connectivity_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/providers/new_users_provider.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/providers/progress_games_provider.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/providers/single_events_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/providers/tag_provider.dart';
import 'package:dgputt/providers/aim_point_provider.dart';
import 'package:dgputt/providers/user_flow_provider.dart';

import 'package:quick_actions/quick_actions.dart';

import 'package:dgputt/theme/theme.dart';
import 'package:dgputt/root.dart';
import 'package:dgputt/utils/navigator_key.dart';
import 'package:provider/provider.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

import 'services/auth/auth_service.dart';

import 'screens/putt/games/fifty.dart';
import 'screens/putt/games/jyly.dart';
import 'screens/putt/games/stormputt.dart';
import 'screens/putt/games/twenty.dart';

import 'package:dgputt/screens/profile/views/my_stats.dart';
import 'package:dgputt/screens/progress/progress_root.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class DGPutt extends StatefulWidget {
  const DGPutt({super.key});

  @override
  DGPuttState createState() => DGPuttState();
}

class DGPuttState extends State<DGPutt> {
  final quickActions = const QuickActions();

  @override
  void initState() {
    super.initState();
    initializeQuickActions();
    setupFirebaseCrashlytics();
  }

  void initializeQuickActions() {
    quickActions.setShortcutItems([
      const ShortcutItem(
        type: 'mystats',
        localizedTitle: 'My Stats',
        icon: 'person.png',
      ),
      const ShortcutItem(
        type: 'progress',
        localizedTitle: 'Progress',
        icon: 'bars.png',
      ),
      const ShortcutItem(
        type: 'twenty',
        localizedTitle: 'Twenty',
        icon: 'play.png',
      ),
      const ShortcutItem(
        type: 'jyly',
        localizedTitle: 'JYLY',
        icon: 'play.png',
      ),
    ]);
    quickActions.initialize((type) {
      final nav = navigatorKey.currentState;
      if (nav == null) return;
      if (type == 'mystats') {
        nav.push(MaterialPageRoute(builder: (_) => const MyStats()));
      } else if (type == 'progress') {
        nav.push(MaterialPageRoute(builder: (_) => const ProgressRoot()));
      } else if (type == 'stormputt') {
        nav.push(MaterialPageRoute(builder: (_) => const Stormputt()));
      } else if (type == 'twenty') {
        nav.push(MaterialPageRoute(builder: (_) => const Twenty()));
      } else if (type == 'fifty') {
        nav.push(MaterialPageRoute(builder: (_) => const Fifty()));
      } else if (type == 'jyly') {
        nav.push(MaterialPageRoute(builder: (_) => const Jyly()));
      }
    });
  }

  void setupFirebaseCrashlytics() {
    runZonedGuarded<Future<void>>(
      () async {
        FlutterError.onError =
            FirebaseCrashlytics.instance.recordFlutterFatalError;
      },
      (error, stack) => FirebaseCrashlytics.instance.recordError(error, stack),
    );
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    final view = View.of(context);
    final lightTheme = buildAppTheme(Brightness.light, view);
    final darkTheme = buildAppTheme(Brightness.dark, view);

    return MultiProvider(
      providers: [
        Provider<AuthService>(
          create: (_) => AuthService(FirebaseAuth.instance),
        ),
        ChangeNotifierProvider<RevenueCatProvider>(
          create: (_) => RevenueCatProvider(),
        ),
        ChangeNotifierProvider<SettingsProvider>(
          create: (BuildContext context) => SettingsProvider(),
        ),
        ChangeNotifierProvider<AimPointProvider>(
          create: (BuildContext context) => AimPointProvider(),
        ),
        ChangeNotifierProvider<TagProvider>(
          create: (BuildContext context) => TagProvider(),
        ),
        ChangeNotifierProvider<ProgressProvider>(
          create: (BuildContext context) => ProgressProvider(),
        ),
        ChangeNotifierProvider<ProgressGamesProvider>(
          create: (BuildContext context) => ProgressGamesProvider(
            initialGame:
                Provider.of<ProgressProvider>(
                  context,
                  listen: false,
                ).gamesDefaultGame ??
                'stormputt',
          ),
        ),
        ChangeNotifierProvider<UserFlowProvider>(
          create: (BuildContext context) => UserFlowProvider(),
        ),
        ChangeNotifierProvider<NewUsersProvider>(
          create: (BuildContext context) => NewUsersProvider(),
        ),

        //** LEAGUE PROVIDERS **//
        ChangeNotifierProvider<LeaguesProvider>(
          create: (BuildContext context) => LeaguesProvider(),
        ),
        ChangeNotifierProvider<SingleEventsProvider>(
          create: (BuildContext context) => SingleEventsProvider(),
        ),
        ChangeNotifierProvider<ActiveLeagueProvider>(
          create: (BuildContext context) => ActiveLeagueProvider(),
        ),
        ChangeNotifierProvider<LeagueEventProvider>(
          create: (BuildContext context) => LeagueEventProvider(),
        ),
        ChangeNotifierProvider<NotificationSettingsProvider>(
          create: (BuildContext context) => NotificationSettingsProvider(),
        ),
        //** END LEAGUE PROVIDERS **//

        //** ROUND PROVIDERS **//
        ChangeNotifierProvider<CourseProvider>(
          create: (BuildContext context) => CourseProvider(),
        ),
        ChangeNotifierProvider<CourseLayoutProvider>(
          create: (BuildContext context) => CourseLayoutProvider(),
        ),
        ChangeNotifierProvider<RoundTypeProvider>(
          create: (BuildContext context) => RoundTypeProvider(),
        ),
        ChangeNotifierProvider<RoundProvider>(
          create: (BuildContext context) => RoundProvider(),
        ),

        //** END ROUND PROVIDERS **//
        ChangeNotifierProvider<PdgaProvider>(
          create: (BuildContext context) => PdgaProvider(),
        ),
        ChangeNotifierProvider<ProfileProvider>(
          create: (BuildContext context) => ProfileProvider(),
        ),
        ChangeNotifierProvider<PuttingLabProvider>(
          create: (BuildContext context) => PuttingLabProvider(),
        ),
        ChangeNotifierProvider<HomeScreenProvider>(
          create: (BuildContext context) => HomeScreenProvider(),
        ),
        ChangeNotifierProvider<CustomGamesProvider>(
          create: (BuildContext context) => CustomGamesProvider(),
        ),
        ChangeNotifierProvider<PracticeHomeProvider>(
          create: (BuildContext context) => PracticeHomeProvider(),
        ),
        ChangeNotifierProvider<WatchConnectivityProvider>(
          create: (_) => WatchConnectivityProvider()..initialize(),
        ),
        StreamProvider(
          initialData: const [],
          create: (context) => context.read<AuthService>().authStateChanges,
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          final platformBrightness = MediaQuery.platformBrightnessOf(context);
          late final Brightness effectiveBrightness;
          switch (settings.themeMode) {
            case ThemeMode.light:
              effectiveBrightness = Brightness.light;
              break;
            case ThemeMode.dark:
              effectiveBrightness = Brightness.dark;
              break;
            case ThemeMode.system:
              effectiveBrightness = platformBrightness;
          }

          // On Android 15+ (SDK 35), edge-to-edge is enforced and color
          // properties are ignored. Only icon brightness is respected.
          // Transparent colors are set for backward compatibility with older Android versions.
          SystemChrome.setSystemUIOverlayStyle(
            SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: effectiveBrightness == Brightness.dark
                  ? Brightness.light
                  : Brightness.dark,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarContrastEnforced: false,
              systemNavigationBarIconBrightness:
                  effectiveBrightness == Brightness.dark
                  ? Brightness.light
                  : Brightness.dark,
            ),
          );
          return MaterialApp(
            navigatorKey: navigatorKey,
            debugShowCheckedModeBanner: false,
            title: 'dgputt',
            color: lightTheme.appColors.primary,
            theme: lightTheme,
            darkTheme: darkTheme,
            themeMode: settings.themeMode,
            home: const Root(),
            builder: (BuildContext context, Widget? child) =>
                DatabaseReconnector(
                  child: KeyboardDismissScope(
                    child: AppVersionGate(
                      child: child ?? const SizedBox.shrink(),
                    ),
                  ),
                ),
          );
        },
      ),
    );
  }
}
