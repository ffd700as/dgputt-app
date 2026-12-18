import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/screens/league/views/leagues/components/upcoming_event_action_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime now = DateTime.now();

  UpcomingLeagueEvent item({
    required DateTime date,
    bool checkIn = false,
    bool registration = true,
    bool started = false,
    bool finished = false,
    bool registered = false,
    bool checkedIn = false,
    int? limit,
    int playerCount = 0,
  }) {
    return UpcomingLeagueEvent(
      league: LeagueInstance(id: 'league1', title: 'Stormkast putteliga'),
      event: SingleEventInstance(
        id: 'event1',
        title: 'StormPutt #2',
        date: date.toIso8601String(),
        checkIn: checkIn,
        registration: registration,
        started: started,
        finished: finished,
        limit: limit,
        playerCount: playerCount,
      ),
      date: date,
      registered: registered,
      checkedIn: checkedIn,
    );
  }

  Future<void> pumpAction(WidgetTester tester, UpcomingLeagueEvent data) async {
    final base = ThemeData(brightness: Brightness.light);
    final theme = base.copyWith(
      extensions: <ThemeExtension<dynamic>>[
        AppColorsTheme.light(),
        AppTextTheme.fromTextTheme(base.textTheme),
        AppSpacingTheme.standard(),
        AppDimensionsTheme.main(tester.view),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Center(child: UpcomingEventActionButton(item: data)),
        ),
      ),
    );
    await tester.pump();
  }

  group('what the slot offers', () {
    testWidgets('Register when the player is not on the roster', (
      tester,
    ) async {
      await pumpAction(tester, item(date: now.add(const Duration(days: 3))));
      expect(find.text('Register'), findsOneWidget);
    });

    testWidgets('Check In once registered and the window is open', (
      tester,
    ) async {
      await pumpAction(
        tester,
        item(
          date: now.add(const Duration(minutes: 10)),
          checkIn: true,
          registered: true,
        ),
      );
      expect(find.text('Check In'), findsOneWidget);
    });

    testWidgets('nothing while registered and waiting for check-in', (
      tester,
    ) async {
      await pumpAction(
        tester,
        item(
          date: now.add(const Duration(days: 3)),
          checkIn: true,
          registered: true,
        ),
      );
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('Ongoing once the event has started', (tester) async {
      await pumpAction(
        tester,
        item(
          date: now.subtract(const Duration(hours: 1)),
          checkIn: true,
          started: true,
          registered: true,
          checkedIn: true,
        ),
      );
      expect(find.text('Ongoing'), findsOneWidget);
    });

    testWidgets('Finished once the event is over', (tester) async {
      await pumpAction(
        tester,
        item(
          date: now.subtract(const Duration(hours: 1)),
          started: true,
          finished: true,
          registered: true,
        ),
      );
      expect(find.text('Finished'), findsOneWidget);
    });

    testWidgets('nothing to join when the event is full', (tester) async {
      await pumpAction(
        tester,
        item(
          date: now.add(const Duration(days: 3)),
          limit: 20,
          playerCount: 20,
        ),
      );
      expect(find.text('Register'), findsNothing);
    });
  });

  group('the row keeps its size', () {
    for (final entry in <String, UpcomingLeagueEvent>{
      'Register': item(date: now.add(const Duration(days: 3))),
      'Check In': item(
        date: now.add(const Duration(minutes: 10)),
        checkIn: true,
        registered: true,
      ),
      'Finished': item(
        date: now.subtract(const Duration(hours: 1)),
        started: true,
        finished: true,
        registered: true,
      ),
      'nothing': item(
        date: now.add(const Duration(days: 3)),
        checkIn: true,
        registered: true,
      ),
    }.entries) {
      testWidgets('${entry.key} occupies the same slot', (tester) async {
        await pumpAction(tester, entry.value);
        final Size size = tester.getSize(
          find.byType(UpcomingEventActionButton),
        );
        expect(size, const Size(64, 28));
      });
    }
  });

  testWidgets('the label is never clipped', (tester) async {
    await pumpAction(
      tester,
      item(
        date: now.add(const Duration(minutes: 10)),
        checkIn: true,
        registered: true,
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
