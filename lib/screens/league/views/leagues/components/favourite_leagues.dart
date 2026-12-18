import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/section_header.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/screens/league/views/leagues/components/league_row.dart';
import 'package:dgputt/screens/league/views/leagues/find_league_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:implicitly_animated_reorderable_list_2/implicitly_animated_reorderable_list_2.dart';
import 'package:implicitly_animated_reorderable_list_2/transitions.dart';
import 'package:provider/provider.dart';

/// The leagues the user follows, shown above the general listing.
class FavouriteLeagues extends StatelessWidget {
  const FavouriteLeagues({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<LeaguesProvider>(
      builder: (context, provider, _) {
        final double spacing = context.appSpacing.verticalSm;
        final List<String> favouriteLeagueIds = provider.favouriteLeagueIds;
        final String searchTerm = provider.searchTerm.toLowerCase();

        final List<LeagueInstance> allLeagues = provider.leagues;

        final List<LeagueInstance> favourites =
            allLeagues.where((league) {
              final bool isFavourite = favouriteLeagueIds.contains(league.id);
              final bool matchesSearch = (league.title ?? '')
                  .toLowerCase()
                  .contains(searchTerm);
              return isFavourite && matchesSearch;
            }).toList()..sort(
              (a, b) => (a.title ?? '').toLowerCase().compareTo(
                (b.title ?? '').toLowerCase(),
              ),
            );

        if (searchTerm != '' && favourites.isEmpty) {
          return const SizedBox.shrink();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(title: 'Leagues', icon: Icons.star),
            const VerticalGap.small(),
            if (favourites.isEmpty) ...[
              AppText.bodySmall(
                'Star a league to quickly access it here.',
                color: context.appColors.textMuted,
              ),
              AppButton.text(
                label: 'Browse leagues',
                size: AppButtonSize.compact,
                icon: Icons.search,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const FindLeagueScreen()),
                ),
              ),
            ] else
              ImplicitlyAnimatedList<LeagueInstance>(
                items: favourites,
                areItemsTheSame: (oldItem, newItem) => oldItem.id == newItem.id,
                insertDuration: const Duration(milliseconds: 600),
                removeDuration: const Duration(milliseconds: 600),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemBuilder: (context, animation, league, index) {
                  return SizeFadeTransition(
                    animation: animation,
                    curve: Curves.easeInOut,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: spacing),
                      child: LeagueRow(
                        league: league,
                        style: LeagueRowStyle.followed,
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
