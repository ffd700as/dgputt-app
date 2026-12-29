import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// An event's node held in memory, behaving like the Realtime Database: empty
/// values aren't stored, maps counting from 0 come back as lists, and a
/// transaction is first run on null and then on the stored value.
class FakeEventDatabase {
  Object? _root;

  /// Runs once, right before the next transaction sees the stored value: what
  /// another phone manages to write in the meantime.
  void Function()? beforeNextTransaction;

  /// Throws when a write is turned down, as the rules would.
  void Function(String path, Object? value)? rules;

  /// True for a path the server never answers about, as without a connection.
  bool Function(String path)? unanswered;

  Future<void> _answer(String path) => unanswered?.call(path) ?? false
      ? Completer<void>().future
      : Future<void>.value();

  /// Writes wait for this, in line, as without a connection.
  Completer<void>? offline;

  /// Makes every `set` and `update` fail.
  bool failing = false;

  int _pushed = 0;

  /// Paths written to.
  final List<String> writes = <String>[];

  /// Changes are stored, but listeners hear nothing of them.
  bool silent = false;

  final StreamController<void> _changes = StreamController<void>.broadcast();

  DatabaseReference get ref => _FakeRef(this, '');

  Object? read(String path) {
    Object? node = _root;
    for (final String key in _keys(path)) {
      if (node is! Map) return null;
      node = node[key];
    }
    return _asRead(node);
  }

  void write(String path, Object? value) {
    writes.add(path);
    final List<String> keys = _keys(path);
    final Object? stored = _asStored(value);
    _root = keys.isEmpty ? stored : _asStored(_with(_root, keys, stored));
    if (!silent) _changes.add(null);
  }

  static Map<Object?, Object?> _with(
    Object? node,
    List<String> keys,
    Object? value,
  ) => <Object?, Object?>{
    if (node is Map) ...node,
    keys.first: keys.length == 1
        ? value
        : _with(node is Map ? node[keys.first] : null, keys.sublist(1), value),
  };

  static List<String> _keys(String path) =>
      path.split('/').where((String k) => k.isNotEmpty).toList();

  static Object? _asStored(Object? value) {
    final Map<Object?, Object?> map;
    if (value is Map) {
      if (value['.sv'] == 'timestamp') {
        return DateTime.now().millisecondsSinceEpoch;
      }
      map = value;
    } else if (value is List) {
      map = value.asMap();
    } else {
      return value;
    }
    final Map<Object?, Object?> out = <Object?, Object?>{};
    map.forEach((Object? k, Object? v) {
      final Object? stored = _asStored(v);
      if (stored != null) out['$k'] = stored;
    });
    return out.isEmpty ? null : out;
  }

  static Object? _asRead(Object? value) {
    if (value is! Map) return value;
    final List<int?> indexes = <int?>[
      for (final Object? k in value.keys) int.tryParse('$k'),
    ];
    if (!indexes.contains(null) &&
        indexes.toSet().containsAll(<int>[
          for (int i = 0; i < indexes.length; i++) i,
        ])) {
      return <Object?>[
        for (int i = 0; i < indexes.length; i++) _asRead(value['$i']),
      ];
    }
    return <Object?, Object?>{
      for (final MapEntry<Object?, Object?> e in value.entries)
        e.key: _asRead(e.value),
    };
  }
}

class _FakeRef extends Fake implements DatabaseReference {
  _FakeRef(this._db, this.path);

  final FakeEventDatabase _db;

  @override
  final String path;

  @override
  DatabaseReference child(String child) =>
      _FakeRef(_db, path.isEmpty ? child : '$path/$child');

  @override
  Future<DataSnapshot> get() async {
    await _db._answer(path);
    return _FakeSnapshot(_db.read(path));
  }

  @override
  Stream<DatabaseEvent> get onValue async* {
    yield _FakeDatabaseEvent(await get());
    await for (final void _ in _db._changes.stream) {
      yield _FakeDatabaseEvent(await get());
    }
  }

  @override
  Future<void> set(Object? value) async {
    if (_db.offline case final Completer<void> offline) await offline.future;
    if (_db.failing) throw StateError('Not saved');
    _db.write(path, value);
  }

  @override
  Future<void> update(Map<String, Object?> value) async {
    if (_db.failing) throw StateError('Not saved');
    for (final String k in value.keys) {
      await _db._answer('$path/$k');
    }
    // Last, so that writes go through in the order they were made.
    if (_db.offline case final Completer<void> offline) await offline.future;
    // All or nothing.
    value.forEach((String k, Object? v) => _db.rules?.call('$path/$k', v));
    value.forEach((String k, Object? v) => _db.write('$path/$k', v));
  }

  @override
  Future<void> remove() => set(null);

  @override
  DatabaseReference get root => _FakeRef(_db, '');

  @override
  DatabaseReference push() => child('push${_db._pushed++}');

  @override
  String? get key => path.split('/').last;

  @override
  Future<DatabaseEvent> once([
    DatabaseEventType eventType = DatabaseEventType.value,
  ]) async => _FakeDatabaseEvent(await get());

  @override
  Future<TransactionResult> runTransaction(
    TransactionHandler transactionHandler, {
    bool applyLocally = true,
  }) async {
    transactionHandler(null);
    final void Function()? other = _db.beforeNextTransaction;
    _db.beforeNextTransaction = null;
    other?.call();
    final Transaction result = transactionHandler(_db.read(path));
    if (!result.aborted) _db.write(path, result.value);
    return _FakeResult(!result.aborted, _FakeSnapshot(_db.read(path)));
  }
}

class _FakeSnapshot extends Fake implements DataSnapshot {
  _FakeSnapshot(this.value);

  @override
  final Object? value;

  @override
  bool get exists => value != null;
}

class _FakeResult extends Fake implements TransactionResult {
  _FakeResult(this.committed, this.snapshot);

  @override
  final bool committed;

  @override
  final DataSnapshot snapshot;
}

class _FakeDatabaseEvent extends Fake implements DatabaseEvent {
  _FakeDatabaseEvent(this.snapshot);

  @override
  final DataSnapshot snapshot;
}
