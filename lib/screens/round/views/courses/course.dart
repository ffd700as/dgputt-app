import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/providers/round/round_provider.dart';
import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/providers/round/course_provider.dart';
import 'package:dgputt/providers/round/course_layout_provider.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:dgputt/screens/round/views/courses/components/create_layout.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';

class CourseView extends StatefulWidget {
  final Course course;
  const CourseView({super.key, required this.course});

  @override
  State<CourseView> createState() => _CourseViewState();
}

class _CourseViewState extends State<CourseView> {
  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final roundProv = context.read<RoundProvider>();
      if (roundProv.allRounds.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          roundProv.fetchUserRounds(user.uid);
        });
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CourseLayoutProvider>().fetchLayouts(widget.course.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final layoutProv = context.watch<CourseLayoutProvider>();
    final layouts = layoutProv.layoutsByCourse[widget.course.id] ?? [];
    final sortedLayouts = [...layouts]
      ..sort((a, b) {
        if (a.id == widget.course.defaultLayoutId) return -1;
        if (b.id == widget.course.defaultLayoutId) return 1;
        if (a.status == 'active' && b.status != 'active') return -1;
        if (a.status != 'active' && b.status == 'active') return 1;
        return a.version.compareTo(b.version);
      });
    final layoutCount = sortedLayouts.length;

    final userId = FirebaseAuth.instance.currentUser?.uid;
    final canEdit =
        userId != null &&
        (userId == widget.course.creator ||
            userId == 'LvbYJaD4w3Uu3hCkfDQSQMvhdcA3' ||
            userId == '2D2S7JrrhrVro16Rs2pIkGP5H8G3');

    return Scaffold(
      appBar: AppBar(
        title: AppText.body(widget.course.name, fontWeight: FontWeight.bold),
        actions: [
          if (canEdit)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () => _showEditCourseSheet(context),
            ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.appColors.secondary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText.heading2(widget.course.name),
                    const VerticalGap.tiny(),
                    if (widget.course.city != null &&
                        widget.course.city!.isNotEmpty)
                      AppText.bodySmall(widget.course.city!),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStat(
                          context,
                          Icons.layers,
                          '$layoutCount layouts',
                        ),
                        _buildStat(
                          context,
                          Icons.flag,
                          widget.course.country ?? '',
                        ),
                        _buildStat(context, Icons.info, widget.course.status),
                      ],
                    ),
                  ],
                ),
              ),
              const VerticalGap.medium(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  AppText.heading2('Layouts'),
                  if (canEdit)
                    TextButton.icon(
                      onPressed: () => _showAddLayoutOptions(context),
                      icon: Icon(
                        Icons.add,
                        color: context.appColors.secondary,
                        size: 16,
                      ),
                      label: Text(
                        'Add Layout',
                        style: context.appText.bodySmall
                            .copyWith(fontWeight: FontWeight.bold)
                            .copyWith(color: context.appColors.secondary),
                      ),
                    ),
                ],
              ),
              const VerticalGap.small(),
              ...sortedLayouts.map(
                (l) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.appColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: context.gameColors.stormputt.withValues(
                        alpha: 0.2,
                      ),
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText.body(l.name, fontWeight: FontWeight.bold),
                              AppText.bodySmall(
                                '${l.holeCount} baskets - Par ${l.parTotal}',
                              ),
                            ],
                          ),
                        ],
                      ),
                      const VerticalGap.tiny(),
                      HolesOverview(layout: l),
                      const VerticalGap.tiny(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          // badge for the status
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: l.status == 'active'
                                  ? context.appColors.success
                                  : l.status == 'draft'
                                  ? context.appColors.textPrimary
                                  : context.appColors.error,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: AppText.bodySmall(
                              l.status.toUpperCase(),
                              fontWeight: FontWeight.bold,
                              color: context.appColors.onSecondary,
                            ),
                          ),

                          if (canEdit)
                            IconButton(
                              icon: const Icon(Icons.edit),
                              onPressed: () => _showEditLayoutSheet(context, l),
                            ),
                          if (canEdit)
                            TextButton(
                              style: TextButton.styleFrom(
                                backgroundColor:
                                    l.id == widget.course.defaultLayoutId
                                    ? context.appColors.secondary
                                    : null,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: l.id == widget.course.defaultLayoutId
                                  ? null
                                  : () async {
                                      final ctx = context; // capture
                                      await ctx
                                          .read<CourseProvider>()
                                          .setDefaultLayout(
                                            widget.course.id,
                                            l.id,
                                          );
                                      if (!mounted) {
                                        return; // ensure state still alive
                                      }
                                      setState(() {
                                        widget.course.defaultLayoutId = l.id;
                                      });
                                    },
                              child: Text(
                                l.id == widget.course.defaultLayoutId
                                    ? 'DEFAULT LAYOUT'
                                    : 'Set as Default',
                                style: context.appText.bodySmall
                                    .copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: context.appColors.onSecondary,
                                    )
                                    .copyWith(
                                      color:
                                          l.id == widget.course.defaultLayoutId
                                          ? context.appColors.surface
                                          : context.appColors.secondary,
                                    ),
                              ),
                            ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [AppText.bodySmall('v${l.version}')],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStat(BuildContext context, IconData icon, String label) {
    return Column(
      children: [
        Icon(icon, color: context.appColors.ctaPrimary),
        const VerticalGap.tiny(),
        AppText.bodySmall(
          label,
          textAlign: TextAlign.center,
          fontWeight: FontWeight.bold,
        ),
      ],
    );
  }

  void _showEditCourseSheet(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    final allowed =
        userId != null &&
        (userId == widget.course.creator ||
            userId == 'LvbYJaD4w3Uu3hCkfDQSQMvhdcA3' ||
            userId == '2D2S7JrrhrVro16Rs2pIkGP5H8G3');
    if (!allowed) return;
    final nameController = TextEditingController(text: widget.course.name);
    String status = widget.course.status;

    bottomSheetScrollcontrolled(
      context: context,
      header: 'Edit Course',
      height: 0.4,
      content: [
        StatefulBuilder(
          builder: (ctx, setState) {
            return Column(
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                const VerticalGap.small(),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: const [
                    DropdownMenuItem(value: 'active', child: Text('active')),
                    DropdownMenuItem(value: 'hidden', child: Text('hidden')),
                    DropdownMenuItem(value: 'merged', child: Text('merged')),
                  ],
                  onChanged: (val) => setState(() => status = val ?? 'active'),
                ),
                const VerticalGap.medium(),
                SizedBox(
                  width: MediaQuery.of(context).size.width * 0.8,
                  child: AppButton.primary(
                    label: 'Save',
                    onPressed:
                        (() {
                              widget.course.name = nameController.text.trim();
                              widget.course.nameLc = widget.course.name
                                  .toLowerCase();
                              widget.course.status = status;
                              context.read<CourseProvider>().updateCourse(
                                widget.course,
                              );
                              Navigator.of(context).pop();
                              setState(() {});
                            })
                            as void Function()?,
                    icon: Icons.save,
                    isLoading: false,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  void _showEditLayoutSheet(BuildContext context, CourseLayout layout) {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    final allowed =
        userId != null &&
        (userId == widget.course.creator ||
            userId == 'LvbYJaD4w3Uu3hCkfDQSQMvhdcA3' ||
            userId == '2D2S7JrrhrVro16Rs2pIkGP5H8G3');
    if (!allowed) return;
    final nameController = TextEditingController(text: layout.name);
    int holeCount = layout.holeCount;
    List<int> holePars = List.generate(
      holeCount,
      (i) => layout.holes[i + 1]?.par ?? 3,
    );
    String status = layout.status;
    final holeCountController = TextEditingController(
      text: holeCount.toString(),
    );
    bool isSaving = false;

    bottomSheetScrollcontrolled(
      context: context,
      header: 'Edit Layout',
      height: 0.9,
      content: [
        StatefulBuilder(
          builder: (ctx, setState) {
            final totalPar = holePars.fold<int>(0, (s, p) => s + p);
            return SingleChildScrollView(
              child: Column(
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'Name'),
                  ),
                  const VerticalGap.small(),
                  TextField(
                    controller: holeCountController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Baskets'),
                    onChanged: (val) {
                      final parsed = int.tryParse(val);
                      if (parsed != null && parsed > 0) {
                        setState(() {
                          holeCount = parsed;
                          if (holePars.length < holeCount) {
                            holePars.addAll(
                              List.filled(holeCount - holePars.length, 3),
                            );
                          } else if (holePars.length > holeCount) {
                            holePars = holePars.sublist(0, holeCount);
                          }
                        });
                      }
                    },
                  ),
                  const VerticalGap.small(),
                  AppText.body(
                    'Total Par: $totalPar',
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
                    itemCount: holeCount,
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
                                  setState(() {
                                    if (holePars[index] > 1) holePars[index]--;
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
                                  setState(() {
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
                  const VerticalGap.small(),
                  DropdownButtonFormField<String>(
                    initialValue: status,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: const [
                      DropdownMenuItem(value: 'active', child: Text('active')),
                      DropdownMenuItem(
                        value: 'deprecated',
                        child: Text('deprecated'),
                      ),
                      DropdownMenuItem(value: 'draft', child: Text('draft')),
                    ],
                    onChanged: (val) =>
                        setState(() => status = val ?? 'active'),
                  ),
                  const VerticalGap.medium(),
                  isSaving
                      ? SizedBox(
                          width: MediaQuery.of(context).size.width * 0.8,
                          child: AppButton.primary(
                            label: '',
                            onPressed: null,
                            isLoading: true,
                          ),
                        )
                      : SizedBox(
                          width: MediaQuery.of(context).size.width * 0.8,
                          child: AppButton.primary(
                            label: 'Save',
                            onPressed:
                                (() async {
                                      final ctx = context;
                                      final nav = Navigator.of(ctx);
                                      final provider = ctx
                                          .read<CourseLayoutProvider>();
                                      final oldStatus = layout.status;
                                      final newName = nameController.text
                                          .trim();
                                      if (newName.isEmpty) {
                                        showDefaultDialog(
                                          context: context,
                                          title: 'Name Required',
                                          content: AppText.body(
                                            'Please provide a name for the layout.',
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
                                      setState(() => isSaving = true);
                                      bool holesChanged =
                                          holeCount != layout.holeCount;
                                      for (
                                        int i = 0;
                                        i < holeCount && !holesChanged;
                                        i++
                                      ) {
                                        if (layout.holes[i + 1]?.par !=
                                            holePars[i]) {
                                          holesChanged = true;
                                        }
                                      }
                                      if (holesChanged ||
                                          newName != layout.name) {
                                        final newHoles = <int, HoleSpec>{};
                                        for (int i = 0; i < holeCount; i++) {
                                          newHoles[i + 1] = HoleSpec(
                                            par: holePars[i],
                                          );
                                        }
                                        layout.name = newName;
                                        layout.holeCount = holeCount;
                                        layout.holes = newHoles;
                                        layout.parTotal = holePars.fold<int>(
                                          0,
                                          (sum, par) => sum + par,
                                        );
                                        await provider.updateLayout(layout);
                                      }
                                      if (status != oldStatus) {
                                        await provider.updateLayoutStatus(
                                          layout,
                                          status,
                                        );
                                      }
                                      if (!ctx.mounted) {
                                        return;
                                      }
                                      setState(() => isSaving = false);
                                      if (!ctx.mounted) return;
                                      nav.pop();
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

  void _showAddLayoutOptions(BuildContext context) {
    bottomSheetScrollcontrolled(
      context: context,
      header: 'Add Layout',
      height: 0.3,
      content: [
        SizedBox(
          width: MediaQuery.of(context).size.width * 0.8,
          child: AppButton.primary(
            label: 'Start From Scratch',
            onPressed:
                (() {
                      Navigator.of(context).pop();
                      CreateLayoutSheet.open(context, widget.course);
                    })
                    as void Function()?,
            icon: Icons.create,
            isLoading: false,
          ),
        ),
        const VerticalGap.small(),
        SizedBox(
          width: MediaQuery.of(context).size.width * 0.8,
          child: AppButton.primary(
            label: 'Copy Existing Layout',
            onPressed:
                (() {
                      Navigator.of(context).pop();
                      _showCopyLayoutSheet(context);
                    })
                    as void Function()?,
            icon: Icons.copy,
            isLoading: false,
          ),
        ),
      ],
    );
  }

  void _showCopyLayoutSheet(BuildContext context) {
    final layouts =
        context
            .read<CourseLayoutProvider>()
            .layoutsByCourse[widget.course.id] ??
        [];
    CourseLayout? selected;
    bottomSheetScrollcontrolled(
      context: context,
      header: 'Select Layout to Copy',
      height: 0.4,
      content: [
        StatefulBuilder(
          builder: (ctx, setState) {
            return Column(
              children: [
                DropdownButton<CourseLayout>(
                  isExpanded: true,
                  value: selected,
                  items: [
                    for (final l in layouts)
                      DropdownMenuItem(value: l, child: Text(l.name)),
                  ],
                  onChanged: (val) => setState(() => selected = val),
                ),
                const VerticalGap.medium(),
                SizedBox(
                  width: MediaQuery.of(context).size.width * 0.8,
                  child: AppButton.primary(
                    label: 'Next',
                    onPressed:
                        (() {
                              if (selected != null) {
                                Navigator.of(context).pop();
                                CreateLayoutSheet.open(
                                  context,
                                  widget.course,
                                  template: selected,
                                );
                              }
                            })
                            as void Function()?,
                    icon: Icons.arrow_forward,
                    isLoading: false,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class HolesOverview extends StatelessWidget {
  final CourseLayout layout;

  const HolesOverview({super.key, required this.layout});

  Table _segment(BuildContext context, List<int> holes) {
    const int maxCols = 9; // 1 label + up to 9 holes
    final int missing = maxCols - holes.length; // how many empty cells needed

    // First column is ~40 % wider
    final columnWidths = <int, TableColumnWidth>{
      0: const FlexColumnWidth(1.4),
      for (var i = 1; i <= maxCols; i++) i: const FlexColumnWidth(1),
    };

    // Helper to pad rows so every row has exactly 10 cells
    List<Widget> pad(List<Widget> cells) => [
      ...cells,
      for (var i = 0; i < missing; i++) const SizedBox(),
    ];

    return Table(
      columnWidths: columnWidths,
      border: TableBorder.symmetric(
        inside: BorderSide(color: Colors.grey.shade300),
      ),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        // --------- Header row ---------
        TableRow(
          decoration: BoxDecoration(
            color: context.gameColors.stormputt.withValues(alpha: 0.1),
          ),
          children: pad([
            Padding(
              padding: const EdgeInsets.all(4),
              child: AppText.bodySmall('Hole', fontWeight: FontWeight.bold),
            ),
            ...holes.map((h) => Center(child: AppText.bodySmall('$h'))),
          ]),
        ),

        // --------- Par row ------------
        TableRow(
          decoration: BoxDecoration(
            color: context.gameColors.stormputt.withValues(alpha: 0.01),
          ),
          children: pad([
            Padding(
              padding: const EdgeInsets.all(4),
              child: AppText.bodySmall('Par', fontWeight: FontWeight.bold),
            ),
            ...holes.map(
              (h) => Center(
                child: Text(
                  '${layout.holes[h]?.par ?? 3}',
                  style: context.appText.bodySmall.copyWith(
                    color: context.appColors.textPrimary.withValues(alpha: 0.8),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ),
          ]),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final holes = List<int>.generate(layout.holeCount, (i) => i + 1);
    final segments = <List<int>>[];
    for (var i = 0; i < holes.length; i += 9) {
      segments.add(holes.skip(i).take(9).toList());
    }
    return Column(
      children: [
        for (var i = 0; i < segments.length; i++) ...[
          _segment(context, segments[i]),
          if (i < segments.length - 1) const VerticalGap.medium(),
        ],
      ],
    );
  }
}
