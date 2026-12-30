import 'dart:async';

import 'package:dgputt/api/techdisc_api.dart';
import 'package:dgputt/models/putt_check.dart';
import 'package:dgputt/services/putt_check/putt_check_service.dart';
import 'package:dgputt/services/putt_check/techdisc_token_store.dart';

/// Stands in for TechDisc: [arrive] is a throw reaching the cloud, [fail] an
/// error on the request that is waiting.
class FakeTechDisc implements TechDiscApi {
  static const int startTime = 1000;

  Object? timeError;
  final List<int> askedAfter = [];
  final List<String> tokens = [];
  Completer<TechDiscThrow?>? _pending;

  void arrive(TechDiscThrow data) => _take().complete(data);
  void timeOut() => _take().complete(null);
  void fail(Object error) => _take().completeError(error);

  Completer<TechDiscThrow?> _take() {
    final pending = _pending!;
    _pending = null;
    return pending;
  }

  @override
  Future<int> serverTime(String token) async {
    if (timeError != null) throw timeError!;
    return startTime;
  }

  @override
  Future<TechDiscThrow?> waitForThrow(String token, {required int afterTime}) {
    tokens.add(token);
    askedAfter.add(afterTime);
    return (_pending = Completer<TechDiscThrow?>()).future;
  }

  @override
  void close() {}
}

class FakeTokenStore implements TechDiscTokenStore {
  FakeTokenStore([this.token]);

  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async => token = value;

  @override
  Future<void> delete() async => token = null;
}

class FakePuttCheckService implements PuttCheckService {
  final Map<String, PuttCheckSession> stored = {};
  bool failNextSave = false;
  int _keys = 0;

  @override
  String newKey() => 'key${_keys++}';

  @override
  Future<void> save(String key, PuttCheckSession session) async {
    // As when the write gets through but the answer does not.
    stored[key] = session;
    if (failNextSave) {
      failNextSave = false;
      throw TimeoutException('no answer');
    }
  }

  @override
  Future<List<PuttCheckSession>> latest() async =>
      stored.values.toList().reversed.toList();
}

TechDiscThrow putt(int n, {double speed = 18, double? spin = 300}) =>
    TechDiscThrow(
      id: 't$n',
      throwTime: FakeTechDisc.startTime + n,
      speedMph: speed,
      spinRpm: spin,
      wobble: spin == null ? null : 5.2,
      noseAngle: spin == null ? null : 7.4,
      hyzerAngle: spin == null ? null : -3.1,
      launchAngle: spin == null ? null : 11.8,
    );
