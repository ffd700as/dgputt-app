// ignore_for_file: subtype_of_sealed_class
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/services/custom_game/custom_game_service.dart';
import 'package:dgputt/services/league/stations/format_config_service.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Json = Map<String, dynamic>;

/// Writes are stored, but the server never answers.
bool _offline = false;

/// One collection, whatever path is asked for.
class _Store extends Fake implements FirebaseFirestore {
  final _Collection items = _Collection();

  @override
  CollectionReference<_Json> collection(String path) => items;
}

class _Collection extends Fake implements CollectionReference<_Json> {
  final Map<String, _Json> docs = {};

  @override
  DocumentReference<_Json> doc([String? path]) =>
      _Doc(this, path ?? 'new${docs.length}');

  @override
  Future<DocumentReference<_Json>> add(_Json data) async {
    final ref = doc();
    await ref.set(data);
    return ref;
  }

  @override
  Future<QuerySnapshot<_Json>> get([GetOptions? options]) async =>
      _Result([for (final e in docs.entries) _Row(e.key, e.value)]);
}

class _Doc extends Fake implements DocumentReference<_Json> {
  _Doc(this.items, this.id);

  final _Collection items;

  @override
  final String id;

  Future<void> _answer() =>
      _offline ? Completer<void>().future : Future.value();

  @override
  CollectionReference<_Json> collection(String path) => items;

  @override
  Future<void> set(_Json data, [SetOptions? options]) {
    items.docs[id] = data;
    return _answer();
  }

  @override
  Future<void> delete() {
    items.docs.remove(id);
    return _answer();
  }
}

class _Result extends Fake implements QuerySnapshot<_Json> {
  _Result(this.docs);

  @override
  final List<QueryDocumentSnapshot<_Json>> docs;
}

class _Row extends Fake implements QueryDocumentSnapshot<_Json> {
  _Row(this.id, this._data);

  @override
  final String id;
  final _Json _data;

  @override
  _Json data() => _data;
}

void main() {
  final game = CustomGame.draft().withName('Garage ladder');
  late _Store store;
  late CustomGameService games;
  late FormatConfigService formats;

  setUp(() {
    store = _Store();
    games = CustomGameService(firestore: store);
    formats = FormatConfigService(firestore: store);
  });

  test('a created game is not among the station event formats', () async {
    await games.save('ada', game);
    expect(await formats.loadUserTemplates('ada'), isEmpty);

    // Not even its name is taken, and the game stays as it is.
    await formats.saveUserTemplate(
      uid: 'ada',
      name: 'Garage ladder',
      config: game.config.copyWith(rounds: 2),
    );
    final listed = await formats.loadUserTemplates('ada');
    expect(listed.single.name, 'Garage ladder');
    expect(store.items.docs, hasLength(2));
    expect(store.items.docs.values.where(isPracticeGame), hasLength(1));
  });

  test('two station event formats still need different names', () async {
    Future<void> save() => formats.saveUserTemplate(
      uid: 'ada',
      name: 'League night',
      config: game.config,
    );
    await save();
    await expectLater(save(), throwsStateError);
  });

  testWidgets('without a connection a game is saved and deleted anyway', (
    tester,
  ) async {
    _offline = true;
    addTearDown(() => _offline = false);
    CustomGame? saved;
    unawaited(games.save('ada', game).then((g) => saved = g));
    await tester.pump(const Duration(seconds: 6));
    expect(saved?.id, isNotNull);
    expect(store.items.docs.keys, [saved!.id]);

    bool deleted = false;
    unawaited(games.delete('ada', saved!.id!).then((_) => deleted = true));
    await tester.pump(const Duration(seconds: 6));
    expect(deleted, isTrue);
    expect(store.items.docs, isEmpty);
  });

  test('a write the server refuses fails', () async {
    await expectLater(
      CustomGameService.sentOrQueued(Future.error(StateError('refused'))),
      throwsStateError,
    );
  });
}
