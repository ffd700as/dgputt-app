import 'dart:math';

import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/services/league/bracket_generation_service.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _event(int players) => {
  '_players': {
    for (int i = 1; i <= players; i++)
      'p$i': {'displayName': 'P$i', 'checkedIn': true},
  },
};

Map<String, dynamic> _round(Map<String, Object?> updates, int r) =>
    Map<String, dynamic>.from((updates['matches'] as Map)['$r'] as Map);

void main() {
  const service = BracketGenerationService();

  for (final int n in [3, 5, 6, 7, 9, 11]) {
    test('random draw of $n: one bye per match, never BYE vs BYE', () {
      for (int seed = 0; seed < 20; seed++) {
        final updates = service.buildGenerateBracketUpdates(
          eventData: _event(n),
          playerMode: PlayerMode.singles,
          displayNameForUid: (_, uid) => uid ?? '',
          isValidPairId: (_) => false,
          random: Random(seed),
        );
        final first = _round(updates, 0).values.cast<Map>();
        int byes = 0;
        for (final m in first) {
          final a = (m['player1'] as Map)['uid'];
          final b = (m['player2'] as Map)['uid'];
          expect(a == 'BYE' && b == 'BYE', isFalse);
          if (a == 'BYE' || b == 'BYE') byes++;
        }
        int size = 1;
        while (size < n) {
          size <<= 1;
        }
        expect(byes, size - n);
      }
    });
  }
}
