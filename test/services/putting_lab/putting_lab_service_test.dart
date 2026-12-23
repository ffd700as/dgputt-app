import 'dart:convert';
import 'dart:io';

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
    final String id = await service.addPutter(
      moldId: 'discraft-luna',
      plasticId: 'discraft-jawbreaker',
    );
    expect(database.read('_putters/me/$id/mold'), 'discraft-luna');
    expect(database.read('_putters/me/$id/plastic'), 'discraft-jawbreaker');
  });

  test('a battle is stored as totals, once per key', () async {
    final battle = PutterBattle(
      putterIds: ['a', 'b', 'c'],
      distanceIndex: 4,
      plannedRounds: 20,
      expectedRate: 0.7,
    );
    battle
      ..toggle('b')
      ..saveRound()
      ..saveRound();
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
  });
}
