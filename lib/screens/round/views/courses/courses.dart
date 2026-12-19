import 'package:dgputt/components/center_loading.dart';
import 'package:dgputt/providers/round/course_provider.dart';
import 'package:dgputt/providers/round/course_layout_provider.dart';
import 'package:dgputt/screens/round/views/courses/components/create_course.dart';
import 'package:dgputt/screens/round/views/courses/components/favourite_courses.dart';
import 'package:dgputt/screens/round/views/courses/components/course_tile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'dart:async';

import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class CoursesView extends StatefulWidget {
  const CoursesView({super.key});

  @override
  State<CoursesView> createState() => _CoursesViewState();
}

class _CoursesViewState extends State<CoursesView> {
  late TextEditingController _searchController;
  final FocusNode _searchFocusNode = FocusNode();
  String _searchWord = '';
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    final courseProvider = context.read<CourseProvider>();
    _searchController = TextEditingController();
    _searchController.addListener(() {
      if (_debounce?.isActive ?? false) _debounce!.cancel();
      _debounce = Timer(const Duration(milliseconds: 500), () {
        final term = _searchController.text;
        setState(() {
          _searchWord = term;
        });
        courseProvider.setSearchTerm(term.toLowerCase());
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await courseProvider.initCourses();
      if (!mounted) return;
      final layoutProv = context.read<CourseLayoutProvider>();
      for (final id in courseProvider.favouriteCourseIds) {
        await layoutProv.fetchLayouts(id);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Widget _buildSearchResults() {
    if (_searchWord.isEmpty) {
      return const SizedBox();
    }
    final provider = context.watch<CourseProvider>();
    final results = provider.filteredCourses;
    if (results.isEmpty) {
      return const Center(child: Text('No results found.'));
    }
    return ListView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: results.length,
      itemBuilder: (context, i) {
        final c = results[i];
        return CourseTile(
          course: c,
          showFavouriteToggle: true,
          showLayoutInfo: false,
          dense: false,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final courseProvider = context.watch<CourseProvider>();
    if (courseProvider.isLoading) {
      return const CenterLoading();
    }
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            title: AppText.heading2('Courses'),
            actions: [
              IconButton(
                onPressed: () => courseProvider.initCourses(),
                icon: const Icon(Icons.refresh),
              ),
            ],
            backgroundColor: context.appColors.background,
            pinned: true,
            expandedHeight: 0,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(50),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8.0,
                  vertical: 8.0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        focusNode: _searchFocusNode,
                        cursorColor: context.appColors.textPrimary,
                        decoration: InputDecoration(
                          fillColor: context.appColors.surface,
                          filled: true,
                          labelText: 'Find courses',
                          prefixIcon: Icon(
                            Icons.search,
                            color: context.appColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    if (_searchController.text.isNotEmpty ||
                        _searchFocusNode.hasFocus)
                      TextButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _searchWord = '';
                          });
                          courseProvider.setSearchTerm('');
                          _searchFocusNode.unfocus();
                        },
                        child: AppText.body('Close'),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Column(
                children: [_buildSearchResults(), const VerticalGap.small()],
              ),
            ),
          ),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 8.0),
              child: Column(
                children: [
                  VerticalGap.small(),
                  FavouriteCourses(),
                  VerticalGap.small(),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: const CreateCourse(floating: true),
    );
  }
}
