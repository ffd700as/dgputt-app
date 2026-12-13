import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:dgputt/providers/round/course_provider.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';

class CreateCourse extends StatelessWidget {
  final bool floating;
  const CreateCourse({super.key, required this.floating});

  @override
  Widget build(BuildContext context) {
    if (floating) {
      return FloatingActionButton(
        onPressed: () {
          _showCreateCourseSheet(context);
        },
        child: const Icon(Icons.add),
      );
    } else {
      return TextButton.icon(
        label: Text(
          'Create New Course',
          style: context.appText.bodySmall
              .copyWith(fontWeight: FontWeight.bold)
              .copyWith(color: context.appColors.secondary),
        ),
        icon: Icon(Icons.add, color: context.appColors.secondary),
        onPressed: () {
          _showCreateCourseSheet(context);
        },
      );
    }
  }

  void _showCreateCourseSheet(BuildContext context) {
    final nameController = TextEditingController();
    final basketsController = TextEditingController(text: '18');

    // For the hole-by-hole par
    int baskets = 18;
    List<int> holePars = List.filled(baskets, 3);

    // For the country dropdown
    String selectedCountry = '';

    bool isLoading = false;

    bottomSheetScrollcontrolled(
      context: context,
      header: "Create Course",
      height: .85,
      content: [
        StatefulBuilder(
          builder: (ctx, setModalState) {
            // We'll track totalParValue here, recalculating each time holes change
            int totalParValue = holePars.fold(0, (sum, p) => sum + p);

            return SingleChildScrollView(
              child: Column(
                children: [
                  const VerticalGap.tiny(),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'Course Name'),
                  ),
                  const VerticalGap.small(),
                  DropdownButtonFormField<String>(
                    initialValue: selectedCountry.isEmpty
                        ? null
                        : selectedCountry,
                    decoration: const InputDecoration(labelText: 'Country'),
                    items: countryFlagEmojis.keys.map((countryName) {
                      return DropdownMenuItem<String>(
                        value: countryName,
                        child: Text(
                          '${getCountryFlag(countryName)} $countryName',
                        ),
                      );
                    }).toList(),
                    onChanged: (String? value) {
                      if (value != null) {
                        setModalState(() => selectedCountry = value);
                      }
                    },
                  ),
                  const VerticalGap.small(),
                  TextField(
                    controller: basketsController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Baskets'),
                    onChanged: (val) {
                      final parsed = int.tryParse(val);
                      if (parsed != null && parsed > 0) {
                        setModalState(() {
                          baskets = parsed;
                          holePars = List.filled(baskets, 3);
                        });
                      }
                    },
                  ),
                  const VerticalGap.small(),
                  AppText.body(
                    'Course Total Par: $totalParValue',
                    fontWeight: FontWeight.bold,
                  ),
                  const VerticalGap.small(),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Set Par Per Hole',
                      style: Theme.of(
                        ctx,
                      ).appText.heading1.copyWith(fontSize: 16),
                    ),
                  ),
                  ListView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    shrinkWrap: true,
                    itemCount: baskets,
                    itemBuilder: (context, index) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Hole ${index + 1}'),
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () {
                                  setModalState(() {
                                    if (holePars[index] > 1) {
                                      holePars[index]--;
                                    }
                                  });
                                },
                              ),
                              AppText.body(
                                holePars[index].toString(),
                                fontWeight: FontWeight.bold,
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () {
                                  setModalState(() {
                                    holePars[index]++;
                                  });
                                },
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  const VerticalGap.medium(),
                  isLoading
                      ? SizedBox(
                          width: context.appView.logicalWidth * .8,
                          child: AppButton.primary(
                            label: '',
                            onPressed: null,
                            isLoading: true,
                          ),
                        )
                      : SizedBox(
                          width: context.appView.logicalWidth * .8,
                          child: AppButton.primary(
                            label: 'Create',
                            onPressed:
                                (() async {
                                      final cp = Provider.of<CourseProvider>(
                                        ctx,
                                        listen: false,
                                      );
                                      final trimmedName = nameController.text
                                          .trim()
                                          .toLowerCase();
                                      if (cp.courses.any(
                                        (c) => c.nameLc == trimmedName,
                                      )) {
                                        showDefaultDialog(
                                          context: context,
                                          title: 'Course Exists',
                                          content: AppText.body(
                                            'A course with that name already exists.',
                                            context: context,
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.of(context).pop(),
                                              child: Text(
                                                'OK',
                                                style: Theme.of(ctx)
                                                    .appText
                                                    .body
                                                    .copyWith(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    )
                                                    .copyWith(
                                                      color: context
                                                          .appColors
                                                          .textPrimary,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        );
                                        return;
                                      }
                                      setModalState(() => isLoading = true);
                                      Map<int, int> holeParMap = {};
                                      for (
                                        int i = 0;
                                        i < holePars.length;
                                        i++
                                      ) {
                                        holeParMap[i + 1] = holePars[i];
                                      }
                                      holeParMap.values.fold<int>(
                                        0,
                                        (sum, holePar) => sum + holePar,
                                      );
                                      try {
                                        final id = await _createCourse(
                                          name: nameController.text.trim(),
                                          country: selectedCountry,
                                          holeParMap: holeParMap,
                                          context: ctx,
                                        );
                                        if (!ctx.mounted) return;
                                        await cp.fetchCourseByIdAndCache(id);
                                        if (!ctx.mounted) return;
                                        setModalState(() => isLoading = false);
                                        showSuccessSnackbar(
                                          'Course Created',
                                          'The course has been created successfully.',
                                          ctx,
                                        );
                                        if (Navigator.canPop(ctx)) {
                                          Navigator.of(ctx).pop();
                                        }
                                      } on FirebaseFunctionsException catch (
                                        e
                                      ) {
                                        if (!ctx.mounted) return;
                                        setModalState(() => isLoading = false);
                                        showDefaultDialog(
                                          context: ctx,
                                          title: 'Could not create course',
                                          content: Text(
                                            e.message ?? 'Unexpected error',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.of(ctx).pop(),
                                              child: Text(
                                                'OK',
                                                style: Theme.of(ctx)
                                                    .appText
                                                    .body
                                                    .copyWith(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    )
                                                    .copyWith(
                                                      color: context
                                                          .appColors
                                                          .textPrimary,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        );
                                      }
                                    })
                                    as void Function()?,
                            icon: Icons.save,
                            isLoading: false,
                          ),
                        ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Future<String> _createCourse({
    required String name,
    required String country,
    required Map<int, int> holeParMap,
    required BuildContext context,
  }) async {
    final courseProvider = Provider.of<CourseProvider>(context, listen: false);
    // Typically you want the user ID from your auth state
    final userId = FirebaseAuth.instance.currentUser!.uid;

    final newCourse = Course(
      id: '',
      name: name,
      nameLc: name.toLowerCase(),
      country: country,
      creator: userId,
      createdAt: DateTime.now(),
    );

    final holes = <int, HoleSpec>{};
    holeParMap.forEach((k, v) {
      holes[k] = HoleSpec(par: v);
    });

    await courseProvider.createCourse(newCourse, holes);
    return newCourse.id;
  }
}
