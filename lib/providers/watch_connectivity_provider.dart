import 'dart:async';

import 'package:dgputt/models/round.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:dgputt/services/data/save_round.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_connectivity/watch_connectivity.dart';

/// Service that manages communication between the Flutter app and the watchOS app.
///
/// Responsibilities:
/// - Send game configuration to watch via updateApplicationContext
/// - Receive live score updates from watch via messageStream
/// - Receive final round results from watch (queued on the watch, delivered
///   via message when reachable and via applicationContext otherwise)
/// - Acknowledge processed rounds back to the watch so its queue is pruned
/// - Save completed watch rounds to Firebase
class WatchConnectivityProvider extends ChangeNotifier {
  static const _processedRoundsKey = 'watchProcessedRounds';
  static const _maxTrackedRounds = 50;

  final WatchConnectivity _watch = WatchConnectivity();

  // Round IDs that have been saved. Persisted so a phone app restart does
  // not re-save rounds still present in the watch's queue or context.
  List<String> _processedRounds = [];
  Future<void>? _ready;

  StreamSubscription<Map<String, dynamic>>? _messageSubscription;
  StreamSubscription<Map<String, dynamic>>? _contextSubscription;
  StreamSubscription<User?>? _authSubscription;

  // Last sent game config, user state and round stats, merged into every
  // context update.
  Map<String, dynamic>? _activeConfig;
  Object? _activeConfigOwner;
  Map<String, dynamic>? _userState;
  String? _userStateSignature;
  Map<String, dynamic>? _roundStats;

  // Current live state from watch
  Map<String, dynamic>? _liveState;
  Map<String, dynamic>? get liveState => _liveState;

  // Whether a watch round is currently active
  bool _isWatchRoundActive = false;
  bool get isWatchRoundActive => _isWatchRoundActive;

  bool _isDisposed = false;
  bool _notificationScheduled = false;

  // Stream controller for live score updates (game screens listen to this)
  final _scoreController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get scoreStream => _scoreController.stream;

  // Stream controller for round completion events
  final _roundCompleteController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get roundCompleteStream =>
      _roundCompleteController.stream;

  void initialize() {
    _ready = _loadProcessedRounds();
    _messageSubscription = _watch.messageStream.listen(_handleMessage);
    _contextSubscription = _watch.contextStream.listen(_handleContext);

    // Process contexts that arrived while the phone app was closed
    // (e.g. a round finished on the watch with the phone in a pocket).
    _watch.receivedApplicationContexts
        .then((contexts) {
          for (final context in contexts) {
            _handleContext(Map<String, dynamic>.from(context));
          }
        })
        .catchError((Object e) {
          debugPrint('WatchConnectivityProvider: Failed to read contexts: $e');
        });

    // Keep the watch informed when the user logs in or out, so the
    // standalone start screen is only offered to logged-in users.
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      final loggedIn = user != null;
      if (_userState != null && _userState!['loggedIn'] != loggedIn) {
        _userState!['loggedIn'] = loggedIn;
        _userStateSignature = _userState.toString();
        _pushContext();
      }
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    _messageSubscription?.cancel();
    _contextSubscription?.cancel();
    _authSubscription?.cancel();
    _scoreController.close();
    _roundCompleteController.close();
    super.dispose();
  }

  /// Watch callbacks can arrive while Flutter is building or disposing a
  /// route. Defer provider notifications until the tree is unlocked so the
  /// inherited provider scope is not marked dirty during a locked phase.
  void _notifyListenersSafely() {
    if (_isDisposed) return;

    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      notifyListeners();
      return;
    }

    if (_notificationScheduled) return;
    _notificationScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _notificationScheduled = false;
      if (!_isDisposed) notifyListeners();
    });
  }

  Future<void> _loadProcessedRounds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _processedRounds = prefs.getStringList(_processedRoundsKey) ?? [];
    } catch (e) {
      debugPrint('WatchConnectivityProvider: Failed to load rounds: $e');
    }
  }

  Future<void> _persistProcessedRounds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_processedRoundsKey, _processedRounds);
    } catch (e) {
      debugPrint('WatchConnectivityProvider: Failed to persist rounds: $e');
    }
  }

  /// Check if a watch is paired and the watch app is installed.
  Future<bool> get isWatchAvailable async {
    final supported = await _watch.isSupported;
    if (!supported) return false;
    final paired = await _watch.isPaired;
    return paired;
  }

  /// Send game configuration to the watch.
  ///
  /// Called when a game screen opens (or after distance is chosen for Fifty).
  /// Round stats (avg/PB) are fetched asynchronously and pushed separately.
  Future<void> sendGameConfig(
    Map<String, dynamic> config, {
    Object? owner,
  }) async {
    _activeConfig = config;
    _activeConfigOwner = owner;
    await _pushContext();
    if (!identical(_activeConfig, config) ||
        !identical(_activeConfigOwner, owner)) {
      return;
    }

    final statsKey = _statsKeyFromConfig(config);
    if (statsKey != null) {
      _sendRoundStats(statsKey, expectedConfig: config, owner: owner);
    }
  }

  /// Clear the active game config (e.g., when user leaves the game screen).
  Future<void> clearGameConfig({Object? owner}) async {
    if (owner != null && !identical(owner, _activeConfigOwner)) return;
    _isWatchRoundActive = false;
    _liveState = null;
    _activeConfig = null;
    _activeConfigOwner = null;
    _roundStats = null;
    _notifyListenersSafely();
    await _pushContext();
  }

  /// The statsPerGame key for a game config (e.g. 'stormputt', 'fifty4',
  /// 'jyly'/'jylylong'), or null for games without stats support.
  String? _statsKeyFromConfig(Map<String, dynamic> config) {
    switch (config['game']) {
      case 'stormputt':
        return 'stormputt';
      case 'twenty':
        return 'twenty${config['dstIndex'] ?? 0}';
      case 'fifty':
        return 'fifty${config['dstIndex'] ?? 0}';
      case 'jyly':
        return (config['dstIndex'] ?? 0) == 0 ? 'jyly' : 'jylylong';
      case 'froysa':
        return 'froysa';
      case 'hundred':
        return 'hundred${config['dstIndex'] ?? 0}';
      default:
        return null;
    }
  }

  /// Fetch career stats for the game and push them to the watch, so it can
  /// show avg/PB markers on its progress page.
  Future<void> _sendRoundStats(
    String statsKey, {
    Map<String, dynamic>? expectedConfig,
    Object? owner,
  }) async {
    try {
      final event = await DbService().fetchTotalGameData(statsKey);
      if (expectedConfig != null &&
          (!identical(_activeConfig, expectedConfig) ||
              !identical(_activeConfigOwner, owner))) {
        return;
      }
      final data = event.snapshot.value as Map?;
      if (data == null) return;

      final hits = (data['hits'] as num?)?.toDouble() ?? 0;
      final putts = (data['putts'] as num?)?.toDouble() ?? 0;
      final score = (data['score'] as num?)?.toDouble() ?? 0;
      final rounds = (data['rounds'] as num?)?.toDouble() ?? 0;
      final pb = (data['pb'] as num?)?.toInt() ?? 0;

      // Average expressed as an expected final score, mirroring GameData:
      // hit rate × total putts for hit games, avg round score for JYLY.
      double avgScore;
      if (statsKey == 'stormputt') {
        avgScore = putts > 0 ? (hits / putts) * 36 : 0;
      } else if (statsKey.startsWith('twenty')) {
        avgScore = putts > 0 ? (hits / putts) * 20 : 0;
      } else if (statsKey.startsWith('fifty')) {
        avgScore = putts > 0 ? (hits / putts) * 50 : 0;
      } else if (statsKey == 'froysa') {
        avgScore = putts > 0 ? (hits / putts) * 100 : 0;
      } else if (statsKey.startsWith('hundred')) {
        // Hundred: average putts used per round (lower is better)
        avgScore = rounds > 0 ? putts / rounds : 0;
      } else {
        avgScore = rounds > 0 ? score / rounds : 0;
      }

      _roundStats = {'statsKey': statsKey, 'avgScore': avgScore, 'pbScore': pb};
      await _pushContext();
    } catch (e) {
      debugPrint('WatchConnectivityProvider: Failed to fetch stats: $e');
    }
  }

  /// Sync login/entitlement state and distance lists to the watch, so it can
  /// offer starting a round on its own with the same access rules as the app.
  ///
  /// Safe to call on every build: no-ops when nothing changed.
  Future<void> syncUserState({
    required bool loggedIn,
    required bool fullAccess,
    required List<String> dstNormal,
    required List<String> dstLong,
    required List<String> dstFull,
    List<Map<String, String>> tags = const [],
  }) async {
    final state = <String, dynamic>{
      'loggedIn': loggedIn,
      'fullAccess': fullAccess,
      'dstNormal': dstNormal,
      'dstLong': dstLong,
      'dstFull': dstFull,
      'tags': tags,
    };
    final signature = state.toString();
    if (signature == _userStateSignature) return;
    _userState = state;
    _userStateSignature = signature;
    await _pushContext();
  }

  /// Push the current context (active config or clear) merged with user
  /// state, round stats and acks for processed rounds (so the watch can
  /// prune its result queue).
  Future<void> _pushContext() async {
    try {
      await _watch.updateApplicationContext({
        if (_activeConfig != null) ..._activeConfig!,
        'type': _activeConfig != null ? 'config' : 'clear',
        if (_userState != null) 'userState': _userState,
        if (_roundStats != null) 'roundStats': _roundStats,
        'ackedRounds': _processedRounds,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (e) {
      debugPrint('WatchConnectivityProvider: Failed to send context: $e');
    }
  }

  /// Handle live score messages from the watch (sendMessage).
  void _handleMessage(Map<String, dynamic> message) {
    final type = message['type'] as String?;

    if (type == 'scoreUpdate') {
      _isWatchRoundActive = true;
      _liveState = message;
      _scoreController.add(message);
      _notifyListenersSafely();
    } else if (type == 'roundStarted') {
      _isWatchRoundActive = true;
      _liveState = message;
      _notifyListenersSafely();
      // Watch-initiated rounds ask for stats via the start message
      final statsKey = message['statsKey'] as String?;
      if (statsKey != null) {
        _sendRoundStats(statsKey);
      }
    } else if (type == 'roundCancelled') {
      _isWatchRoundActive = false;
      _liveState = null;
      _notifyListenersSafely();
    } else if (type == 'results') {
      _handlePendingResults(message);
    }
  }

  /// Handle application context from the watch (final results).
  void _handleContext(Map<String, dynamic> context) {
    final type = context['type'] as String?;

    if (type == 'result') {
      // Legacy single-result payload
      _handleRoundResult(context);
    } else if (type == 'results') {
      _handlePendingResults(context);
    }
  }

  /// Process the watch's queue of unacknowledged results.
  void _handlePendingResults(Map<String, dynamic> payload) {
    final pending = payload['pending'];
    if (pending is! List) return;
    for (final result in pending) {
      if (result is Map) {
        _handleRoundResult(Map<String, dynamic>.from(result));
      }
    }
  }

  /// Process a completed round from the watch and save to Firebase.
  Future<void> _handleRoundResult(Map<String, dynamic> result) async {
    final roundId = result['roundId'] as String?;
    if (roundId == null) return;

    // Wait for the persisted dedup list before deciding anything
    await _ready;

    // Deduplicate
    if (_processedRounds.contains(roundId)) return;
    _processedRounds.add(roundId);
    while (_processedRounds.length > _maxTrackedRounds) {
      _processedRounds.removeAt(0);
    }

    _isWatchRoundActive = false;
    _liveState = null;
    _notifyListenersSafely();

    // Notify listeners (game screen can show success)
    _roundCompleteController.add(result);

    // Save to Firebase
    final saved = await _saveWatchRound(result);
    if (!saved) {
      // Allow a retry on a later delivery of the same result
      // (e.g. the user was logged out when it arrived).
      _processedRounds.remove(roundId);
      return;
    }

    await _persistProcessedRounds();
    // Push acks so the watch can prune its queue
    await _pushContext();
  }

  /// Save a watch round to Firebase without requiring BuildContext.
  Future<bool> _saveWatchRound(Map<String, dynamic> result) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return false;

    final round = Round(
      date: DateTime.now(),
      score: result['score'] as int?,
      game: result['game'] as String?,
      dst: result['dst'] as String? ?? '',
      putts: result['putts'] as int?,
      hits: result['hits'] as int?,
      misses:
          (result['putts'] as int?) != null && (result['hits'] as int?) != null
          ? (result['putts'] as int) - (result['hits'] as int)
          : null,
      percentHits: (result['percent'] as num?)?.toDouble(),
      hitsPerDst: result['hitsPerDst'] != null
          ? List<int>.from(result['hitsPerDst'])
          : null,
      puttsPerDst: result['puttsPerDst'] != null
          ? List<int>.from(result['puttsPerDst'])
          : null,
      hitsPerSequence: result['hitsPerSequence'] != null
          ? List<int>.from(result['hitsPerSequence'])
          : null,
      puttsPerSequence: result['puttsPerSequence'] != null
          ? List<int>.from(result['puttsPerSequence'])
          : null,
      tags: result['chosenTags'] != null
          ? List<String>.from(result['chosenTags'])
          : null,
      rated: result['rated'] as bool? ?? true,
      fromWatch: true,
      uid: uid,
    );

    try {
      await ScoreService().saveRound(round, null);
      // Usage insight: how much scoring happens from the watch
      unawaited(
        FirebaseAnalytics.instance.logEvent(
          name: 'watch_round_saved',
          parameters: {'game': round.game ?? 'unknown'},
        ),
      );
      return true;
    } catch (e, stackTrace) {
      await FirebaseCrashlytics.instance.recordError(e, stackTrace);
      debugPrint('WatchConnectivityProvider: Failed to save round: $e');
      return false;
    }
  }
}
