import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/services/league/cornhole_match_queue_service.dart';
import 'package:flutter_test/flutter_test.dart';

CornholeMatch m(
  int number,
  String p1,
  String p2, {
  int s1 = 0,
  int s2 = 0,
  bool finished = false,
  bool started = false,
  bool draw = false,
}) => CornholeMatch(
  id: 'm$number',
  number: number,
  finished: finished,
  started: started,
  draw: draw,
  player1: <String, dynamic>{
    'uid': p1,
    'displayName': p1.toUpperCase(),
    'score': s1,
    'winner': finished && s1 > s2,
  },
  player2: <String, dynamic>{
    'uid': p2,
    'displayName': p2.toUpperCase(),
    'score': s2,
    'winner': finished && s2 > s1,
  },
);

void main() {
  final List<CornholeMatch> round = <CornholeMatch>[
    m(6, 'k', 'l'),
    m(2, 'c', 'd'),
    m(7, 'z', 'BYE'),
    m(1, 'a', 'b'),
    m(5, 'i', 'j'),
    m(3, 'e', 'f'),
    m(4, 'g', 'h'),
  ];

  group('queue', () {
    test(
      'before anything starts, matches 1-4 are up next and the rest wait',
      () {
        final CornholeMatchQueue q = CornholeMatchQueueService.build(
          round,
          baskets: 4,
        );
        expect(q.inProgress, isEmpty);
        expect(q.ready.map((e) => e.number), <int>[1, 2, 3, 4]);
        expect(q.waiting.map((e) => e.number), <int>[5, 6]);
        expect(q.walkovers.map((e) => e.number), <int>[7]);
      },
    );

    test('in progress on top, finished at the bottom, freed basket moves the '
        'next match up', () {
      final CornholeMatchQueue q = CornholeMatchQueueService.build(
        <CornholeMatch>[
          m(1, 'a', 'b', s1: 11, s2: 4, finished: true),
          m(2, 'c', 'd', started: true),
          m(3, 'e', 'f', started: true),
          m(4, 'g', 'h', started: true),
          m(5, 'i', 'j', started: true),
          m(6, 'k', 'l'),
          m(7, 'n', 'o'),
        ],
        baskets: 4,
      );
      expect(q.inProgress.map((e) => e.number), <int>[2, 3, 4, 5]);
      expect(q.ready, isEmpty);
      expect(q.waiting.map((e) => e.number), <int>[6, 7]);
      expect(q.finished.map((e) => e.number), <int>[1]);
    });

    test('a finished match frees its basket for the next one', () {
      final CornholeMatchQueue q = CornholeMatchQueueService.build(
        <CornholeMatch>[
          m(1, 'a', 'b', s1: 11, s2: 4, finished: true),
          m(2, 'c', 'd', started: true),
          m(3, 'e', 'f'),
          m(4, 'g', 'h'),
        ],
        baskets: 2,
      );
      expect(q.onBaskets.map((e) => e.number), <int>[2, 3]);
      expect(q.waiting.map((e) => e.number), <int>[4]);
    });

    test('no basket count leaves nothing waiting', () {
      final CornholeMatchQueue q = CornholeMatchQueueService.build(round);
      expect(q.ready, hasLength(6));
      expect(q.waiting, isEmpty);
    });
  });

  group('describe', () {
    CornholeMatchQueue queueOf(List<CornholeMatch> ms, int? baskets) =>
        CornholeMatchQueueService.build(ms, baskets: baskets);

    String line(List<CornholeMatch> matches, String uid, {int? baskets}) {
      return CornholeMatchQueueService.describe(
        CornholeMatchQueueService.findMine(matches, uid)!,
        queueOf(matches, baskets),
      );
    }

    bool lifted(List<CornholeMatch> matches, String uid, {int? baskets}) {
      return CornholeMatchQueueService.liftToTop(
        CornholeMatchQueueService.findMine(matches, uid)!,
        queueOf(matches, baskets),
      );
    }

    test('before the match, a line with match and opponent', () {
      expect(lifted(round, 'd', baskets: 4), isFalse);
      expect(line(round, 'd', baskets: 4), 'Match 2 vs C, basket free');
      expect(line(round, 'd'), 'Match 2 vs C');
    });

    test('in progress, a line', () {
      final List<CornholeMatch> live = <CornholeMatch>[
        m(3, 'a', 'b', started: true),
      ];
      expect(lifted(live, 'a'), isFalse);
      expect(line(live, 'a'), 'Match 3 vs B, playing');
    });

    test('waiting, a line', () {
      expect(lifted(round, 'k', baskets: 4), isFalse);
      expect(line(round, 'k', baskets: 4), 'Match 6 vs L, waiting');
    });

    test('a finished match goes on top as a card', () {
      expect(
        lifted(<CornholeMatch>[
          m(1, 'a', 'b', s1: 11, s2: 7, finished: true),
        ], 'a'),
        isTrue,
      );
    });

    test('after a win, a loss and a draw', () {
      final CornholeMatch done = m(1, 'a', 'b', s1: 11, s2: 7, finished: true);
      expect(line(<CornholeMatch>[done], 'a'), 'Match 1 vs B, won 11-7');
      expect(line(<CornholeMatch>[done], 'b'), 'Match 1 vs A, lost 7-11');
      expect(
        line(<CornholeMatch>[
          m(1, 'a', 'b', s1: 11, s2: 11, finished: true, draw: true),
        ], 'a'),
        'Match 1 vs B, draw 11-11',
      );
    });

    test('a bye', () {
      expect(lifted(round, 'z'), isFalse);
      expect(line(round, 'z'), 'Bye this round');
    });

    test('not in the round', () {
      expect(CornholeMatchQueueService.findMine(round, 'nobody'), isNull);
    });
  });
}
