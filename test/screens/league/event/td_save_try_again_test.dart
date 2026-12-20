import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/save_rounds.dart';
import 'package:dgputt/services/league/round_save_result.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _Event extends LeagueEventProvider {
  int saves = 0;

  @override
  Future<RoundSaveResult> finishAndSaveRoundsForPlayers(
    List<LeaguePlayer> playersToSave,
    BuildContext context,
    int roundIndex, {
    Set<String>? agreedDns,
  }) async {
    saves++;
    // The round counts as saved, so the Save button goes away.
    for (final LeaguePlayer p in players) {
      p.rounds![0].finished = true;
    }
    notifyListeners();
    return RoundSaveResult(notSaved: <String>[if (saves == 1) 'Ada']);
  }
}

void main() {
  testWidgets('the TD can try again after the Save button is gone', (
    tester,
  ) async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    final List<LeaguePlayer> players = <LeaguePlayer>[
      LeaguePlayer(
        uid: 'Ada',
        displayName: 'Ada',
        checkedIn: true,
        checkedOut: false,
        rounds: <Round>[
          Round(puttsPerSequence: <int>[6], hitsPerSequence: <int>[4]),
        ],
      ),
    ];
    final _Event event = _Event()
      ..eventType = EventType.flex
      ..eventFormat = EventFormat.stormputt
      ..players = players
      ..checkedInPlayers = players;
    await tester.pumpWidget(
      ChangeNotifierProvider<LeagueEventProvider>.value(
        value: event,
        child: MaterialApp(
          theme: theme(tester.view),
          home: Scaffold(
            body: Consumer<LeagueEventProvider>(
              builder: (_, LeagueEventProvider value, _) =>
                  players.single.rounds!.first.finished ?? false
                  ? const Text('Round saved')
                  : SaveRounds(value: value, index: 0),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Save Scores for Round 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Scores'));
    await tester.pumpAndSettle();
    expect(find.text('Round saved'), findsOneWidget);
    expect(find.textContaining('Missing: Ada'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(event.saves, 2);
    expect(find.byType(AlertDialog), findsNothing);
  });
}
