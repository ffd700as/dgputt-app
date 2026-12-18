import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/providers/round/course_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:implicitly_animated_reorderable_list_2/implicitly_animated_reorderable_list_2.dart';
import 'package:implicitly_animated_reorderable_list_2/transitions.dart';
import 'package:provider/provider.dart';

import 'course_tile.dart';

import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class FavouriteCourses extends StatelessWidget {
  const FavouriteCourses({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<CourseProvider>(
      builder: (context, provider, _) {
        final favourites = provider.favouriteCourseIds
            .map(
              (id) => provider.courses.firstWhere(
                (c) => c.id == id,
                orElse: () => Course(
                  id: '',
                  name: '',
                  nameLc: '',
                  creator: '',
                  createdAt: DateTime.now(),
                ),
              ),
            )
            .where((c) => c.id.isNotEmpty)
            .toList();

        if (favourites.isEmpty) {
          return Container();
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          decoration: BoxDecoration(
            color: context.appColors.primary.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.body(
                'Your Starred Courses (${favourites.length})',
                fontWeight: FontWeight.bold,
              ),
              const VerticalGap.tiny(),
              ImplicitlyAnimatedList<Course>(
                items: favourites,
                areItemsTheSame: (oldItem, newItem) => oldItem.id == newItem.id,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemBuilder: (context, animation, course, index) {
                  return SizeFadeTransition(
                    animation: animation,
                    curve: Curves.easeInOut,
                    child: CourseTile(
                      course: course,
                      showFavouriteToggle: true,
                      showLayoutInfo: true,
                      dense: true,
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
