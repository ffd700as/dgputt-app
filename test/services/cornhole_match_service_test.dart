import 'dart:math';

import 'package:dgputt/services/data/cornhole_match_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final date = DateTime(2026, 8, 6);

  /// A per-game node holding [hits] of [putts] at distance [index].
  Map<String, dynamic> gameNode(int index, int hits, int putts) {
    final hitsPerDst = List<int>.filled(12, 0);
    final puttsPerDst = List<int>.filled(12, 0);
    hitsPerDst[index] = hits;
    puttsPerDst[index] = putts;
    return {'hitsPerDst': hitsPerDst, 'puttsPerDst': puttsPerDst};
  }

  /// A stats snapshot whose `statsPerGame` holds [games], both in the round's
  /// own month and all-time.
  Map<String, dynamic> statsWith(Map<String, dynamic> games) => {
    '2026': {
      '8': {'statsPerGame': games},
    },
    'statsPerGame': games,
  };

  /// A snapshot with a cornhole record of [hits]/[putts] at distance [index].
  Map<String, dynamic> statsWithRate(
    int index, {
    int hits = 70,
    int putts = 100,
  }) => statsWith({'cornhole1': gameNode(index, hits, putts)});

  group('winProbability', () {
    test('an even matchup is a coin flip', () {
      expect(
        CornholeMatchService.winProbability(playerRate: 0.6, opponentRate: 0.6),
        closeTo(0.5, 1e-9),
      );
    });

    test('the better putter is favoured, and more so with a bigger edge', () {
      final slight = CornholeMatchService.winProbability(
        playerRate: 0.65,
        opponentRate: 0.6,
      );
      final clear = CornholeMatchService.winProbability(
        playerRate: 0.75,
        opponentRate: 0.6,
      );
      expect(slight, greaterThan(0.5));
      expect(clear, greaterThan(slight));
    });

    test('mirrored matchups sum to one', () {
      final asPlayer = CornholeMatchService.winProbability(
        playerRate: 0.72,
        opponentRate: 0.55,
      );
      final asOpponent = CornholeMatchService.winProbability(
        playerRate: 0.55,
        opponentRate: 0.72,
      );
      expect(asPlayer + asOpponent, closeTo(1, 1e-9));
    });

    test('a big skill gap is close to decisive', () {
      expect(
        CornholeMatchService.winProbability(playerRate: 0.9, opponentRate: 0.3),
        greaterThan(0.99),
      );
    });

    test('matches a straight simulation of the match rules', () {
      const p = 0.7;
      const q = 0.62;
      final rand = Random(7);
      int setPoints(double rate) {
        var hits = 0;
        for (var i = 0; i < 2; i++) {
          if (rand.nextDouble() < rate) hits++;
        }
        return hits == 2 ? 3 : hits;
      }

      const matches = 20000;
      var wins = 0;
      for (var i = 0; i < matches; i++) {
        var a = 0;
        var b = 0;
        while (!((a >= 11 || b >= 11) && a != b)) {
          a += setPoints(p);
          b += setPoints(q);
        }
        if (a > b) wins++;
      }

      expect(
        CornholeMatchService.winProbability(playerRate: p, opponentRate: q),
        closeTo(wins / matches, 0.015),
      );
    });
  });

  group('build', () {
    CornholeMatchInsight buildWith({
      Map? stats,
      int opponentHits = 8,
      int opponentPutts = 16,
      double opponentSkillRate = 0.5,
      int playerScore = 11,
      int opponentScore = 7,
    }) {
      return const CornholeMatchService().build(
        stats: stats,
        date: date,
        distanceIndex: 3,
        opponentName: 'Sam',
        opponentSkillRate: opponentSkillRate,
        playerScore: playerScore,
        opponentScore: opponentScore,
        opponentHits: opponentHits,
        opponentPutts: opponentPutts,
      );
    }

    test('reads the player rate off their own record when measured', () {
      final insight = buildWith(stats: statsWithRate(3));
      expect(insight.baselineMeasured, isTrue);
      expect(insight.playerRate, closeTo(0.7, 1e-9));
    });

    test('pools every cornhole variant, including the legacy key', () {
      // 30/50 against one bot, 30/50 against another, and 20/100 under the
      // game's old name: 80 of 200 at this distance.
      final insight = buildWith(
        stats: statsWith({
          'cornhole0': gameNode(3, 30, 50),
          'cornhole2': gameNode(3, 30, 50),
          'charlotte1': gameNode(3, 20, 100),
        }),
      );
      expect(insight.baselineMeasured, isTrue);
      expect(insight.playerRate, closeTo(0.4, 1e-9));
    });

    test('ignores other games at the same distance', () {
      // A flawless practice record at this distance must not flatter the odds,
      // and a stem that merely starts with "cornhole" is a different game.
      final insight = buildWith(
        stats: statsWith({
          'cornhole1': gameNode(3, 30, 50),
          'twenty3': gameNode(3, 100, 100),
          'stormputt': gameNode(3, 100, 100),
          'cornholeXL': gameNode(3, 100, 100),
        }),
      );
      expect(insight.playerRate, closeTo(0.6, 1e-9));
    });

    test('a rung with no cornhole putts is inferred, not measured', () {
      // Plenty of cornhole history, but at 10m rather than the 7m played.
      final insight = buildWith(
        stats: statsWith({'cornhole1': gameNode(6, 40, 100)}),
      );
      expect(insight.baselineMeasured, isFalse);
      expect(insight.winProbability, greaterThan(0));
      expect(insight.winProbability, lessThan(1));
    });

    test('still quotes odds without history, but flags them as inferred', () {
      final insight = buildWith(stats: null);
      expect(insight.baselineMeasured, isFalse);
      expect(insight.winProbability, greaterThan(0));
      expect(insight.winProbability, lessThan(1));
      expect(insight.oddsLine, contains('sharpen the odds'));
    });

    test('calls the opponent hot or cold only past a full sigma', () {
      // Skill 0.5 over 16 putts: sd = 2, so 8±2 is steady and beyond is form.
      expect(buildWith(opponentHits: 8).opponentForm, OpponentForm.steady);
      expect(buildWith(opponentHits: 9).opponentForm, OpponentForm.steady);
      expect(buildWith(opponentHits: 13).opponentForm, OpponentForm.hot);
      expect(buildWith(opponentHits: 3).opponentForm, OpponentForm.cold);
    });
  });

  group('the copy', () {
    CornholeMatchInsight insight({
      bool won = true,
      double winProbability = 0.5,
      OpponentForm form = OpponentForm.steady,
      double opponentMatchRate = 0.5,
    }) {
      return CornholeMatchInsight(
        won: won,
        playerScore: won ? 11 : 7,
        opponentScore: won ? 7 : 11,
        opponentName: 'Sam',
        winProbability: winProbability,
        baselineMeasured: true,
        playerRate: 0.6,
        opponentSkillRate: 0.62,
        opponentMatchRate: opponentMatchRate,
        opponentForm: form,
      );
    }

    test('sizes the win to how unlikely it was', () {
      expect(insight(winProbability: 0.3).headline, 'Sensational');
      expect(insight(winProbability: 0.8).headline, 'Well earned');
      expect(insight(winProbability: 0.6).headline, 'Never in doubt');
      expect(insight(winProbability: 0.5).headline, 'You settled it');
    });

    test('sizes the loss the same way', () {
      expect(insight(won: false, winProbability: 0.85).headline, 'Off day');
      expect(
        insight(won: false, winProbability: 0.65).headline,
        'That one got away',
      );
      expect(insight(won: false, winProbability: 0.5).headline, 'Coin flip');
      expect(
        insight(won: false, winProbability: 0.2).headline,
        contains('another level'),
      );
    });

    test(
      'every headline is distinct, so the verdict always says something',
      () {
        final headlines = {
          for (final won in [true, false])
            for (final p in [0.2, 0.5, 0.6, 0.85])
              insight(won: won, winProbability: p).headline,
        };
        expect(headlines.length, 8);
      },
    );

    test('states the odds as a frequency', () {
      expect(
        insight(winProbability: 0.68).oddsLine,
        contains('68 of 100 times'),
      );
    });

    test('never claims certainty either way', () {
      expect(insight(winProbability: 0.999).winPercent, 99);
      expect(insight(winProbability: 0.001).winPercent, 1);
    });

    test('gives form a line only when it strayed', () {
      expect(insight().formLine, isNull);
      final hot = insight(form: OpponentForm.hot, opponentMatchRate: 0.81);
      expect(hot.formLine, contains('ran hot'));
      expect(hot.formLine, contains('81%'));
      expect(hot.formLine, contains('62%'));
      expect(
        insight(form: OpponentForm.cold, opponentMatchRate: 0.44).formLine,
        contains('off tonight'),
      );
    });
  });
}
