import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/services/custom_game/own_game_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final labels = [for (int i = 4; i < 16; i++) '${i}m'];
  StationDef st(int i, {int putts = 5, int weight = 1}) =>
      StationDef(key: 'S$i', distanceIndex: i, putts: putts, weight: weight);
  final base = FormatConfig.starter(name: 'Mine')
      .copyWith(stations: [st(1), st(2), st(3)]);
  List<String> rules(FormatConfig cfg) => ownGameRules(cfg, labels);

  test('Score, with and without rounds', () {
    expect(rules(base), [
      '3 stations, 5 putts each: 5m, 6m and 7m.',
      'Play every station once, in order.',
      'Every hit gives 1 point.',
      'Get as many points as you can. The most you can get is 15.',
    ]);
    expect(
      rules(base.copyWith(rounds: 4)),
      containsAll([
        'Play through all the stations 4 times.',
        'Get as many points as you can. The most you can get is 60.',
      ]),
    );
  });

  test('different putts, points and bonuses are told per station', () {
    final text = rules(
      base.copyWith(
        stations: [
          st(1, putts: 1),
          st(2, weight: 2).copyWith(
            points: const StationPointsRules(
              firstBonus: StationBonus(enabled: true, points: 3),
              lastBonus: StationBonus(enabled: true, points: 4),
            ),
          ),
        ],
      ),
    );
    expect(text.first, '2 stations: 1 putt from 5m and 5 putts from 6m.');
    expect(text, contains('Station 1: Every hit gives 1 point.'));
    expect(
      text,
      contains(
        'Station 2: Every hit gives 2 points. Bonus: +3 for making the first '
        'putt and +4 for making the last putt.',
      ),
    );
  });

  test('random and chosen distances', () {
    expect(
      rules(
        base.copyWith(
          stations: [
            st(1).copyWith(maxDistanceIndex: 4),
            st(1).copyWith(choosesDistance: true),
          ],
        ),
      ).first,
      '2 stations, 5 putts each: a random distance from 5m to 8m and a '
      'distance you choose.',
    );
  });

  test('every way to play ends with what to go for', () {
    final ways = {
      'Get as many points as you can in 2 min': base.copyWith(
        timeLimitSeconds: 120,
      ),
      'You have 10 attempts': base.copyWith(
        stationOrder: StationOrder.byMakes,
        byMakesAttempts: 10,
        stations: [for (int i = 0; i < 6; i++) st(i)],
      ),
      'The round ends after 3 laps': base.copyWith(
        roundEnd: RoundEnd.targetScore,
        targetScore: 20,
      ),
      'Stay in for as many stations': base.copyWith(
        roundEnd: RoundEnd.survival,
      ),
      'Finish in as short a time': base.copyWith(roundEnd: RoundEnd.time),
      'Use as few putts as you can': base.copyWith(roundEnd: RoundEnd.gauntlet),
    };
    ways.forEach((last, cfg) => expect(rules(cfg).last, startsWith(last)));
  });

  test('only what applies is told', () {
    final survival = base.copyWith(roundEnd: RoundEnd.survival, maxLaps: 0);
    expect(rules(survival).join(), isNot(contains('lap')));
    expect(rules(survival).join(), isNot(contains('point')));
    expect(
      rules(survival.copyWith(survivalLives: 1)),
      contains('Make every putt. The first miss ends the round.'),
    );
    final time = base.copyWith(roundEnd: RoundEnd.time, missPenaltySeconds: 0);
    expect(rules(time).join(), isNot(contains('miss adds')));
    expect(
      rules(time.copyWith(missPenaltySeconds: 5)),
      contains('Every miss adds 5 s.'),
    );
  });
}
