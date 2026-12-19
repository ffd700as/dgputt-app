import 'package:dgputt/components/aim_point_dialog.dart';
import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/models/round/round.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/more/components/list_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/aim_point_provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';

void showPuttSettingsSheet(BuildContext context) {
  final settings = Provider.of<SettingsProvider>(context, listen: false);
  bool showStance = settings.showStance;
  bool showStyle = settings.showStyle;
  bool showWind = settings.showWind;
  bool showElevation = settings.showElevation;
  bool showObstacles = settings.showObstacles;
  bool showTension = settings.showTension;
  bool showFooting = settings.showFooting;
  Stance? defaultStance = settings.defaultStance;
  Style? defaultStyle = settings.defaultStyle;
  final aimProvider = Provider.of<AimPointProvider>(context, listen: false);
  Offset? aimPoint = aimProvider.aimPoint;

  bottomSheetScrollcontrolled(
    context: context,
    header: 'Round Settings',
    height: 0.9,
    content: [
      StatefulBuilder(
        builder: (context, setState) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ListHeader(text: 'Putt Details to Collect'),
              SwitchListTile.adaptive(
                activeTrackColor: context.appColors.secondary,
                value: showStance,
                onChanged: (val) {
                  setState(() => showStance = val);
                  settings.setShowStance(val);
                },
                title: AppText.bodySmall('Stance', fontWeight: FontWeight.bold),
              ),
              SwitchListTile.adaptive(
                activeTrackColor: context.appColors.secondary,
                value: showStyle,
                onChanged: (val) {
                  setState(() => showStyle = val);
                  settings.setShowStyle(val);
                },
                title: AppText.bodySmall('Style', fontWeight: FontWeight.bold),
              ),
              SwitchListTile.adaptive(
                activeTrackColor: context.appColors.secondary,
                value: showWind,
                onChanged: (val) {
                  setState(() => showWind = val);
                  settings.setShowWind(val);
                },
                title: AppText.bodySmall('Wind', fontWeight: FontWeight.bold),
              ),
              SwitchListTile.adaptive(
                activeTrackColor: context.appColors.secondary,
                value: showElevation,
                onChanged: (val) {
                  setState(() => showElevation = val);
                  settings.setShowElevation(val);
                },
                title: AppText.bodySmall(
                  'Elevation',
                  fontWeight: FontWeight.bold,
                ),
              ),
              SwitchListTile.adaptive(
                activeTrackColor: context.appColors.secondary,
                value: showObstacles,
                onChanged: (val) {
                  setState(() => showObstacles = val);
                  settings.setShowObstacles(val);
                },
                title: AppText.bodySmall(
                  'Obstacles',
                  fontWeight: FontWeight.bold,
                ),
              ),
              SwitchListTile.adaptive(
                activeTrackColor: context.appColors.secondary,
                value: showFooting,
                onChanged: (val) {
                  setState(() => showFooting = val);
                  settings.setShowFooting(val);
                },
                title: AppText.bodySmall(
                  'Footing',
                  fontWeight: FontWeight.bold,
                ),
              ),
              SwitchListTile.adaptive(
                activeTrackColor: context.appColors.secondary,
                value: showTension,
                onChanged: (val) {
                  setState(() => showTension = val);
                  settings.setShowTension(val);
                },
                title: AppText.bodySmall(
                  'Tension',
                  fontWeight: FontWeight.bold,
                ),
              ),
              const VerticalGap.small(),
              const ListHeader(text: 'Aim Point'),
              ListTile(
                title: AppText.bodySmall(
                  aimPoint == null
                      ? 'No Aim Point Set'
                      : 'x: ${aimPoint!.dx.toStringAsFixed(2)}, y: ${aimPoint!.dy.toStringAsFixed(2)}',
                  fontWeight: FontWeight.bold,
                ),
                leading: const Icon(Icons.center_focus_strong_rounded),
                trailing: const Icon(Icons.edit),
                onTap: () => showDialog(
                  context: context,
                  builder: (_) => AimPointDialog(
                    provider: aimProvider,
                    initial: aimPoint,
                    onSaved: (pt) {
                      setState(() => aimPoint = pt);
                    },
                  ),
                ),
              ),
              const VerticalGap.small(),
              const ListHeader(text: 'Default Stance'),
              DropdownButton<Stance?>(
                value: defaultStance,
                isExpanded: true,
                hint: AppText.body('None', context: context),
                onChanged: (val) {
                  setState(() => defaultStance = val);
                  settings.setDefaultStance(val);
                },
                items: [
                  DropdownMenuItem<Stance?>(
                    value: null,
                    child: AppText.bodySmall(
                      'None',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  ...Stance.values.map(
                    (s) => DropdownMenuItem<Stance?>(
                      value: s,
                      child: AppText.bodySmall(
                        s.name,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const VerticalGap.small(),
              const ListHeader(text: 'Default Style'),
              DropdownButton<Style?>(
                value: defaultStyle,
                isExpanded: true,
                hint: AppText.bodySmall('None', fontWeight: FontWeight.bold),
                onChanged: (val) {
                  setState(() => defaultStyle = val);
                  settings.setDefaultStyle(val);
                },
                items: [
                  DropdownMenuItem<Style?>(
                    value: null,
                    child: AppText.bodySmall(
                      'None',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  ...Style.values.map(
                    (s) => DropdownMenuItem<Style?>(
                      value: s,
                      child: AppText.bodySmall(
                        s.name,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const VerticalGap.medium(),
              Center(
                child: SizedBox(
                  width: double.infinity,
                  child: AppButton.primary(
                    label: 'Save and Close',
                    onPressed:
                        (() => Navigator.of(context).pop()) as void Function()?,
                    icon: Icons.check,
                    isLoading: false,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ],
  );
}
