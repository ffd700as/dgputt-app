import 'package:dgputt/models/leagues_enums.dart';
import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/providers/round/course_provider.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'course_tile.dart';

import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class AllCourses extends StatelessWidget {
  const AllCourses({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<CourseProvider>(
      builder: (context, provider, _) {
        final List<Course> courses = provider.courses;

        final List<String> locations = courses
            .where((c) => (c.country ?? '').isNotEmpty)
            .map((c) => c.country!)
            .toSet()
            .toList();

        locations.sort();
        locations.insert(0, 'All Countries');

        final filteredCourses = provider.filteredCourses;

        if (filteredCourses.isEmpty) {
          return AppText.body('No courses found');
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
                'Courses (${filteredCourses.length})',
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
                        value: provider.sortOption,
                        borderRadius: BorderRadius.circular(10),
                        dropdownColor: context.appColors.surface,
                        icon: const Icon(Icons.sort),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        elevation: 1,
                        style: context.appText.bodySmall.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        underline: Container(),
                        onChanged: (SortOption? newOption) {
                          if (newOption != null) {
                            provider.setSortOption(newOption);
                          }
                        },
                        items: const [
                          DropdownMenuItem(
                            value: SortOption.titleA,
                            child: Text('A-Z'),
                          ),
                          DropdownMenuItem(
                            value: SortOption.titleZ,
                            child: Text('Z-A'),
                          ),
                          DropdownMenuItem(
                            value: SortOption.location,
                            child: Text('Country'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const VerticalGap.small(),
                  Card(
                    elevation: 0.5,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: DropdownButton<String>(
                        value: provider.selectedLocation ?? 'All Countries',
                        borderRadius: BorderRadius.circular(10),
                        dropdownColor: context.appColors.surface,
                        icon: const Icon(Icons.filter_list),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        elevation: 1,
                        style: context.appText.bodySmall.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        underline: Container(),
                        onChanged: (String? newLocation) {
                          if (newLocation != null) {
                            provider.setSelectedLocation(
                              newLocation == 'All Countries'
                                  ? null
                                  : newLocation,
                            );
                          }
                        },
                        items: locations.map((location) {
                          if (location == 'All Countries') {
                            return const DropdownMenuItem<String>(
                              value: 'All Countries',
                              child: Text('All Countries'),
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
              ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredCourses.length,
                itemBuilder: (context, index) {
                  return CourseTile(course: filteredCourses[index]);
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
