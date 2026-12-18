import 'package:dgputt/components/games/summary/summary_section.dart';
import 'package:dgputt/components/progress/badge_tile.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:dgputt/services/data/badge_service.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Every badge the player holds or can still earn.
///
/// Two ladders, kept apart because they answer different questions: the career
/// badge is one long climb on every putt ever taken, and the game badges are a
/// row of shorter ones on rounds played. Mixing them into a single grid would
/// suggest they trade against each other, which they do not.
class Badges extends StatefulWidget {
  const Badges({super.key});

  @override
  State<Badges> createState() => _BadgesState();
}

/// The stats snapshot every badge is read from, plus the flag a shared badge
/// card wears.
class _BadgeData {
  const _BadgeData({this.stats, this.flag});

  final Map? stats;
  final String? flag;
}

class _BadgesState extends State<Badges> {
  /// Fetched once here rather than taken from [ProfileProvider], which keeps
  /// only the totals and not the per-game nodes the game badges need.
  late final Future<_BadgeData> _data = _fetch();

  Future<_BadgeData> _fetch() async {
    // Read the provider before the first await, as the game sessions do: it
    // keeps the context out of the async gap. The flag is resolved up front
    // for the same reason they do it - a card built the instant the share icon
    // is tapped would otherwise miss a country still being fetched.
    final profileCountry = context.read<ProfileProvider>().country;
    final event = await DbService().fetchTotalUserData();
    final country = (profileCountry != null && profileCountry.isNotEmpty)
        ? profileCountry
        : await DbService().fetchUserCountry();
    final value = event.snapshot.value;
    return _BadgeData(
      stats: value is Map ? value : null,
      flag: getCountryFlag(country ?? ''),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dimensions = context.appDimensions;

    return Scaffold(
      appBar: AppBar(title: AppText.heading2('Badges')),
      body: FutureBuilder<_BadgeData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator.adaptive());
          }

          const service = BadgeService();
          final data = snapshot.data;
          final career = service.career(data?.stats);
          final games = service.games(data?.stats);
          final flag = data?.flag;

          return SingleChildScrollView(
            // No top inset: the app bar already ends the page's top edge, and
            // a second gap under it reads as a dropped first section.
            padding: dimensions.paddingPage.copyWith(top: 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText.body('Every putt counts toward something.'),
                const VerticalGap.large(),
                SummarySection(
                  title: 'Career',
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: context.appSpacing.verticalSm,
                      ),
                      child: BadgeTile(badge: career, flag: flag, size: 128),
                    ),
                  ),
                ),
                const VerticalGap.large(),
                SummarySection(
                  title: 'Games',
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: context.appSpacing.verticalSm,
                    ),
                    child: BadgeGrid(badges: games, flag: flag),
                  ),
                ),
                const VerticalGap.large(),
              ],
            ),
          );
        },
      ),
    );
  }
}
