import 'dart:async';

import 'package:dgputt/api/techdisc_api.dart';
import 'package:dgputt/models/putt_check.dart';
import 'package:dgputt/services/putt_check/putt_check_service.dart';
import 'package:dgputt/services/putt_check/techdisc_token_store.dart';
import 'package:flutter/foundation.dart';

enum PuttCheckStage { loading, connect, chooseDistance, putting, finished }

/// Runs one putt check: waits for each TechDisc throw, and pairs it with the
/// make or miss the player taps.
class PuttCheckProvider extends ChangeNotifier {
  PuttCheckProvider({
    required this._tokens,
    required this._service,
    TechDiscApi Function()? createApi,
    this._retryDelay = const Duration(seconds: 3),
  }) : _createApi = createApi ?? TechDiscApi.new;

  final TechDiscTokenStore _tokens;
  final PuttCheckService _service;
  final TechDiscApi Function() _createApi;
  final Duration _retryDelay;

  PuttCheckStage stage = PuttCheckStage.loading;

  /// Why the player is asked to connect again, or what went wrong.
  String? message;
  bool busy = false;
  bool saved = false;

  /// False while we cannot reach TechDisc and keep trying.
  bool online = true;

  List<PuttCheckSession> history = [];

  int? distanceIndex;
  final List<PuttCheckPutt> putts = [];

  /// Throws that still need a make or a miss, oldest first.
  final List<TechDiscThrow> waiting = [];

  DateTime _started = DateTime.now();
  String? _token;
  TechDiscApi? _api;

  /// True when a round is on hold because the token stopped working.
  bool _interrupted = false;

  /// Where this round is saved. Kept between tries, so a save that got through
  /// after all is written over and not stored twice.
  late String _saveKey;
  bool _disposed = false;

  /// Goes up each time listening starts or stops, so an old loop ends itself.
  int _run = 0;

  PuttCheckSession get session => PuttCheckSession(
    distanceIndex: distanceIndex!,
    date: _started,
    putts: List.unmodifiable(putts),
  );

  Future<void> load() async {
    try {
      _token = await _tokens.read();
    } catch (_) {
      // An unreadable token is as good as none: the player pastes a new one.
      _token = null;
    }
    stage = _token == null
        ? PuttCheckStage.connect
        : PuttCheckStage.chooseDistance;
    _notify();
    await _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      history = await _service.latest();
      _notify();
    } catch (_) {
      // Earlier putt checks are extra; a new one works without them.
    }
  }

  Future<void> connect(String pasted) async {
    final token = pasted.replaceAll(RegExp(r'\s'), '');
    if (token.isEmpty || busy) return;
    busy = true;
    message = null;
    _notify();
    final api = _createApi();
    try {
      await api.serverTime(token);
      await _tokens.write(token);
      _token = token;
      stage = _interrupted
          ? PuttCheckStage.putting
          : PuttCheckStage.chooseDistance;
      if (_interrupted) unawaited(_listen());
      _interrupted = false;
    } on TechDiscAuthException {
      message = 'TechDisc did not accept this token. Copy it again.';
    } catch (_) {
      message = 'Could not connect to TechDisc. Try again.';
    } finally {
      api.close();
      busy = false;
      _notify();
    }
  }

  Future<void> disconnect() async {
    _stopListening();
    await _tokens.delete();
    _token = null;
    _interrupted = false;
    message = null;
    stage = PuttCheckStage.connect;
    _notify();
  }

  void start(int index) {
    distanceIndex = index;
    putts.clear();
    waiting.clear();
    saved = false;
    message = null;
    _started = DateTime.now();
    _saveKey = _service.newKey();
    stage = PuttCheckStage.putting;
    _notify();
    unawaited(_listen());
  }

  /// Logs the oldest waiting throw. Without one, the putt is logged with no
  /// numbers.
  void log({required bool made}) {
    if (stage != PuttCheckStage.putting) return;
    putts.add(
      PuttCheckPutt(
        made: made,
        data: waiting.isEmpty ? null : waiting.removeAt(0),
      ),
    );
    if (putts.length == PuttCheckSession.length) {
      _stopListening();
      stage = PuttCheckStage.finished;
    }
    _notify();
  }

  /// Drops a throw that was not a putt, such as a warm-up.
  void skipThrow() {
    if (waiting.isEmpty) return;
    waiting.removeAt(0);
    _notify();
  }

  /// Takes back the last make or miss, and asks about that throw again.
  void undo() {
    if (putts.isEmpty || saved || busy) return;
    final data = putts.removeLast().data;
    if (data != null) waiting.insert(0, data);
    if (stage == PuttCheckStage.finished) {
      stage = PuttCheckStage.putting;
      unawaited(_listen());
    }
    _notify();
  }

  Future<void> save() async {
    if (busy || saved) return;
    busy = true;
    message = null;
    _notify();
    try {
      await _service.save(_saveKey, session);
      saved = true;
    } catch (_) {
      message = 'Could not save. Try again.';
    }
    busy = false;
    _notify();
    if (saved) await _loadHistory();
  }

  void backToStart() {
    _stopListening();
    message = null;
    stage = PuttCheckStage.chooseDistance;
    _notify();
  }

  Future<void> _listen() async {
    _stopListening();
    final run = _run;
    final api = _api = _createApi();
    bool active() => !_disposed && run == _run;

    int? cursor;
    while (active()) {
      try {
        // The time comes from TechDisc, since the phone's clock can be off.
        cursor ??= await api.serverTime(_token!);
        final next = await api.waitForThrow(_token!, afterTime: cursor);
        if (!active()) return;
        online = true;
        if (next != null) {
          cursor = next.throwTime;
          waiting.add(next);
        }
        _notify();
      } on TechDiscAuthException {
        if (!active()) return;
        // Tokens last 60 days. The round goes on once there is a new one.
        _stopListening();
        _interrupted = true;
        message =
            'Your TechDisc token no longer works. Paste a new one to go on.';
        stage = PuttCheckStage.connect;
        _notify();
      } on TechDiscCursorException {
        cursor = null;
        await Future<void>.delayed(_retryDelay);
      } catch (error) {
        if (!active()) return;
        online = false;
        _notify();
        await Future<void>.delayed(
          error is TechDiscException
              ? error.retryAfter ?? _retryDelay
              : _retryDelay,
        );
      }
    }
  }

  void _stopListening() {
    _run++;
    online = true;
    _api?.close();
    _api = null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopListening();
    super.dispose();
  }
}
