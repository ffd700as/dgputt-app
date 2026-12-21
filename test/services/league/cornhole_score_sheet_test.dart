import 'package:dgputt/services/league/cornhole_score_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

CornholeScoreSheet _merge(
  CornholeScoreSheet stored,
  CornholeScoreSheet before,
  CornholeScoreSheet now,
) => CornholeScoreSheet.merge(stored: stored, before: before, now: now);

void main() {
  test('both phones keep their score in the same set', () {
    // The other phone saved a 2 that hasn't reached this one.
    final CornholeScoreSheet merged = _merge(
      const CornholeScoreSheet(<int?>[1, 2], <int?>[0]),
      const CornholeScoreSheet(<int?>[1], <int?>[0]),
      const CornholeScoreSheet(<int?>[1, null], <int?>[0, 1]),
    );
    expect(merged.sequence('player1'), <int>[1, 2]);
    expect(merged.sequence('player2'), <int>[0, 1]);
    expect(merged.score('player1'), 4);
    expect(merged.completedSets, 2);
    expect(merged.hasHalfSet, isFalse);
  });

  test('a score nobody here touched follows the database', () {
    final CornholeScoreSheet merged = _merge(
      const CornholeScoreSheet(<int?>[2], <int?>[0]),
      const CornholeScoreSheet(<int?>[1], <int?>[0]),
      const CornholeScoreSheet(<int?>[1], <int?>[1]),
    );
    expect(merged.sequence('player1'), <int>[2]);
    expect(merged.sequence('player2'), <int>[1]);
  });

  test('undo and deleting a set go through', () {
    const CornholeScoreSheet stored = CornholeScoreSheet(
      <int?>[1, 2],
      <int?>[0, 1],
    );
    final CornholeScoreSheet undone = _merge(
      stored,
      stored,
      const CornholeScoreSheet(<int?>[1, null], <int?>[0, 1]),
    );
    expect(undone.sequence('player1'), <int>[1]);
    expect(undone.hasHalfSet, isTrue);

    final CornholeScoreSheet deleted = _merge(
      stored,
      stored,
      const CornholeScoreSheet(<int?>[1], <int?>[0]),
    );
    expect(deleted.sequence('player1'), <int>[1]);
    expect(deleted.sequence('player2'), <int>[0]);
    expect(deleted.completedSets, 1);
  });

  test('an untouched trailing set changes nothing', () {
    const CornholeScoreSheet stored = CornholeScoreSheet(<int?>[1], <int?>[2]);
    final CornholeScoreSheet merged = _merge(
      stored,
      stored,
      const CornholeScoreSheet(<int?>[1, null], <int?>[2, null]),
    );
    expect(merged.sequence('player1'), <int>[1]);
    expect(merged.hasHalfSet, isFalse);
  });

  group('doubles', () {
    Map<String, dynamic> team(List<List<int>> members) => <String, dynamic>{
      'members': <Object?>[
        for (final List<int> m in members) <String, dynamic>{'sequences': m},
      ],
    };

    List<List<int>> written(
      CornholeScoreSheet sheet,
      String side,
      int members,
      int offset,
    ) => <List<int>>[
      for (int i = 0; i < members; i++)
        sheet.memberSequence(
          side,
          i,
          members: members,
          teamSize: 2,
          startingOffset: offset,
        ),
    ];

    for (final int offset in <int>[0, 1]) {
      test('teammates get their own sets back, starting with $offset', () {
        final CornholeScoreSheet sheet = CornholeScoreSheet.fromMatch(
          player1: team(<List<int>>[
            <int>[2, 1],
            <int>[0, 2],
          ]),
          player2: team(<List<int>>[
            <int>[1, 1],
            <int>[2, 0],
          ]),
          doubles: true,
          startingOffset: offset,
        );
        expect(
          sheet.sequence('player1'),
          offset == 0 ? <int>[2, 0, 1, 2] : <int>[0, 2, 2, 1],
        );
        expect(written(sheet, 'player1', 2, offset), <List<int>>[
          <int>[2, 1],
          <int>[0, 2],
        ]);
        expect(written(sheet, 'player2', 2, offset), <List<int>>[
          <int>[1, 1],
          <int>[2, 0],
        ]);
      });
    }

    test('someone alone throws every set', () {
      final CornholeScoreSheet sheet = CornholeScoreSheet.fromMatch(
        player1: team(<List<int>>[
          <int>[2, 1, 0, 1],
        ]),
        player2: team(<List<int>>[
          <int>[1, 1],
          <int>[2, 0],
        ]),
        doubles: true,
        startingOffset: 0,
      );
      expect(sheet.sequence('player1'), <int>[2, 1, 0, 1]);
      expect(written(sheet, 'player1', 1, 0), <List<int>>[
        <int>[2, 1, 0, 1],
      ]);
      expect(sheet.sequence('player2'), <int>[1, 2, 1, 0]);
    });
  });

  test('hits come back as a list, a map or a number', () {
    expect(CornholeScoreSheet.parseSequence(<Object?>[1, '2']), <int>[1, 2]);
    expect(
      CornholeScoreSheet.parseSequence(<Object?, Object?>{'1': 2, '0': 1}),
      <int>[1, 2],
    );
    expect(CornholeScoreSheet.parseSequence(2), <int>[2]);
    expect(CornholeScoreSheet.parseSequence(null), isEmpty);
  });
}
