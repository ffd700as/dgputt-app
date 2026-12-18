import 'package:dgputt/components/number_dropdown_field.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/points_system.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Where an admin builds a league's own points table: how many places get
/// points, the points for each, and the minimum for finishing. Pops with the
/// finished [PointsSystem], or nothing when the admin backs out.
class CustomPointsScreen extends StatefulWidget {
  const CustomPointsScreen({super.key, required this.initial});

  final PointsSystem initial;

  @override
  State<CustomPointsScreen> createState() => _CustomPointsScreenState();
}

class _CustomPointsScreenState extends State<CustomPointsScreen> {
  /// One controller per place, kept when the count shrinks and grows again so
  /// a slip of the finger does not wipe what was typed.
  final List<TextEditingController> _controllers = [];
  int _places = 0;
  int _floor = PointsSystem.defaultFloor;

  @override
  void initState() {
    super.initState();
    _floor = widget.initial.floor;
    final List<int> saved = widget.initial.customPoints;
    _places = saved.length;
    for (final int p in saved) {
      _controllers.add(TextEditingController(text: '$p'));
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _setPlaces(int count) {
    while (_controllers.length < count) {
      _controllers.add(TextEditingController());
    }
    setState(() => _places = count);
  }

  /// The table as typed, with null where a row is empty.
  List<int?> get _typed => [
    for (int i = 0; i < _places; i++) int.tryParse(_controllers[i].text.trim()),
  ];

  /// Why the table cannot be saved yet, or null when it can.
  String? get _problem {
    if (_places == 0) return 'Choose how many places get points.';
    final List<int?> typed = _typed;
    final int empty = typed.indexOf(null);
    if (empty != -1) return 'Enter points for place ${empty + 1}.';
    return PointsSystem(
      kind: PointsSystemKind.custom,
      floor: _floor,
      customPoints: typed.cast<int>(),
    ).validate();
  }

  void _save() {
    if (_problem != null) return;
    Navigator.of(context).pop(
      PointsSystem(
        kind: PointsSystemKind.custom,
        floor: _floor,
        customPoints: _typed.cast<int>(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? problem = _problem;
    return Scaffold(
      appBar: AppBar(title: const Text('Custom points')),
      body: SafeArea(
        child: ListView(
          padding: context.appDimensions.paddingPage,
          children: [
            AppText.body('Places that get points', fontWeight: FontWeight.bold),
            const VerticalGap.tiny(),
            NumberDropdownField(
              label: 'Number of places',
              value: _places == 0 ? null : _places,
              min: 1,
              max: PointsSystem.maxPlaces,
              onChanged: _setPlaces,
            ),
            const VerticalGap.medium(),
            if (_places > 0) ...[
              AppText.body('Points per place', fontWeight: FontWeight.bold),
              const VerticalGap.tiny(),
              AppText.bodySmall(
                'A better place must get more points than the one below it.',
              ),
              const VerticalGap.small(),
              for (int i = 0; i < _places; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: _controllers[i],
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 3,
                    decoration: InputDecoration(
                      labelText: 'Place ${i + 1}',
                      counterText: '',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              const VerticalGap.small(),
            ],
            AppText.body('Minimum points', fontWeight: FontWeight.bold),
            const VerticalGap.tiny(),
            AppText.bodySmall(
              'The least anyone gets for finishing an event, including places beyond the list.',
            ),
            const VerticalGap.small(),
            NumberDropdownField(
              label: 'Minimum',
              value: _floor,
              min: 0,
              max: PointsSystem.maxFloor,
              onChanged: (int value) => setState(() => _floor = value),
            ),
            const VerticalGap.medium(),
            if (problem != null && _places > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppText.bodySmall(
                  problem,
                  color: context.appColors.error,
                ),
              ),
            AppButton.primary(
              label: 'Save',
              onPressed: problem == null ? _save : null,
            ),
            const VerticalGap.large(),
          ],
        ),
      ),
    );
  }
}
