import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/leagues_enums.dart';
import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/screens/league/views/leagues/components/league_row.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

/// Every league that is not currently running.
///
/// The leagues with something on in the next weeks are lifted out above this
/// by [ActiveLeagues], so this list is the long tail: leagues between
/// seasons, leagues that never got going, and leagues whose cached event was
/// never written. Its own sort and country dropdowns still apply.
class AllLeagues extends StatelessWidget {
  const AllLeagues({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<LeaguesProvider>(
      builder: (context, value, _) {
        final List<LeagueInstance> leagues = value.leagues;

        // Extract unique locations
        final List<String> locations = leagues
            .where(
              (league) =>
                  league.location != null && league.location!.isNotEmpty,
            )
            .map((league) => league.location!)
            .toSet()
            .toList();

        // Sort locations alphabetically
        locations.sort();

        // Add 'All Locations' option
        locations.insert(0, 'All Countries');

        // Filter by search term and selected location, minus whatever is
        // already shown under Active Leagues.
        List<LeagueInstance> filteredLeagues = value.dormantLeagues;

        if (filteredLeagues.isEmpty) {
          return AppText.body('No other leagues found');
        }
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          decoration: BoxDecoration(
            color: context.appColors.surface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.body(
                'Other Leagues (${filteredLeagues.length})',
                fontWeight: FontWeight.bold,
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Card(
                    elevation: 0.5,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: DropdownButton<SortOption>(
                        value: value.sortOption,
                        borderRadius: BorderRadius.circular(10),
                        dropdownColor: context.appColors.surface,
                        icon: const Icon(Icons.sort),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 0,
                        ),
                        elevation: 1,
                        style: context.appText.bodySmall.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        underline: Container(),
                        onChanged: (SortOption? newOption) {
                          if (newOption != null) {
                            value.setSortOption(newOption);
                          }
                        },
                        items: SortOption.values.map((SortOption option) {
                          switch (option) {
                            case SortOption.titleA:
                              return DropdownMenuItem<SortOption>(
                                value: option,
                                child: AppText.body('A-Z', context: context),
                              );
                            case SortOption.titleZ:
                              return DropdownMenuItem<SortOption>(
                                value: option,
                                child: AppText.body('Z-A', context: context),
                              );
                            case SortOption.location:
                              return DropdownMenuItem<SortOption>(
                                value: option,
                                child: AppText.body(
                                  'Country',
                                  context: context,
                                ),
                              );
                            case SortOption.creationOldest:
                              return DropdownMenuItem<SortOption>(
                                value: option,
                                child: AppText.body(
                                  'Oldest first',
                                  context: context,
                                ),
                              );
                            case SortOption.creationNewest:
                              return DropdownMenuItem<SortOption>(
                                value: option,
                                child: AppText.body(
                                  'Newest first',
                                  context: context,
                                ),
                              );
                          }
                        }).toList(),
                      ),
                    ),
                  ),
                  const VerticalGap.small(),
                  Card(
                    elevation: 0.5,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: DropdownButton<String>(
                        value: value.selectedLocation ?? 'All Countries',
                        borderRadius: BorderRadius.circular(10),
                        dropdownColor: context.appColors.surface,
                        icon: const Icon(Icons.filter_list),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 0,
                        ),
                        elevation: 1,
                        style: context.appText.bodySmall.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        underline: Container(),
                        onChanged: (String? newLocation) {
                          if (newLocation != null) {
                            value.setSelectedLocation(
                              newLocation == 'All Countries'
                                  ? null
                                  : newLocation,
                            );
                          }
                        },
                        items: locations.map((String location) {
                          if (location == 'All Countries') {
                            return DropdownMenuItem<String>(
                              value: location,
                              child: AppText.body(
                                'All Countries',
                                context: context,
                              ),
                            );
                          }
                          return DropdownMenuItem<String>(
                            value: location,
                            child: Row(
                              children: [
                                Text(getCountryFlag(location)),
                                const HorizontalGap.small(),
                                Text(location),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
              const VerticalGap.tiny(),
              // Use shrinkWrap and no scrolling here, to avoid nested scroll.
              ListView.separated(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredLeagues.length,
                separatorBuilder: (_, _) => const VerticalGap.small(),
                itemBuilder: (context, index) {
                  return LeagueRow(league: filteredLeagues[index]);
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
