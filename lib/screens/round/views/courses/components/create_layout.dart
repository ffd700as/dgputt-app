import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:dgputt/providers/round/course_layout_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';

class CreateLayoutSheet extends StatefulWidget {
  final Course course;
  final CourseLayout? template;
  const CreateLayoutSheet({super.key, required this.course, this.template});

  static void open(
    BuildContext context,
    Course course, {
    CourseLayout? template,
  }) {
    bottomSheetScrollcontrolled(
      context: context,
      header: 'Create Layout',
      height: 0.9,
      content: [CreateLayoutSheet(course: course, template: template)],
    );
  }

  @override
  State<CreateLayoutSheet> createState() => _CreateLayoutSheetState();
}

class _CreateLayoutSheetState extends State<CreateLayoutSheet> {
  late TextEditingController _nameController;
  late TextEditingController _holeCountController;
  late List<int> _holePars;
  late int _holeCount;
  String _status = 'active';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    if (widget.template != null) {
      _holeCount = widget.template!.holeCount;
      _holePars = List.generate(
        _holeCount,
        (i) => widget.template!.holes[i + 1]?.par ?? 3,
      );
    } else {
      _holeCount = 18;
      _holePars = List.filled(_holeCount, 3);
    }
    _holeCountController = TextEditingController(text: _holeCount.toString());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _holeCountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalPar = _holePars.fold<int>(0, (s, p) => s + p);
    return StatefulBuilder(
      builder: (ctx, setState) {
        return SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const VerticalGap.small(),
              TextField(
                controller: _holeCountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Baskets'),
                onChanged: (val) {
                  final parsed = int.tryParse(val);
                  if (parsed != null && parsed > 0) {
                    setState(() {
                      _holeCount = parsed;
                      if (_holePars.length < _holeCount) {
                        _holePars.addAll(
                          List.filled(_holeCount - _holePars.length, 3),
                        );
                      } else if (_holePars.length > _holeCount) {
                        _holePars = _holePars.sublist(0, _holeCount);
                      }
                    });
                  }
                },
              ),
              const VerticalGap.small(),
              AppText.body('Total Par: $totalPar', fontWeight: FontWeight.bold),
              const VerticalGap.small(),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Set Par Per Hole',
                  style: Theme.of(ctx).appText.heading1.copyWith(fontSize: 16),
                ),
              ),
              ListView.builder(
                physics: const NeverScrollableScrollPhysics(),
                shrinkWrap: true,
                itemCount: _holeCount,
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
                                if (_holePars[index] > 1) _holePars[index]--;
                              });
                            },
                          ),
                          AppText.body(
                            _holePars[index].toString(),
                            fontWeight: FontWeight.bold,
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: () {
                              setState(() {
                                _holePars[index]++;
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
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  DropdownMenuItem(value: 'active', child: Text('active')),
                  DropdownMenuItem(
                    value: 'deprecated',
                    child: Text('deprecated'),
                  ),
                  DropdownMenuItem(value: 'draft', child: Text('draft')),
                ],
                onChanged: (val) => setState(() => _status = val ?? 'active'),
              ),
              const VerticalGap.medium(),
              _isLoading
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
                        label: 'Create',
                        onPressed: (_create) as void Function()?,
                        icon: Icons.save,
                        isLoading: false,
                      ),
                    ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _create() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      showDefaultDialog(
        context: context,
        title: 'Name Required',
        content: const Text('Please provide a name for the layout.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'OK',
              style: context.appText.body
                  .copyWith(fontWeight: FontWeight.bold)
                  .copyWith(color: context.appColors.textPrimary),
            ),
          ),
        ],
      );
      return;
    }
    setState(() => _isLoading = true);
    final holes = <int, HoleSpec>{};
    for (int i = 0; i < _holeCount; i++) {
      holes[i + 1] = HoleSpec(par: _holePars[i]);
    }
    final layout = CourseLayout(
      id: '',
      courseId: widget.course.id,
      name: name,
      holes: holes,
      holeCount: _holeCount,
      parTotal: _holePars.fold<int>(0, (s, p) => s + p),
      validFrom: DateTime.now(),
      status: _status,
      version: 1,
      createdBy: FirebaseAuth.instance.currentUser!.uid,
      createdAt: DateTime.now(),
    );
    final provider = context.read<CourseLayoutProvider>();
    try {
      await provider.createLayout(layout);
      if (!mounted) return;
      setState(() => _isLoading = false);
      showSuccessSnackbar(
        'Layout Created',
        'The layout has been created successfully.',
        context,
      );
      if (Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showDefaultDialog(
        context: context,
        title: 'Could not create layout',
        content: Text(e.message ?? 'Unexpected error'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'OK',
              style: context.appText.body
                  .copyWith(fontWeight: FontWeight.bold)
                  .copyWith(color: context.appColors.textPrimary),
            ),
          ),
        ],
      );
    }
  }
}
