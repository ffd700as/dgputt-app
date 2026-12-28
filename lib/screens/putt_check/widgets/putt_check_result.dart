import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/putt_check.dart';
import 'package:dgputt/providers/putt_check_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The result right after the last putt, with the buttons to save it.
class PuttCheckFinished extends StatelessWidget {
  const PuttCheckFinished({super.key});

  @override
  Widget build(BuildContext context) {
    final check = context.watch<PuttCheckProvider>();
    return ListView(
      padding: context.appDimensions.paddingPage,
      children: [
        PuttCheckResult(session: check.session),
        const VerticalGap.large(),
        if (check.message case final message?) ...[
          AppText.bodySmall(
            message,
            context: context,
            color: context.appColors.error,
          ),
          const VerticalGap.small(),
        ],
        if (check.saved)
          AppButton.primary(
            label: 'New putt check',
            onPressed: check.backToStart,
          )
        else ...[
          AppButton.primary(
            label: 'Save',
            isLoading: check.busy,
            onPressed: check.save,
          ),
          const VerticalGap.small(),
          AppButton.text(
            label: 'Undo last putt',
            icon: Icons.undo,
            onPressed: check.undo,
          ),
        ],
      ],
    );
  }
}

/// An earlier putt check.
class PuttCheckSessionScreen extends StatelessWidget {
  const PuttCheckSessionScreen({super.key, required this.session});

  final PuttCheckSession session;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appColors.background,
      appBar: AppBar(title: AppText.heading2('Putt check', context: context)),
      body: SafeArea(
        child: ListView(
          padding: context.appDimensions.paddingPage,
          children: [PuttCheckResult(session: session)],
        ),
      ),
    );
  }
}

/// Makes against misses, number by number.
class PuttCheckResult extends StatelessWidget {
  const PuttCheckResult({super.key, required this.session});

  final PuttCheckSession session;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final metric = settings.units == 'Meter';
    final colors = context.appColors;

    Widget cell(String text, {bool strong = false, TextAlign? align}) =>
        Padding(
          padding: EdgeInsets.symmetric(
            vertical: context.appSpacing.verticalXs,
          ),
          child: AppText.body(
            text,
            context: context,
            textAlign: align ?? TextAlign.end,
            fontWeight: strong ? FontWeight.bold : null,
          ),
        );

    String average(PuttMetric value, {required bool made}) => value.format(
      session.averageOf(value, made: made, metricUnits: metric).average,
      metric: metric,
    );

    final speeds = [
      for (final made in [true, false])
        session
            .averageOf(PuttMetric.speed, made: made, metricUnits: metric)
            .count,
    ];
    final angles = [
      for (final made in [true, false])
        session
            .averageOf(PuttMetric.spin, made: made, metricUnits: metric)
            .count,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.heading1(
          '${session.makes} of ${session.putts.length}',
          context: context,
        ),
        AppText.body(
          'made from ${settings.dst[session.distanceIndex]}',
          context: context,
          color: colors.textMuted,
        ),
        const VerticalGap.medium(),
        Card(
          child: Padding(
            padding: context.appDimensions.paddingCard,
            child: Table(
              columnWidths: const {0: FlexColumnWidth(1.3)},
              children: [
                TableRow(
                  children: [
                    cell('Average', align: TextAlign.start),
                    cell('Makes', strong: true),
                    cell('Misses', strong: true),
                  ],
                ),
                for (final value in PuttMetric.values)
                  TableRow(
                    children: [
                      cell(value.label, align: TextAlign.start),
                      cell(average(value, made: true)),
                      cell(average(value, made: false)),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const VerticalGap.small(),
        AppText.bodySmall(
          'Speed is from ${speeds[0]} makes and ${speeds[1]} misses, spin and '
          'angles from ${angles[0]} and ${angles[1]}. One putt check is a small '
          'sample, so look for differences that come back.',
          context: context,
          color: colors.textMuted,
        ),
      ],
    );
  }
}
