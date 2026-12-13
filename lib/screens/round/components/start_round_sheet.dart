import 'package:dgputt/screens/round/views/courses/components/course_tile.dart';
import 'package:dgputt/screens/round/components/round_type_display.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:dgputt/models/round/round.dart';
import 'package:dgputt/providers/round/round_provider.dart';
import 'package:dgputt/providers/round/course_provider.dart';
import 'package:dgputt/providers/round/course_layout_provider.dart';
import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:dgputt/screens/round/views/round_page_view/round_page_view.dart';
import 'package:dgputt/screens/round/views/courses/components/create_course.dart';
import 'package:dgputt/providers/round/round_type_provider.dart';
import 'package:dgputt/providers/aim_point_provider.dart';
import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/info_header.dart';
import 'dart:async';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';

void showStartRoundBottomSheet(
  BuildContext context, {
  Course? preselectedCourse,
  RoundType preselectedRoundType = RoundType.casual,
  String? customTypeId,
}) {
  final roundProvider = Provider.of<RoundProvider>(context, listen: false);
  final courseProvider = Provider.of<CourseProvider>(context, listen: false);
  final layoutProvider = Provider.of<CourseLayoutProvider>(
    context,
    listen: false,
  );
  final roundTypeProvider = Provider.of<RoundTypeProvider>(
    context,
    listen: false,
  );
  final aimProvider = Provider.of<AimPointProvider>(context, listen: false);
  final currentUser = FirebaseAuth.instance.currentUser;
  if (currentUser == null) {
    // handle no user
    return;
  }

  // Local state
  final RoundType selectedRoundType = preselectedRoundType;
  final String? selectedCustomTypeId = customTypeId;

  String? selectedCourseId;
  Course? selectedCourse;
  List<CourseLayout> layouts = [];
  CourseLayout? selectedLayout;
  bool showLayoutPicker = false;

  if (preselectedCourse != null) {
    selectedCourse = preselectedCourse;
    selectedCourseId = preselectedCourse.id;
  }
  final courseSearchController = TextEditingController();
  String searchWord = '';
  Timer? debounce;

  final dateTime = DateTime.now();
  int startBasket = 1;

  bottomSheetScrollcontrolled(
    context: context,
    header: 'Start a New Round',
    height: 0.9,
    content: [
      StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> loadLayouts(String courseId) async {
            // Always fetch layouts when a course is selected to ensure
            // the most recent data is available.
            await layoutProvider.fetchLayouts(courseId);
            setModalState(() {
              layouts = layoutProvider.activeLayoutsFor(courseId);
              final course = courseProvider.courses.firstWhere(
                (c) => c.id == courseId,
                orElse: () => Course(
                  id: courseId,
                  name: '',
                  nameLc: '',
                  creator: '',
                  createdAt: DateTime.now(),
                ),
              );
              final defId = course.defaultLayoutId;
              if (defId != null) {
                layouts.sort((a, b) {
                  if (a.id == defId) return -1;
                  if (b.id == defId) return 1;
                  return 0;
                });
              }
              selectedLayout = layouts.isNotEmpty ? layouts.first : null;
              showLayoutPicker = layouts.length > 1;
            });
          }

          // If a course was preselected, load its layouts on first build.
          // Use a post frame callback to avoid triggering provider updates
          // while the widget tree is still building.
          if (selectedCourse != null && selectedLayout == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              loadLayouts(selectedCourseId!);
            });
          }

          // Course search & selection
          Widget buildCourseSelectionUI() {
            final query = searchWord.trim();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (selectedCourse != null) ...[
                  // Show the selected course info
                  CourseTile(
                    course: selectedCourse!,
                    onTap: () {},
                    showFavouriteToggle: false,
                    showLayoutInfo: false,
                    dense: true,
                  ),
                  TextButton.icon(
                    label: AppText.bodySmall('Clear Course Choice'),
                    icon: Icon(
                      Icons.clear,
                      color: context.appColors.textPrimary,
                    ),
                    onPressed: () {
                      setModalState(() {
                        selectedCourse = null;
                        selectedCourseId = null;
                        layouts = [];
                        selectedLayout = null;
                        showLayoutPicker = false;
                      });
                    },
                  ),
                ] else ...[
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [CreateCourse(floating: false)],
                  ),
                  TextField(
                    controller: courseSearchController,
                    decoration: const InputDecoration(
                      labelText: 'Search for a course',
                    ),
                    onChanged: (val) {
                      if (debounce?.isActive ?? false) debounce!.cancel();
                      debounce = Timer(const Duration(milliseconds: 500), () {
                        setModalState(() => searchWord = val);
                      });
                    },
                  ),
                  const VerticalGap.small(),
                  if (query.isEmpty &&
                      courseProvider.favouriteCourseIds.isNotEmpty) ...[
                    AppText.bodySmall(
                      'Your Starred Courses',
                      fontWeight: FontWeight.bold,
                    ),
                    const VerticalGap.tiny(),
                    ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: courseProvider.favouriteCourseIds.length,
                      itemBuilder: (context, i) {
                        final id = courseProvider.favouriteCourseIds[i];
                        final c = courseProvider.courses.firstWhere(
                          (course) => course.id == id,
                          orElse: () => Course(
                            id: '',
                            name: '',
                            nameLc: '',
                            creator: '',
                            createdAt: DateTime.now(),
                          ),
                        );
                        if (c.id.isEmpty) return const SizedBox();
                        return CourseTile(
                          course: c,
                          showFavouriteToggle: false,
                          showLayoutInfo: false,
                          dense: true,
                          onTap: () {
                            setModalState(() {
                              selectedCourse = c;
                              selectedCourseId = c.id;
                              showLayoutPicker = false;
                              layouts = [];
                              selectedLayout = null;
                              loadLayouts(c.id);
                            });
                          },
                        );
                      },
                    ),
                  ],
                  if (query.isNotEmpty) ...[
                    Builder(
                      builder: (_) {
                        final results = courseProvider.courses
                            .where(
                              (c) => c.name.toLowerCase().contains(
                                query.toLowerCase(),
                              ),
                            )
                            .toList();
                        if (results.isEmpty) {
                          return const Center(child: Text('No results.'));
                        }
                        return ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 200),
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: results.length,
                            itemBuilder: (context, i) {
                              final c = results[i];
                              return CourseTile(
                                course: c,
                                showFavouriteToggle: false,
                                showLayoutInfo: false,
                                dense: true,
                                onTap: () {
                                  setModalState(() {
                                    selectedCourse = c;
                                    selectedCourseId = c.id;
                                    showLayoutPicker = false;
                                    layouts = [];
                                    selectedLayout = null;
                                    loadLayouts(c.id);
                                  });
                                },
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ],
            );
          }

          // Build the actual UI
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Display selected round type
                Builder(
                  builder: (_) {
                    final def = selectedRoundType == RoundType.custom
                        ? roundTypeProvider.types.firstWhere(
                            (d) => d.id == selectedCustomTypeId,
                            orElse: () => roundTypeProvider.types.first,
                          )
                        : roundTypeProvider.types.firstWhere(
                            (d) => d.id == selectedRoundType.name,
                            orElse: () => roundTypeProvider.types.first,
                          );
                    return Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: RoundTypeDisplay(
                            icon: def.icon,
                            title: def.title,
                            colors: [def.color1, def.color2],
                          ),
                        ),
                        const VerticalGap.small(),
                      ],
                    );
                  },
                ),

                // "Course" or "Baskets" mode
                const InfoHeader(
                  text: 'Course',
                  dialogContent:
                      'Select a course from the list or easily create a new one.',
                  mainAxisAlignment: MainAxisAlignment.start,
                ),

                // Course selection
                buildCourseSelectionUI(),
                if (selectedCourse != null && selectedLayout != null) ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const InfoHeader(
                        text: 'Course Layout',
                        dialogContent:
                            'Select a course layout from the dropdown.',
                      ),
                      if (showLayoutPicker) ...[
                        const VerticalGap.tiny(),
                        Container(
                          decoration: BoxDecoration(
                            color: context.appColors.surface,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButton<CourseLayout>(
                            value: selectedLayout,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8.0,
                            ),
                            underline: const SizedBox.shrink(),
                            dropdownColor: context.appColors.surface,
                            borderRadius: BorderRadius.circular(8),
                            isExpanded: true,
                            items: [
                              for (final l in layouts)
                                DropdownMenuItem(value: l, child: Text(l.name)),
                            ],
                            onChanged: (val) =>
                                setModalState(() => selectedLayout = val),
                          ),
                        ),
                        const VerticalGap.tiny(),
                        AppText.bodySmall(
                          'The course has more than one layout. Please select the layout you\'re playing today.',
                        ),
                      ] else ...[
                        const VerticalGap.tiny(),
                        AppText.bodySmall(selectedLayout!.name),
                      ],
                    ],
                  ),
                  const VerticalGap.small(),
                ],
                const VerticalGap.small(),
                // Start Basket selection
                const InfoHeader(
                  text: 'Start Basket',
                  dialogContent: 'Choose which basket to start from',
                  mainAxisAlignment: MainAxisAlignment.start,
                ),
                const VerticalGap.tiny(),
                SizedBox(
                  height: 40,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: selectedLayout?.holeCount ?? 18,
                    itemBuilder: (ctx, idx) {
                      final basketNumber = idx + 1;
                      final isSelected = startBasket == basketNumber;
                      return ChoiceChip(
                        label: Text(basketNumber.toString()),
                        labelStyle: isSelected
                            ? Theme.of(ctx).appText.bodySmall.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(ctx).appColors.onSecondary,
                              )
                            : Theme.of(ctx).appText.bodySmall,
                        backgroundColor: context.appColors.textPrimary
                            .withValues(alpha: 0.2),
                        selectedColor: context.appColors.secondary,
                        selected: isSelected,
                        onSelected: (selected) {
                          setModalState(() => startBasket = basketNumber);
                        },
                      );
                    },
                  ),
                ),
                const VerticalGap.small(),
                // Start Round button
                Consumer<RoundProvider>(
                  builder: (context, rp, _) {
                    if (rp.isLoading) {
                      return SizedBox(
                        width: context.appView.logicalWidth * 0.8,
                        child: AppButton.primary(
                          label: '',
                          onPressed: null,
                          isLoading: true,
                        ),
                      );
                    }
                    return SizedBox(
                      width: context.appView.logicalWidth * 0.8,
                      child: AppButton.primary(
                        label: 'Start Round',
                        onPressed:
                            (() async {
                                  if (selectedCourseId == null) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Please select a course first',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  if (selectedLayout == null) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Please select a layout'),
                                      ),
                                    );
                                    return;
                                  }
                                  final round = Round(
                                    id: '',
                                    uid: currentUser.uid,
                                    courseId: selectedCourseId!,
                                    layoutId: selectedLayout!.id,
                                    holeParsSnapshot: {
                                      for (var e
                                          in selectedLayout!.holes.entries)
                                        e.key: e.value.par,
                                    },
                                    totalParSnapshot: selectedLayout!.parTotal,
                                    holeCountSnapshot:
                                        selectedLayout!.holeCount,
                                    type: selectedRoundType,
                                    customTypeId:
                                        selectedRoundType == RoundType.custom
                                        ? selectedCustomTypeId
                                        : null,
                                    startTime: dateTime,
                                  );
                                  roundProvider
                                      .startRound(
                                        round,
                                        startBasket,
                                        aimPoint: aimProvider.aimPoint,
                                      )
                                      .then((_) {
                                        if (!context.mounted) return;
                                        if (roundProvider.errorMessage !=
                                            null) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                roundProvider.errorMessage!,
                                              ),
                                            ),
                                          );
                                        }
                                      });
                                  Navigator.of(context).pop();
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => RoundPageViewScreen(
                                        startBasket: startBasket,
                                      ),
                                    ),
                                  );
                                })
                                as void Function()?,
                        icon: Icons.play_arrow,
                        isLoading: false,
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    ],
  );
}
