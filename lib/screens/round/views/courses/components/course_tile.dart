import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/providers/round/course_provider.dart';
import 'package:dgputt/providers/round/course_layout_provider.dart';
import 'package:dgputt/screens/round/views/courses/course.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class CourseTile extends StatelessWidget {
  final Course course;
  final void Function()? onTap;
  final bool showFavouriteToggle;
  final bool showLayoutInfo;
  final bool dense;

  const CourseTile({
    super.key,
    required this.course,
    this.onTap,
    this.showFavouriteToggle = true,
    this.showLayoutInfo = true,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CourseProvider>();
    final layoutProv = context.watch<CourseLayoutProvider>();
    final isStarred = provider.favouriteCourseIds.contains(course.id);
    final layouts = layoutProv.layoutsByCourse[course.id];
    if (showLayoutInfo && layouts == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        layoutProv.fetchLayouts(course.id);
      });
    }

    return Card(
      margin: dense ? const EdgeInsets.symmetric(vertical: 2) : null,
      child: ListTile(
        dense: dense,
        visualDensity: dense
            ? const VisualDensity(horizontal: 0, vertical: -2)
            : null,
        onTap:
            onTap ??
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => CourseView(course: course)),
            ),
        leading: CircleAvatar(
          radius: 20,
          backgroundColor: context.appColors.background,
          child: (course.country ?? '').isNotEmpty
              ? AppText.heading2(getCountryFlag(course.country!))
              : AppText.body(
                  course.name.characters.first.toUpperCase(),
                  fontWeight: FontWeight.bold,
                ),
        ),
        title: AppText.body(course.name),
        subtitle: showLayoutInfo && layouts != null
            ? AppText.bodySmall(
                '${layouts.length} layout${layouts.length > 1 ? 's' : ''}',
              )
            : null,
        trailing: showFavouriteToggle
            ? IconButton(
                icon: Icon(isStarred ? Icons.star : Icons.star_border),
                color: isStarred
                    ? context.appColors.primary
                    : context.appColors.textPrimary,
                onPressed: () {
                  if (isStarred) {
                    provider.removeFavouriteCourse(course.id);
                  } else {
                    provider.addFavouriteCourse(course.id);
                    context.read<CourseLayoutProvider>().fetchLayouts(
                      course.id,
                    );
                  }
                },
              )
            : null,
      ),
    );
  }
}
