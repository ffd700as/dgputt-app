import 'package:dgputt/components/game_listtile.dart';
import 'package:dgputt/components/watch_feature_dialog.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/environment.dart';
import 'package:dgputt/models/entitlement.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/providers/environment_provider.dart';
import 'package:dgputt/providers/home_screen_provider.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/providers/tag_provider.dart';
import 'package:dgputt/screens/admin/admin.dart';
import 'package:dgputt/screens/profile/profile.dart';
import 'package:dgputt/screens/profile/views/settings.dart';
import 'package:dgputt/screens/measure/measure_screen.dart';
import 'package:dgputt/screens/putt/components/about_dgputt.dart';
import 'package:dgputt/screens/putt/components/admin_entrance.dart';
import 'package:dgputt/screens/putt_check/putt_check_screen.dart';
import 'package:dgputt/services/measure_ar_support.dart';
import 'package:dgputt/providers/watch_connectivity_provider.dart';
import 'package:dgputt/utils/check_connection.dart';
import 'package:dgputt/utils/wakelock.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class PuttView extends StatefulWidget {
  const PuttView({super.key});

  @override
  State<PuttView> createState() => _PuttViewState();
}

class _PuttViewState extends State<PuttView> {
  @override
  void initState() {
    checkConnection(context);
    initWakelock();
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showWatchFeatureDialogIfNeeded(context);
    });
  }

  /// Keep the watch app in sync with login/entitlement state and distance
  /// lists, so rounds can be started from the watch with the same access
  /// rules as in the app. No-ops when nothing changed.
  void _syncWatchUserState(BuildContext context, bool fullAccess) {
    // Listening: a unit or tag change rebuilds this view and re-syncs the
    // resolved distance labels and tag list to the watch.
    final settings = Provider.of<SettingsProvider>(context);
    final tagProvider = Provider.of<TagProvider>(context);
    context.read<WatchConnectivityProvider>().syncUserState(
      loggedIn: FirebaseAuth.instance.currentUser != null,
      fullAccess: fullAccess,
      dstNormal: settings.dstNormal,
      dstLong: settings.dstLong,
      dstFull: settings.dst,
      tags: tagProvider.selectedTags
          .map((tag) => {'title': tag.title, 'category': tag.category})
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entitlement = Provider.of<RevenueCatProvider>(context).entitlement;
    final isDev =
        Provider.of<EnvironmentProvider>(context).currentEnv == Environment.dev;
    final games = Provider.of<HomeScreenProvider>(context).games;
    final bool fullAccess = entitlement == Entitlement.fullAccess || isDev;
    _syncWatchUserState(context, fullAccess);
    final spacing = context.appSpacing;
    final padding = context.appDimensions.paddingPage;
    return Scaffold(
      appBar: PuttAppBar(isDev: isDev),
      body: Padding(
        padding: padding,
        child: GridView.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: spacing.verticalSm,
            mainAxisSpacing: spacing.verticalSm,
            childAspectRatio: 2.2,
          ),
          shrinkWrap: true,
          itemCount: games.length,
          itemBuilder: (context, index) {
            Game game = games[index];
            return GameListTile(
              games: games,
              index: index,
              press: () async {
                await Future.delayed(const Duration(milliseconds: 200));
                if (!context.mounted) return;
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => game.game),
                );
                await FirebaseAnalytics.instance.logScreenView(
                  screenClass: 'Game',
                  screenName: game.title,
                );
              },
              locked: fullAccess
                  ? false
                  : !games[index].free, // FIX før ny versjon
            );
          },
        ),
      ),
    );
  }
}

class PuttAppBar extends StatelessWidget implements PreferredSizeWidget {
  final bool isDev;
  const PuttAppBar({super.key, required this.isDev});

  @override
  Size get preferredSize => const Size.fromHeight(92);

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final radius = context.appDimensions.radiusCard;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final showAdmin = AdminEntrance.hasAccess(uid);

    return AppBar(
      backgroundColor: colors.background,
      elevation: 0,
      titleSpacing: spacing.verticalSm,
      title: Row(
        children: [
          _LogoBadge(padding: spacing.verticalXs),
          if (isDev)
            Container(
              decoration: BoxDecoration(
                color: colors.secondary,
                borderRadius: BorderRadius.circular(radius),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: spacing.verticalSm,
                vertical: spacing.verticalXs,
              ),
              margin: EdgeInsets.only(left: spacing.verticalSm),
              child: AppText.bodySmall(
                'dev',
                context: context,
                fontWeight: FontWeight.bold,
                color: colors.onSecondary,
              ),
            ),
          const _MeasureButton(),
        ],
      ),
      actions: [
        const _ProfileButton(),
        SizedBox(width: spacing.verticalSm),
        _MenuButton(showAdmin: showAdmin),
      ],
    );
  }
}

class _LogoBadge extends StatelessWidget {
  final double padding;
  const _LogoBadge({required this.padding});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      height: 60,
      width: 60,
      alignment: Alignment.center,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(color: colors.primary, shape: BoxShape.circle),
      child: const CircleAvatar(
        radius: 40,
        backgroundImage: AssetImage('assets/images/dgp_logo.png'),
      ),
    );
  }
}

/// Entry point for the AR Measure tool. Only rendered on devices with AR
/// world-tracking support (ARKit on iOS, ARCore on Android) - hidden
/// entirely everywhere else.
///
/// Icon-only (with a tooltip for its accessible name): the header already
/// carries the logo, an optional dev badge, and the Profile + menu actions,
/// so a labelled button would overflow the title row on small iPhones or
/// under large text scaling. The DS has no icon-only button component, so
/// this uses an [IconButton] tinted with the same `textPrimary` token as the
/// adjacent menu icon for visual consistency.
class _MeasureButton extends StatelessWidget {
  const _MeasureButton();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: MeasureArSupport.isSupported(),
      builder: (context, snapshot) {
        if (snapshot.data != true) return const SizedBox.shrink();
        return IconButton(
          icon: const Icon(Icons.straighten),
          color: context.appColors.textPrimary,
          tooltip: 'Measure',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const MeasureScreen()),
          ),
        );
      },
    );
  }
}

class _ProfileButton extends StatelessWidget {
  const _ProfileButton();

  @override
  Widget build(BuildContext context) {
    return AppButton.text(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const Profile()),
      ),
      icon: Icons.person,
      label: 'Profile',
    );
  }
}

enum _MenuAction { settings, about, puttCheck, admin }

class _MenuButton extends StatelessWidget {
  final bool showAdmin;
  const _MenuButton({required this.showAdmin});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final entries = <PopupMenuEntry<_MenuAction>>[
      const PopupMenuItem(
        value: _MenuAction.settings,
        child: _MenuRow(icon: Icons.settings, label: 'Settings'),
      ),
      const PopupMenuItem(
        value: _MenuAction.about,
        child: _MenuRow(icon: Icons.info_outline, label: 'About dgputt'),
      ),
    ];
    if (showAdmin) {
      // Only for us until TechDisc has agreed to commercial use of its API.
      entries.add(
        const PopupMenuItem(
          value: _MenuAction.puttCheck,
          child: _MenuRow(icon: Icons.sensors, label: 'Putt check'),
        ),
      );
      entries.add(
        const PopupMenuItem(
          value: _MenuAction.admin,
          child: _MenuRow(icon: Icons.admin_panel_settings, label: 'Admin'),
        ),
      );
    }

    return PopupMenuButton<_MenuAction>(
      icon: Icon(Icons.menu, color: colors.textPrimary),
      itemBuilder: (context) => entries,
      onSelected: (action) {
        switch (action) {
          case _MenuAction.settings:
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const Settings()),
            );
            break;
          case _MenuAction.about:
            AboutDgputt.show(context);
            break;
          case _MenuAction.puttCheck:
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PuttCheckScreen()),
            );
            break;
          case _MenuAction.admin:
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const Admin()),
            );
            break;
        }
      },
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MenuRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        Icon(icon, color: colors.textPrimary),
        const SizedBox(width: 12),
        AppText.bodySmall(label, context: context),
      ],
    );
  }
}
