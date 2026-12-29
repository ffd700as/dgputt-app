import 'package:dgputt/services/home_shortcut_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 25, 13);

  Map<String, Object?> round(
    DateTime at, {
    List<int> hits = const [0, 4],
    List<int> putts = const [0, 5],
    Map<String, Object?> more = const {},
  }) => {
    'dateTime': at.toIso8601String(),
    'putts': putts.reduce((a, b) => a + b),
    'hitsPerDst': hits,
    'puttsPerDst': putts,
    ...more,
  };

  Map<String, Object?> league(String title, DateTime at, {bool? finished}) => {
    'title': title,
    'nextEvent': {
      'id': 'e',
      'title': 'Round 4',
      'date': at.toIso8601String(),
      'finished': ?finished,
    },
  };

  test('C1 counts 4 to 10 m from the last 30 days', () {
    final info = HomeShortcutService.c1({
      'a': round(now),
      // 11 m is outside circle 1.
      'b': round(
        now,
        hits: [0, 1, 0, 0, 0, 0, 0, 0],
        putts: [0, 5, 0, 0, 0, 0, 0, 20],
      ),
      'old': round(DateTime(2026, 11, 1), hits: [0, 0]),
      'deleted': round(now, hits: [0, 0], more: {'isDeleted': true}),
      'own': round(now, hits: [0, 0], more: {'countInTotals': false}),
    }, now);
    expect(info.value, '50%');
    expect(HomeShortcutService.c1(null, now).value, '-');
  });

  test('the week is the last seven days', () {
    final info = HomeShortcutService.week({
      'a': round(now),
      'b': round(now),
      'c': round(DateTime(2026, 12, 19, 1)),
      'd': round(DateTime(2026, 12, 18, 23)),
    }, now);
    expect(info.value, '15 putts');
    expect(info.detail, '2 practice days');
  });

  test('the soonest event that is not over is shown', () {
    final info = HomeShortcutService.nextEvent([
      league('Later', DateTime(2027, 1, 20, 18)),
      league('Tuesday league', DateTime(2026, 12, 29, 19)),
      league('Over', now, finished: true),
      league('Past', DateTime(2026, 12, 20)),
      {'title': 'Nothing planned'},
    ], now);
    expect(info, (
      title: 'Tuesday league',
      value: 'Tue 19:00',
      detail: 'Round 4',
    ));
    expect(
      HomeShortcutService.nextEvent([
        league('L', DateTime(2026, 12, 25, 19)),
      ], now).value,
      'Today 19:00',
    );
    expect(HomeShortcutService.nextEvent([], now).value, 'None');
  });

  test('only challenges the player has to answer are counted', () {
    final info = HomeShortcutService.challenges({
      'a': {'status': 'pending', 'role': 'opponent'},
      'b': {'status': 'pending', 'role': 'challenger'},
      'c': {'status': 'finished', 'role': 'opponent'},
    });
    expect(info.value, '1');
    expect(
      HomeShortcutService.challenges({
        'a': {'status': 'active', 'otherPlayerName': 'Bo'},
      }).detail,
      'vs Bo',
    );
    expect(HomeShortcutService.challenges(null).value, 'None');
  });
}
