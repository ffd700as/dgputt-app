import 'dart:convert';
import 'dart:io';

import 'package:dgputt/models/putter.dart';
import 'package:dgputt/screens/putting_lab/widgets/battle_share_card.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_event_database.dart';
import '../../helpers/lab_app.dart';

void main() {
  setUpAll(loadLabFonts);

  /// The card of a battle over 20 rounds, best first.
  Future<void> pump(
    WidgetTester tester,
    List<(String, String, int)> result,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final FakeEventDatabase database = FakeEventDatabase()
      ..write(
        '_putterCatalog',
        jsonDecode(File('tool/putter_catalog.json').readAsStringSync()),
      );
    for (final (int i, (String mold, String plastic, _)) in result.indexed) {
      database.write('_putters/me/p$i', {
        'mold': mold,
        'plastic': plastic,
        'createdAt': i + 1,
      });
    }
    final PuttingLabService service = PuttingLabService(
      uid: 'me',
      root: database.ref,
    );
    final List<Putter> putters = await service.fetchPutters(
      await service.fetchCatalog(),
    );
    final List<BattleStanding> standings = [
      for (final (int i, (_, _, int hits)) in result.indexed)
        (
          putterId: 'p$i',
          hits: hits,
          place: 1 + result.where((r) => r.$3 > hits).length,
        ),
    ];
    await pumpLab(
      tester,
      database: database,
      home: Scaffold(
        body: Center(
          child: BattleShareCard(
            standings: standings,
            title: 'Putter battle',
            entries: {for (final Putter p in putters) p.id: p},
            rounds: 20,
            distance: '8m',
            date: DateTime(2026, 12, 23),
            flag: '🇳🇴',
          ),
        ),
      ),
    );
  }

  testWidgets('shows every putter with its hits', (tester) async {
    await pump(tester, [
      ('discraft-luna', 'discraft-jawbreaker', 16),
      ('innova-aviar', 'innova-dx', 14),
      ('axiom-envy', 'axiom-electron', 11),
    ]);
    for (final String text in [
      'Hits out of 20 from 8m',
      'Luna',
      'Jawbreaker',
      '16',
      'Aviar',
      'DX',
      '14',
      'Envy',
      'Electron',
      '11',
      '2',
      '3',
      '@dgputt',
      '23 Dec 2026',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.byIcon(Icons.emoji_events), findsOneWidget);
  });

  testWidgets('has room for ten, and for a shared title', (tester) async {
    await pump(tester, [
      for (int i = 0; i < 10; i++)
        ('A putter with a really long name $i', 'Plastic $i', i < 2 ? 18 : 9),
    ]);
    for (int i = 0; i < 10; i++) {
      expect(find.textContaining('long name $i'), findsOneWidget);
    }
    expect(find.byIcon(Icons.emoji_events), findsNWidgets(2));
    expect(find.text('3'), findsNWidgets(8));
  });
}
