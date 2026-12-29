import 'dart:convert';
import 'dart:io';

import 'package:dgputt/models/battle_record.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_event_database.dart';

void main() {
  late FakeEventDatabase database;
  late PuttingLabService service;
  final Object? catalogJson = jsonDecode(
    File('tool/putter_catalog.json').readAsStringSync(),
  );

  setUp(() {
    database = FakeEventDatabase()..write('_putterCatalog', catalogJson);
    service = PuttingLabService(uid: 'me', root: database.ref);
  });

  group('catalog', () {
    test('every mold has a maker and named plastics', () async {
      final PutterCatalog catalog = await service.fetchCatalog();
      expect(catalog.molds.length, greaterThan(200));
      for (final PutterMold mold in catalog.molds.values) {
        expect(mold.maker, isNotEmpty, reason: mold.id);
        expect(mold.plasticIds, isNotEmpty, reason: mold.id);
        expect(mold.plasticIds.every(catalog.plastics.containsKey), isTrue);
      }
    });

    test('search takes mold and maker, common molds first', () async {
      final PutterCatalog catalog = await service.fetchCatalog();
      expect(catalog.search('luna').first.name, 'Luna');
      expect(catalog.search('disc jud').first.name, 'Judge');
      expect(catalog.search('').first.popularity, 'A');
      expect(catalog.search('').length, catalog.molds.length);
      expect(catalog.search('no such putter'), isEmpty);
    });

    test('an empty node is an empty catalog', () {
      expect(PutterCatalog.fromJson(null).isEmpty, isTrue);
    });
  });

  test('a saved putter comes back with its names', () async {
    final PutterCatalog catalog = await service.fetchCatalog();
    expect(await service.fetchPutters(catalog), isEmpty);
    database.write('_putters/me/p1', {
      'mold': 'discraft-luna',
      'plastic': 'discraft-jawbreaker',
      'createdAt': 2,
      'retiredAt': 3,
    });
    database.write('_putters/me/p0', {
      'mold': 'gone',
      'plastic': 'gone-too',
      'createdAt': 1,
    });
    final List<Putter> putters = await service.fetchPutters(catalog);
    expect(putters.map((Putter p) => p.name), [
      'gone gone-too',
      'Luna Jawbreaker',
    ]);
    expect(putters.last.retired, isTrue);

    await service.bringBack('p1');
    expect((await service.fetchPutters(catalog)).last.retired, isFalse);
  });

  test('adding a putter stores mold and plastic for this player', () async {
    final String id = service.newPutterKey();
    await service.addPutter(
      id,
      moldId: 'discraft-luna',
      plasticId: 'discraft-jawbreaker',
    );
    expect(database.read('_putters/me/$id/mold'), 'discraft-luna');
    expect(database.read('_putters/me/$id/plastic'), 'discraft-jawbreaker');
  });

  group('saving a battle', () {
    PutterBattle played({required bool countInProgress}) =>
        PutterBattle(
            putterIds: ['a', 'b', 'c'],
            distanceIndex: 4,
            plannedRounds: 20,
            expectedRate: 0.7,
            countInProgress: countInProgress,
          )
          ..tapOn('b')
          ..saveRound()
          ..saveRound();

    test('stores totals, once per key', () async {
      final PutterBattle battle = played(countInProgress: false);
      final String key = service.newBattleKey();
      await service.saveBattle(key, battle);
      await service.saveBattle(key, battle);

      final Map battles = database.read('_puttLab/me/battles')! as Map;
      expect(battles.keys, [key]);
      expect((battles[key] as Map)..remove('finishedAt'), {
        'distanceIndex': 4,
        'plannedRounds': 20,
        'rounds': 2,
        'putters': {'a': 2, 'b': 1, 'c': 2},
      });
      expect(database.read('_dgputt2'), isNull);
    });

    test('counts only the putts taken, without the putters', () async {
      final String key = service.newBattleKey();
      await service.saveBattle(key, played(countInProgress: true));

      expect(database.read('_puttLab/me/battles/$key'), isNotNull);
      final Map round = database.read('_dgputt2/me/$key')! as Map;
      expect(database.read('_dgputt2/_rounds/$key'), {...round, 'user': 'me'});
      expect(
        DateTime.parse(round['dateTimeUtc'] as String)
            .isAtSameMomentAs(DateTime.parse(round['dateTime'] as String)),
        isTrue,
      );
      expect(
        round
          ..remove('dateTime')
          ..remove('dateTimeUtc'),
        {
          'game': 'puttinglab',
          'score': 5,
          'putts': 6,
          'hits': 5,
          'puttsPerDst': [0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0],
          'hitsPerDst': [0, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0],
        },
      );
    });

    test('one between stances comes back with their names', () async {
      final PutterBattle battle = PutterBattle(
        putterIds: ['A', 'B'],
        distanceIndex: 4,
        plannedRounds: 20,
        expectedRate: 0.7,
        countInProgress: false,
        puttsEach: 5,
        parameter: LabParameter.stance,
        names: const {'A': 'Straddle', 'B': 'Knee'},
      );
      [4, 3].forEach(battle.addSet);
      await service.saveBattle('b1', battle);
      final BattleRecord saved = (await service.fetchLab()).battles.single;
      expect(saved.parameter, LabParameter.stance);
      expect(saved.names, {'A': 'Straddle', 'B': 'Knee'});
      expect(saved.hits, {'A': 4, 'B': 3});
      expect(saved.putts, 5);

      // On the phone too, while it is under way.
      final PutterBattle kept = PutterBattle.fromJson(
        jsonDecode(jsonEncode(battle.toJson())),
      )!;
      expect(kept.parameter, LabParameter.stance);
      expect(kept.names, battle.names);
    });

    test('is done when an earlier try went through after all', () async {
      final PutterBattle battle = played(countInProgress: true);
      final String key = service.newBattleKey();
      await service.saveBattle(key, battle);
      final int writes = database.writes.length;
      database.rules = (String path, _) {
        if (path.contains('_dgputt2') && database.read(path) != null) {
          throw StateError('permission-denied');
        }
      };
      await service.saveBattle(key, battle);
      expect(database.writes.length, writes);
    });

    test('fails when nothing was saved', () async {
      database.failing = true;
      await expectLater(
        service.saveBattle(
          service.newBattleKey(),
          played(countInProgress: true),
        ),
        throwsStateError,
      );
    });
  });
}
