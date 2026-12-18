import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/providers/aim_point_provider.dart';
import 'package:dgputt/screens/round/views/round_page_view/components/basket_point_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

class AimPointDialog extends StatefulWidget {
  final AimPointProvider provider;
  final Offset? initial;
  final ValueChanged<Offset?>? onSaved;
  const AimPointDialog({
    super.key,
    required this.provider,
    required this.initial,
    this.onSaved,
  });

  @override
  State<AimPointDialog> createState() => _AimPointDialogState();
}

class _AimPointDialogState extends State<AimPointDialog> {
  Offset? _point;
  bool _showGrid = false;

  @override
  void initState() {
    super.initState();
    _point = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: AppText.body('Aim Point', context: context),
      content: SizedBox(
        width: double.infinity,
        height: context.appView.logicalHeight * 0.69,
        child: Column(
          children: [
            AppText.bodySmall(
              'Set your aim point by tapping or dragging the point on the basket, or select a preset below.',
            ),
            Expanded(
              child: BasketPointPicker(
                isHit: true,
                selected: _point,
                onSelected: (o) => setState(() => _point = o),
                showGrid: _showGrid,
                useIcon: true,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _PresetButton(
                  label: 'Center High',
                  onTap: () => setState(() => _point = const Offset(0.5, 0.25)),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _PresetButton(
                  label: 'Center Left',
                  onTap: () =>
                      setState(() => _point = const Offset(0.35, 0.35)),
                ),
                _PresetButton(
                  label: 'Center',
                  onTap: () => setState(() => _point = const Offset(0.5, 0.35)),
                ),
                _PresetButton(
                  label: 'Center Right',
                  onTap: () =>
                      setState(() => _point = const Offset(0.65, 0.35)),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _PresetButton(
                  label: 'Center Low',
                  onTap: () => setState(() => _point = const Offset(0.5, 0.45)),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: Icon(_showGrid ? Icons.grid_off : Icons.grid_on),
                  onPressed: () => setState(() => _showGrid = !_showGrid),
                ),
                Row(
                  children: [
                    AppButton.destructive(
                      label: 'Cancel',
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                      size: AppButtonSize.compact,
                    ),
                    const HorizontalGap.small(),
                    AppButton.secondary(
                      label: 'Save',
                      onPressed: () async {
                        final navigator = Navigator.of(context);
                        final uid = FirebaseAuth.instance.currentUser?.uid;
                        if (_point != null && uid != null) {
                          await widget.provider.setAimPoint(uid, _point!);
                        }
                        widget.onSaved?.call(_point);
                        navigator.pop();
                      },
                      size: AppButtonSize.compact,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PresetButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PresetButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppButton.text(
      label: label,
      onPressed: onTap,
      size: AppButtonSize.compact,
    );
  }
}
