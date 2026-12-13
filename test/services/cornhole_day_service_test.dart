import 'dart:convert';

import 'package:dgputt/services/data/cornhole_day_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final today = DateTime(2026, 8, 7);
  final tomorrow = DateTime(2026, 8, 8);
  const service = CornholeDayService();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<String?> stored() async => (await SharedPreferences.getInstance())
      .getString(CornholeDayService.storageKey);

  group('recording', () {
    test(
      'starts empty and counts each result against its own opponent',
      () async {
        expect((await service.load(today)).matches, 0);

        await service.record(opponent: 1, won: true, today: today);
        await service.record(opponent: 1, won: false, today: today);
        final standings = await service.record(
          opponent: 2,
          won: true,
          today: today,
        );

        expect(standings.recordFor(1).score, '1–1');
        expect(standings.recordFor(2).score, '1–0');
        expect(standings.recordFor(0).matches, 0, reason: 'never played');
        expect(standings.matches, 3);
        expect(standings.wins, 2);
        expect(standings.losses, 1);
      },
    );

    test(
      'survives a reload, since the scoreboard outlives the screen',
      () async {
        await service.record(opponent: 0, won: true, today: today);
        await service.record(opponent: 0, won: true, today: today);

        expect((await service.load(today)).recordFor(0).score, '2–0');
      },
    );

    test('keeps only one day: a new day reads empty and overwrites', () async {
      await service.record(opponent: 1, won: true, today: today);
      expect((await service.load(tomorrow)).matches, 0);

      await service.record(opponent: 1, won: false, today: tomorrow);
      final standings = await service.load(tomorrow);
      expect(standings.recordFor(1).score, '0–1', reason: 'yesterday is gone');

      // And nothing of yesterday is left in storage.
      final decoded = jsonDecode((await stored())!) as Map;
      expect(decoded['day'], '2026-8-8');
      expect((decoded['records'] as Map).length, 1);
    });

    test('a corrupt or foreign value is ignored rather than thrown', () async {
      SharedPreferences.setMockInitialValues({
        CornholeDayService.storageKey: 'not json',
      });
      expect((await service.load(today)).matches, 0);

      SharedPreferences.setMockInitialValues({
        CornholeDayService.storageKey: jsonEncode({'day': '2026-8-7'}),
      });
      expect((await service.load(today)).matches, 0);
    });
  });

  group('the unsaved match', () {
    test('plus counts a result without storing it', () async {
      await service.record(opponent: 1, won: true, today: today);
      final saved = await service.load(today);

      final shown = saved.plus(opponent: 1, won: false);
      expect(shown.recordFor(1).score, '1–1');
      expect(shown.matches, 2);

      // Storage is untouched by plus.
      expect((await service.load(today)).recordFor(1).score, '1–0');
    });

    test('plus reaches an opponent with no record yet', () {
      final shown = CornholeDayStandings.empty.plus(opponent: 2, won: true);
      expect(shown.recordFor(2).score, '1–0');
      expect(shown.matches, 1);
    });
  });
}
