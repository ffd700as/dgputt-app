import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/services/league/cornhole_match_service.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_event_database.dart';

class _Context extends Fake implements BuildContext {}

/// All six stations played, with [hits] on each.
Round _played(int hits, {int stations = 6}) => Round(
  group: 1,
  puttsPerSequence: <int>[for (int i = 0; i < 6; i++) i < stations ? 6 : 0],
  hitsPerSequence: <int>[for (int i = 0; i < 6; i++) i < stations ? hits : 0],
);

Map<String, dynamic> _side(String uid, [List<String>? members]) =>
    <String, dynamic>{
      'uid': uid,
      'displayName': uid.isEmpty ? 'TBD' : uid,
      'score': 0,
      'winner': false,
      'members': <Map<String, dynamic>>[
        for (final String m in members ?? <String>[if (uid.isNotEmpty) uid])
          <String, dynamic>{'uid': m, 'displayName': m},
      ],
    };

Map<String, dynamic> _match(
  String id,
  Map<String, dynamic> side1,
  Map<String, dynamic> side2, {
  String? next,
  String? slot,
}) => <String, dynamic>{
  'id': id,
  'nextMatchId': next,
  'nextSlot': slot,
  'player1': side1,
  'player2': side2,
  'finished': false,
  'started': true,
};

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  late FakeEventDatabase db;

  setUp(() {
    db = FakeEventDatabase()
      ..write('matches', <String, dynamic>{
        '0': <String, dynamic>{
          'm-A01': _match(
            'm-A01',
            _side('Ada'),
            _side('Bo'),
            next: 'm-B01',
            slot: 'A',
          ),
          'm-A02': _match(
            'm-A02',
            _side('Cy'),
            _side('Di'),
            next: 'm-B01',
            slot: 'B',
          ),
        },
        '1': <String, dynamic>{'m-B01': _match('m-B01', _side(''), _side(''))},
      });
  });

  /// Brings [phone] up to date with the database.
  void refresh(LeagueEventProvider phone) {
    phone.matchesPerRound = CornholeMatchService(eventRef: db.ref)
        .parseMatches(db.read('matches'));
  }

  LeagueEventProvider phone({
    List<String> uids = const <String>['Ada', 'Bo', 'Cy', 'Di'],
    bool doubles = false,
    bool td = false,
    bool statistics = false,
  }) {
    final List<LeaguePlayer> players = <LeaguePlayer>[
      for (final String uid in uids)
        LeaguePlayer(
          uid: uid,
          displayName: uid,
          checkedIn: true,
          checkedOut: false,
          // Dummies have no statistics.
          isDummy: !statistics,
          rounds: <Round>[Round(group: 1), Round(group: 1)],
        ),
    ];
    final LeagueEventProvider out = LeagueEventProvider()
      ..eventRef = db.ref
      ..eventType = EventType.bracket
      ..eventFormat = EventFormat.stormputt
      ..playerMode = doubles ? PlayerMode.doubles : PlayerMode.singles
      ..activeEvent = LeagueEvent(
        id: 'e',
        title: 'Bracket',
        format: EventFormat.stormputt,
      )
      ..players = players
      ..checkedInPlayers = players
      ..adminRegisterScoreView = td;
    refresh(out);
    return out;
  }

  Future<void> score(
    LeagueEventProvider phone,
    String uid,
    Round round, {
    int roundIndex = 0,
  }) => phone.updateBracketMatchDraftForPlayer(
    uid: uid,
    round: round,
    roundIndex: roundIndex,
  );

  Future<List<String>> confirm(
    LeagueEventProvider phone,
    List<String> uids, {
    int roundIndex = 0,
  }) => phone
      .finishAndSaveRoundsForPlayers(
        <LeaguePlayer>[
          for (final LeaguePlayer p in phone.players)
            if (uids.contains(p.uid)) p,
        ],
        _Context(),
        roundIndex,
      )
      .then((r) => r.notSaved);

  int? scoreOf(String path) =>
      ((db.read(path) as Map?)?['score'] as num?)?.toInt();
  Object? field(String path) => db.read(path);

  test('two phones scoring the same match keep both scores', () async {
    final LeagueEventProvider ada = phone();
    final LeagueEventProvider bo = phone();

    await score(ada, 'Ada', _played(4));
    // Bo's phone hasn't heard of Ada's score.
    await score(bo, 'Bo', _played(2));

    expect(scoreOf('matches/0/m-A01/player1'), 24);
    expect(scoreOf('matches/0/m-A01/player2'), 12);
  });

  test('doubles partners scoring at once keep both scores', () async {
    db.write('matches', <String, dynamic>{
      '0': <String, dynamic>{
        'm-A01': _match(
          'm-A01',
          _side('p1', <String>['Ada', 'Bo']),
          _side('p2', <String>['Cy', 'Di']),
        ),
      },
    });
    final LeagueEventProvider ada = phone(doubles: true);
    final LeagueEventProvider bo = phone(doubles: true);

    await score(ada, 'Ada', _played(4));
    await score(bo, 'Bo', _played(2));

    expect(scoreOf('matches/0/m-A01/player1'), 36);
    expect(scoreOf('matches/0/m-A01/player1/members/0'), 24);
    expect(scoreOf('matches/0/m-A01/player1/members/1'), 12);
  });

  test('nobody goes through before Confirm', () async {
    final LeagueEventProvider ada = phone();
    await score(ada, 'Ada', _played(4));
    await score(ada, 'Bo', _played(2));

    expect(field('matches/0/m-A01/finished'), false);
    expect(field('matches/1/m-B01/player1/uid') ?? '', '');

    // The last putt was mistyped: Bo won.
    refresh(ada);
    await score(ada, 'Bo', _played(5));
    expect(await confirm(ada, <String>['Ada', 'Bo']), isEmpty);

    expect(field('matches/0/m-A01/finished'), true);
    expect(field('matches/0/m-A01/winnerId'), 'Bo');
    expect(field('matches/1/m-B01/player1/uid'), 'Bo');
  });

  test('Confirm goes by the stored scores, not the phone\'s copy', () async {
    final LeagueEventProvider ada = phone();
    final LeagueEventProvider bo = phone();
    await score(ada, 'Ada', _played(4));
    await score(ada, 'Bo', _played(2));
    refresh(ada);
    await score(bo, 'Bo', _played(5));

    expect(await confirm(ada, <String>['Ada', 'Bo']), isEmpty);

    expect(scoreOf('matches/0/m-A01/player2'), 30);
    expect(field('matches/1/m-B01/player1/uid'), 'Bo');
  });

  test('Confirm is turned down while the stored match is open', () async {
    final LeagueEventProvider ada = phone();
    await score(ada, 'Ada', _played(4));
    await score(ada, 'Bo', _played(2, stations: 5));

    expect(await confirm(ada, <String>['Ada', 'Bo']), <String>['Ada', 'Bo']);

    expect(field('matches/0/m-A01/finished'), false);
    expect(field('matches/1/m-B01/player1/uid') ?? '', '');
  });

  test(
    'a late score can\'t change a confirmed match, but the TD can',
    () async {
      final LeagueEventProvider ada = phone();
      final LeagueEventProvider bo = phone();
      await score(ada, 'Ada', _played(4));
      await score(ada, 'Bo', _played(2));
      await confirm(ada, <String>['Ada', 'Bo']);

      await score(bo, 'Bo', _played(5));
      expect(scoreOf('matches/0/m-A01/player2'), 12);
      expect(field('matches/1/m-B01/player1/uid'), 'Ada');

      await score(phone(td: true), 'Bo', _played(5));
      expect(scoreOf('matches/0/m-A01/player2'), 30);
      expect(field('matches/0/m-A01/winnerId'), 'Bo');
      expect(field('matches/1/m-B01/player1/uid'), 'Bo');
    },
  );

  test('confirming again keeps scores already in the next match', () async {
    final LeagueEventProvider ada = phone();
    final LeagueEventProvider bo = phone();
    await score(ada, 'Ada', _played(4));
    await score(ada, 'Bo', _played(2));
    await score(ada, 'Cy', _played(4));
    await score(ada, 'Di', _played(2));
    await confirm(ada, <String>['Ada', 'Bo']);
    await confirm(ada, <String>['Cy', 'Di']);
    refresh(ada);
    await score(ada, 'Ada', _played(3), roundIndex: 1);

    expect(await confirm(bo, <String>['Ada', 'Bo']), isEmpty);

    expect(scoreOf('matches/1/m-B01/player1'), 18);
    expect(field('matches/1/m-B01/player2/uid'), 'Cy');
  });

  test('a corrected winner leaves the next opponent\'s score alone', () async {
    final LeagueEventProvider ada = phone();
    await score(ada, 'Ada', _played(4));
    await score(ada, 'Bo', _played(2));
    await score(ada, 'Cy', _played(4));
    await score(ada, 'Di', _played(2));
    await confirm(ada, <String>['Ada', 'Bo']);
    await confirm(ada, <String>['Cy', 'Di']);
    refresh(ada);
    await score(ada, 'Cy', _played(5), roundIndex: 1);

    await score(phone(td: true), 'Bo', _played(5));
    refresh(ada);
    await score(ada, 'Bo', _played(1), roundIndex: 1);

    expect(scoreOf('matches/1/m-B01/player2'), 30);
    expect(await confirm(ada, <String>['Bo', 'Cy'], roundIndex: 1), isEmpty);
    expect(field('matches/1/m-B01/winnerId'), 'Cy');
  });

  test('both players get the round in their statistics, once', () async {
    final LeagueEventProvider ada = phone(statistics: true);
    final LeagueEventProvider bo = phone(statistics: true);
    await score(ada, 'Ada', _played(4));
    await score(ada, 'Bo', _played(2));

    expect(
      await Future.wait(<Future<List<String>>>[
        confirm(ada, <String>['Ada', 'Bo']),
        confirm(bo, <String>['Ada', 'Bo']),
      ]),
      <List<String>>[<String>[], <String>[]],
    );

    final Map<Object?, Object?> saved = field('_dgputt2/Ada')! as Map;
    final Map<Object?, Object?> round = saved.values.single! as Map;
    expect(round['game'], 'stormputt');
    expect(round['score'], 24);
    expect(round['putts'], 36);
    expect(round['tags'], <String>['League']);
    expect((field('_dgputt2/Bo')! as Map).length, 1);
    expect((field('_dgputt2/_rounds')! as Map).length, 2);
    expect(field('statsSaved/0/m-A01/Ada'), true);
  });

  test(
    'a match with missing statistics says so until they are saved',
    () async {
      final LeagueEventProvider ada = phone(statistics: true);
      await score(ada, 'Ada', _played(4));
      await score(ada, 'Bo', _played(2));
      db.rules = (String path, Object? _) {
        if (path.contains('_dgputt2/Bo')) throw StateError('offline');
      };
      expect(await confirm(ada, <String>['Ada', 'Bo']), <String>['Bo']);
      refresh(ada);
      expect(ada.matchesPerRound[0]!.first.statsPending, true);

      db.rules = null;
      // The app was closed in the meantime: the TD confirms instead.
      final LeagueEventProvider td = phone(statistics: true, td: true);
      expect(await confirm(td, <String>['Ada', 'Bo']), isEmpty);
      refresh(td);
      expect(td.matchesPerRound[0]!.first.statsPending, false);
      expect((field('_dgputt2/Ada')! as Map).length, 1);
      expect((field('_dgputt2/Bo')! as Map).length, 1);
    },
  );

  testWidgets('a connection lost after Confirm still saves the statistics', (
    tester,
  ) async {
    final LeagueEventProvider ada = phone(statistics: true);
    await score(ada, 'Ada', _played(4));
    await score(ada, 'Bo', _played(2));
    // The players' own rounds are cleared right after the match is stored.
    db.unanswered = (String path) => path.contains('_players/');

    List<String>? notSaved;
    confirm(ada, <String>['Ada', 'Bo']).then((List<String> r) => notSaved = r);
    await tester.pump(const Duration(minutes: 1));

    expect(notSaved, <String>['Ada', 'Bo']);
    expect(field('matches/0/m-A01/finished'), true);
    expect((field('_dgputt2/Ada')! as Map).length, 1);

    db.unanswered = null;
    expect(await confirm(ada, <String>['Ada', 'Bo']), isEmpty);
    expect(field('matches/1/m-B01/player1/uid'), 'Ada');
    expect((field('_dgputt2/Ada')! as Map).length, 1);
  });

  test('moving a winner on never writes other matches', () async {
    final LeagueEventProvider ada = phone();
    db
      ..write('matches/0/m-A01/finished', true)
      ..write('matches/0/m-A01/player1/winner', true)
      ..writes.clear()
      // Scored on another phone after this one read the matches.
      ..beforeNextTransaction = () {
        db.write('matches/0/m-A02/player1/score', 7);
      };

    await ada.syncBracketProgressionFromMatches();

    expect(field('matches/1/m-B01/player1/uid'), 'Ada');
    expect(scoreOf('matches/0/m-A02/player1'), 7);

    // Everyone in place: nothing more to write.
    await ada.syncBracketProgressionFromMatches();
    db.writes.clear();
    await ada.syncBracketProgressionFromMatches();
    expect(db.writes, isEmpty);
  });
}
