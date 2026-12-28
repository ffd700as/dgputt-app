import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/putt_check.dart';
import 'package:dgputt/providers/putt_check_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The numbers of the putt just thrown, and the make and miss buttons.
class PuttCheckPutting extends StatelessWidget {
  const PuttCheckPutting({super.key});

  @override
  Widget build(BuildContext context) {
    final check = context.watch<PuttCheckProvider>();
    final settings = context.watch<SettingsProvider>();
    final current = check.waiting.firstOrNull;
    final colors = context.appColors;

    return ListView(
      padding: context.appDimensions.paddingPage,
      children: [
        AppText.heading2(
          'Putt ${check.putts.length + 1} of ${PuttCheckSession.length} '
          'from ${settings.dst[check.distanceIndex!]}',
          context: context,
        ),
        AppText.body(
          '${check.session.makes} made so far',
          context: context,
          color: colors.textMuted,
        ),
        const VerticalGap.medium(),
        Card(
          child: Padding(
            padding: context.appDimensions.paddingCard,
            child: current == null
                ? _Waiting(online: check.online)
                : _ThrowNumbers(
                    data: current,
                    metric: settings.units == 'Meter',
                  ),
          ),
        ),
        if (check.waiting.length > 1) ...[
          const VerticalGap.small(),
          AppText.bodySmall(
            '${check.waiting.length} putts are waiting for a result. This is '
            'the first of them.',
            context: context,
          ),
        ],
        const VerticalGap.medium(),
        Row(
          children: [
            Expanded(
              child: AppButton.outlined(
                label: 'Miss',
                icon: Icons.close,
                disabled: current == null,
                onPressed: () => check.log(made: false),
              ),
            ),
            const HorizontalGap.small(),
            Expanded(
              child: AppButton.primary(
                label: 'Make',
                icon: Icons.check,
                disabled: current == null,
                onPressed: () => check.log(made: true),
              ),
            ),
          ],
        ),
        const VerticalGap.small(),
        if (current != null)
          AppButton.text(label: 'Skip this throw', onPressed: check.skipThrow)
        else ...[
          AppText.bodySmall(
            'No numbers for your last putt? Log it without them:',
            context: context,
            color: colors.textMuted,
            textAlign: TextAlign.center,
          ),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              AppButton.text(
                label: 'Missed it',
                onPressed: () => check.log(made: false),
              ),
              AppButton.text(
                label: 'Made it',
                onPressed: () => check.log(made: true),
              ),
            ],
          ),
        ],
        if (check.putts.isNotEmpty)
          AppButton.text(
            label: 'Undo last putt',
            icon: Icons.undo,
            onPressed: check.undo,
          ),
      ],
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting({required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(
          online ? Icons.sensors : Icons.cloud_off,
          size: 40,
          color: context.appColors.textMuted,
        ),
        const VerticalGap.small(),
        AppText.body(
          online
              ? 'Waiting for your putt'
              : 'No contact with TechDisc. Trying again.',
          context: context,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _ThrowNumbers extends StatelessWidget {
  const _ThrowNumbers({required this.data, required this.metric});

  final TechDiscThrow data;
  final bool metric;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final value in PuttMetric.values)
          Padding(
            padding: EdgeInsets.symmetric(
              vertical: context.appSpacing.verticalXs,
            ),
            child: Row(
              children: [
                Expanded(child: AppText.body(value.label, context: context)),
                AppText.body(
                  value.format(
                    value.valueOf(data, metric: metric),
                    metric: metric,
                  ),
                  context: context,
                  fontWeight: FontWeight.bold,
                ),
              ],
            ),
          ),
        if (data.spinRpm == null) ...[
          const VerticalGap.small(),
          AppText.bodySmall(
            'TechDisc measures only the speed of throws below '
            '${metric ? '16 km/h' : '10 mph'}.',
            context: context,
            color: context.appColors.textMuted,
          ),
        ],
      ],
    );
  }
}
