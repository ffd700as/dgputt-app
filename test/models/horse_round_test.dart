import 'package:dgputt/models/format_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// 2 stations of 3 putts, word HORSE (5 lives), 3 laps. Station points
/// and bonuses are set but must be ignored.
const _cfg = FormatConfig(
  id: 'custom',
  name: 'T',
  version: 1,
  stations: [
    StationDef(
      key: 'S1',
      putts: 3,
      weight: 5,
      points: StationPointsRules(
        allBonus: StationBonus(enabled: true, points: 20),
      ),
    ),
    StationDef(key: 'S2', putts: 3, weight: 2),
  ],
  roundEnd: RoundEnd.survival,
  survivalLivesStyle: SurvivalLivesStyle.word,
  survivalPutting: SurvivalPutting.fixedPutts,
  maxLaps: 3,
);

List<int> _putts(int n) => List<int>.filled(n, 3);

TargetProgress _p(List<int> hits, {int? endAt}) =>
    _cfg.targetProgress(hits, _putts(hits.length), endAt: endAt);

void main() {
  test('HORSE stations repeat and score one point per hit', () {
    expect(_cfg.isHorse, isTrue);
    expect(_cfg.isCyclingRound, isTrue);
    expect(_cfg.stationIndexForSequence(2), 0);
    expect(_cfg.stationPointsAt(0, 3), 3);
    expect(_cfg.roundPoints([3, 2, 1]), 6);
  });

  test('each miss is a letter of the word', () {
    expect(_cfg.lives, 5);
    final p = _p([2, 1]); // 1 + 2 misses
    expect(p.misses, 3);
    expect(_cfg.lettersFor(p.misses), 'HOR');
    expect(p.eliminated, isFalse);
    expect(p.complete, isFalse);
  });

  test('spelling the word knocks the player out after that station', () {
    final p = _p([1, 1, 3]); // 2 + 2 = 4, then 0 misses: still in
    expect(p.eliminated, isFalse);
    final out = _p([1, 1, 2, 3]); // 2 + 2 + 1 = 5 on station 3
    expect(out.eliminatedAt, 3);
    expect(out.complete, isTrue);
    expect(out.isDoneBefore(3), isTrue);
    expect(out.isDoneBefore(2), isFalse);
    expect(out.entered, 3, reason: 'nothing after the knock-out counts');
    expect(_cfg.lettersFor(out.misses), 'HORSE');
  });

  test('the round ends after the station that leaves one player', () {
    final a = _p([1, 1, 2]); // out on station 3
    final b = _p([3, 3, 3]); // still in
    expect(_cfg.horseRoundEnd([a, b]), 3);
  });

  test('undecided while a player still in has not played the station', () {
    final a = _p([1, 1, 2]); // out on station 3
    final b = _p([3, 3]); // still in, hasn't played station 3
    final c = _p([3, 3, 3]);
    expect(_cfg.horseRoundEnd([a, b, c]), isNull);
  });

  test('the lap limit ends it with players still in', () {
    final a = _p(List<int>.filled(6, 3));
    final b = _p(List<int>.filled(6, 3));
    expect(_cfg.horseRoundEnd([a, b]), 6);
  });

  test('playing alone: the round ends on the knock-out', () {
    expect(
      _cfg.horseRoundEnd([
        _p([3, 3, 3]),
      ]),
      isNull,
    );
    expect(
      _cfg.horseRoundEnd([
        _p([0, 1]),
      ]),
      2,
    );
  });

  test('ranking: last one in, later knock-out, fewer letters, more hits', () {
    const int end = 4;
    final winner = _p([3, 2, 3, 3], endAt: end); // 1 letter, still in
    final late = _p([2, 2, 2, 1], endAt: end); // out on 4
    final early = _p([0, 1], endAt: end); // out on 2
    final lateMoreLetters = _p([1, 2, 2, 1], endAt: end); // 2+1+1+2 = 6
    expect(late.eliminatedAt, 4);
    expect(lateMoreLetters.eliminatedAt, 4);
    final int w = _cfg.horseRankValue(winner);
    final int l = _cfg.horseRankValue(late);
    final int e = _cfg.horseRankValue(early);
    expect(w, greaterThan(l));
    expect(l, greaterThan(e));
    // Both out on station 4: fewer letters (5 against 6) ranks first.
    expect(late.misses, 5);
    expect(lateMoreLetters.misses, 6);
    expect(l, greaterThan(_cfg.horseRankValue(lateMoreLetters)));
  });

  test('the word is letters only, upper case, at most 10', () {
    expect(FormatConfig.cleanHorseWord('pig'), 'PIG');
    expect(FormatConfig.cleanHorseWord('dis c-golf!'), 'DISCGOLF');
    expect(FormatConfig.cleanHorseWord('abcdefghijklm'), 'ABCDEFGHIJ');
    expect(FormatConfig.cleanHorseWord(''), 'HORSE');
  });

  test('HORSE settings survive a JSON round trip', () {
    final back = FormatConfig.fromJson(
      _cfg.copyWith(horseWord: 'PIG').toJson(),
    );
    expect(back.roundEnd, RoundEnd.survival);
    expect(back.usesWord, isTrue);
    expect(back.survivalPutting, SurvivalPutting.fixedPutts);
    expect(back.horseWord, 'PIG');
    expect(back.lives, 3);
  });

  group('doubles team shares the word', () {
    ({List<int> hits, List<int> putts}) m(List<int> hits) =>
        (hits: hits, putts: _putts(hits.length));

    test('misses of both partners add up', () {
      // Station 1: A misses 1, B misses 2. Station 2: A misses 0, B 1.
      final p = _cfg.teamHorseProgress([
        m([2, 3]),
        m([1, 2]),
      ]);
      expect(p.misses, 4);
      expect(p.entered, 2);
      expect(p.eliminated, isFalse);
      expect(p.points, 8);
    });

    test('one partner can take every letter', () {
      // A misses everything (3 + 2), B makes everything.
      final p = _cfg.teamHorseProgress([
        m([0, 1]),
        m([3, 3]),
      ]);
      expect(p.misses, 5);
      expect(p.eliminatedAt, 2);
      expect(_cfg.lettersFor(p.misses), 'HORSE');
    });

    test('out as soon as the letters run out, before the partner putts', () {
      // Station 1: 2 + 2 misses. Station 2: A misses 1 more -> 5; B has
      // not putted station 2 yet.
      final p = _cfg.teamHorseProgress([
        m([1, 2]),
        m([1]),
      ]);
      expect(p.eliminatedAt, 2);
      expect(p.entered, 1);
      expect(p.complete, isTrue);
    });

    test('a station counts once both partners played it', () {
      final p = _cfg.teamHorseProgress([
        m([3, 3]),
        m([3]),
      ]);
      expect(p.entered, 1);
      expect(p.misses, 0);
    });

    test('endAt caps the stations counted', () {
      final p = _cfg.teamHorseProgress([
        m([3, 0]),
        m([3, 0]),
      ], endAt: 1);
      expect(p.misses, 0);
      expect(p.entered, 1);
      expect(p.complete, isTrue);
    });

    test('a one-player team gets double the letters', () {
      // 2 misses on station 1 count as 4 letters; 1 more on station 2
      // spells the word.
      final p = _cfg.teamHorseProgress([
        m([1, 2]),
      ]);
      expect(p.eliminatedAt, 2);
      expect(p.misses, 6);
      expect(p.points, 6);
      final early = _cfg.teamHorseProgress([
        m([1]),
      ]);
      expect(early.misses, 4);
      expect(early.eliminated, isFalse);
    });
  });
}
