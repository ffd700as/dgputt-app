import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/station_infographic.dart';
import 'package:dgputt/services/league/stations/station_guide_service.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Gauntlet rules fit with many putts', (tester) async {
    for (final int putts in [1, 4, 5, 7, 10]) {
      final FormatConfig cfg = FormatConfig.starter().copyWith(
        roundEnd: RoundEnd.gauntlet,
        stations: [
          for (int i = 0; i < 3; i++)
            StationDef(key: 'S${i + 1}', putts: putts, distanceIndex: 1),
        ],
        gauntletAfterMiss: GauntletMiss.backOne,
      );
      final StationGuide guide = const StationGuideService().guide(
        cfg,
        1,
        const ['4 m', '5 m'],
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: theme(tester.view),
          home: Scaffold(
            body: SizedBox(width: 320, child: StationInfographic(guide: guide)),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: '$putts putts');
    }
  });
}
