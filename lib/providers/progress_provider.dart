import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dgputt/services/data/db_service.dart';

class ProgressProvider with ChangeNotifier {
  final FirebaseAuth _auth;
  StreamSubscription<User?>? _authSubscription;
  String? _activeUserUid;

  String? _totalsDefaultView;
  String? _progressDefaultView;
  String _gamesDefaultGame = 'stormputt';

  Map<String, dynamic>? _totalUserData;
  Map<String, dynamic>? _allRounds;
  Map<String, dynamic>? _jylyList;
  List<Map<String, dynamic>>? _aimPutts;
  bool _aimPuttsLoaded = false;
  bool _aimPuttsLoading = false;
  bool _loading = false;
  String? _error;

  Map<String, Map<String, dynamic>> userProfiles = {};

  ProgressProvider({FirebaseAuth? auth})
    : _auth = auth ?? FirebaseAuth.instance {
    _activeUserUid = _auth.currentUser?.uid;
    _authSubscription = _auth.authStateChanges().listen(_handleAuthChange);
    _totalsDefaultView = 'graph';
    _progressDefaultView = 'totals';
    _gamesDefaultGame = 'stormputt';
    loadTotalsDefaultView();
    loadProgressDefaultView();
    loadGamesDefaultGame();
  }

  // Getters
  String? get totalsDefaultView => _totalsDefaultView;
  String? get progressDefaultView => _progressDefaultView;
  String? get gamesDefaultGame => _gamesDefaultGame;

  Map<String, dynamic>? get totalUserData =>
      _activeUserUid == _auth.currentUser?.uid ? _totalUserData : null;
  Map<String, dynamic>? get allRounds =>
      _activeUserUid == _auth.currentUser?.uid ? _allRounds : null;
  Map<String, dynamic>? get jylyList => _jylyList;
  List<Map<String, dynamic>>? get aimPutts =>
      _activeUserUid == _auth.currentUser?.uid ? _aimPutts : null;
  bool get aimPuttsLoaded => _aimPuttsLoaded;
  bool get aimPuttsLoading => _aimPuttsLoading;
  bool get loading => _loading;
  String? get error => _error;

  void _handleAuthChange(User? user) {
    _activateUser(user?.uid);
  }

  void _activateUser(String? uid) {
    if (_activeUserUid == uid) return;
    _activeUserUid = uid;
    _totalUserData = null;
    _allRounds = null;
    _jylyList = null;
    _aimPutts = null;
    _aimPuttsLoaded = false;
    _aimPuttsLoading = false;
    _loading = false;
    _error = null;
    userProfiles = {};
    notifyListeners();
  }

  bool _isCurrentUser(String uid) =>
      _activeUserUid == uid && _auth.currentUser?.uid == uid;

  bool _stopIfUserChanged(String uid) {
    if (_isCurrentUser(uid)) return false;
    _activateUser(_auth.currentUser?.uid);
    return true;
  }

  // Setters
  void changeTotalsDefaultView(dynamic view) {
    _totalsDefaultView = view;
    notifyListeners();
    saveTotalsDefaultView();
  }

  void saveTotalsDefaultView() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setString('totalsDefaultView', _totalsDefaultView!);
  }

  void loadTotalsDefaultView() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? view = prefs.getString('totalsDefaultView');
    if (view != null) changeTotalsDefaultView(view);
  }

  void changeProgressDefaultView(dynamic view) {
    _progressDefaultView = view;
    notifyListeners();
    saveProgressDefaultView();
  }

  void saveProgressDefaultView() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setString('progressDefaultView', _progressDefaultView!);
  }

  void loadProgressDefaultView() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? view = prefs.getString('progressDefaultView');
    if (view != null) changeProgressDefaultView(view);
  }

  void changeGamesDefaultGame(dynamic view) {
    _gamesDefaultGame = view;
    notifyListeners();
    saveGamesDefaultGame();
  }

  void saveGamesDefaultGame() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setString('gamesDefaultGame', _gamesDefaultGame);
  }

  void loadGamesDefaultGame() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? view = prefs.getString('gamesDefaultGame');
    if (view != null) changeGamesDefaultGame(view);
  }

  /// A snapshot value as the `year -> month -> day` map the progress screens
  /// read, with anything unexpected treated as "no data yet".
  static Map<String, dynamic> _asTree(Object? snapshotValue) =>
      snapshotValue is Map ? Map<String, dynamic>.from(snapshotValue) : {};

  /// Backoff between attempts at the totals read.
  ///
  /// The read can fail outright rather than come back empty: `_totalStats`
  /// requires `auth != null`, and a read fired on app open can reach the
  /// database before the auth token does and be rejected. "Leave it unset and
  /// let the next caller retry" only pays off if a next caller exists - on the
  /// progress screens one always does, on the free plan the recap is the only
  /// reader there is, so a single failure used to cost the whole session.
  static const List<Duration> _totalsRetryBackoff = [
    Duration(milliseconds: 500),
    Duration(seconds: 2),
    Duration(seconds: 5),
  ];

  /// Load just the aggregated totals tree if it isn't already in memory.
  ///
  /// [fetchProgressData] pulls rounds, the Jyly ladder and player profiles as
  /// well, which is far more than a surface that only reads `totalUserData`
  /// needs - the monthly recap runs on app open, including for free players who
  /// never open the progress screens.
  ///
  /// Deliberately *not* deduplicated across concurrent callers. The recap link
  /// and the month-turn popup both ask for this on the same frame, and each
  /// asking for itself is what makes the pair robust: a read that lands before
  /// auth/RTDB is ready comes back empty, and an empty tree is indistinguishable
  /// from a player with no stats, so it would be cached and never retried.
  /// Sharing one in-flight read saves a request and costs that second chance.
  ///
  /// An empty tree is for the same reason not treated as loaded: a player with
  /// genuinely no stats costs a repeat read, while one whose first read lost
  /// the startup race gets another chance. Caching the empty result instead
  /// strands the free plan, where this is the only loader there is - the
  /// progress screens re-fetch unconditionally and heal themselves, the free
  /// plan's recap link has nothing to heal it.
  ///
  /// A read that throws is retried on [_totalsRetryBackoff] for the same
  /// reason.
  Future<void> ensureTotalUserData() async {
    final String? uid = _auth.currentUser?.uid;
    _activateUser(uid);
    if (uid == null) return;

    final loaded = _totalUserData;
    if (loaded != null && loaded.isNotEmpty) return;

    for (var attempt = 0; ; attempt++) {
      try {
        final tree = _asTree(
          (await DbService().fetchTotalUserData(userId: uid)).snapshot.value,
        );
        if (_stopIfUserChanged(uid)) return;
        // Nothing changed if an empty read follows an empty read, and staying
        // quiet is what stops a listener that reloads on every change from
        // driving a read loop.
        if (tree.isEmpty && loaded != null) return;
        _totalUserData = tree;
        notifyListeners();
        return;
      } catch (_) {
        if (_stopIfUserChanged(uid)) return;
        // Out of attempts: leave the data unset, so both the next caller in
        // this session and the next app open still get a clean try.
        if (attempt >= _totalsRetryBackoff.length) return;
        await Future.delayed(_totalsRetryBackoff[attempt]);
      }
    }
  }

  Future<void> fetchProgressData() async {
    final String? uid = _auth.currentUser?.uid;
    _activateUser(uid);
    if (uid == null) return;

    final shouldReloadAimPutts = _aimPuttsLoaded;
    _loading = true;
    notifyListeners();
    try {
      final dbService = DbService();
      _totalUserData = _asTree(
        (await dbService.fetchTotalUserData(userId: uid)).snapshot.value,
      );
      if (_stopIfUserChanged(uid)) return;
      _allRounds = _asTree(
        (await dbService.fetchAllRounds(userId: uid)).snapshot.value,
      );
      if (_stopIfUserChanged(uid)) return;

      _jylyList = _asTree((await dbService.fetchJylyList()).snapshot.value);
      if (_stopIfUserChanged(uid)) return;

      // Fetch user profiles for filtered Jyly UIDs (rounds >= 8)
      userProfiles = {};
      final currentMap = _jylyList?['current'] as Map?;
      final filteredUids = currentMap != null
          ? currentMap.entries
                .where((e) {
                  final map = e.value as Map;
                  final rounds = map['rounds'];
                  return rounds != null && rounds is num && rounds >= 8;
                })
                .map((e) => e.key.toString())
                .toSet()
          : <String>{};
      final results = await Future.wait(
        filteredUids.map(
          (uid) async => MapEntry(uid, await dbService.fetchUserProfile(uid)),
        ),
      );
      if (_stopIfUserChanged(uid)) return;
      userProfiles = Map.fromEntries(results);

      if (shouldReloadAimPutts) {
        await _fetchAimPutts(uid);
      }

      _error = null;
    } catch (e) {
      if (_stopIfUserChanged(uid)) return;
      _error = e.toString();
      _totalUserData = null;
      _allRounds = null;
      _jylyList = null;
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> fetchAimPuttsIfNeeded({bool force = false}) async {
    final String? uid = _auth.currentUser?.uid;
    _activateUser(uid);
    if (uid == null) return;
    if (_aimPuttsLoaded && !force) return;
    if (_aimPuttsLoading) return;
    _aimPuttsLoading = true;
    notifyListeners();
    await _fetchAimPutts(uid);
    if (_stopIfUserChanged(uid)) return;
    _aimPuttsLoading = false;
    notifyListeners();
  }

  Future<void> _fetchAimPutts(String uid) async {
    try {
      final snap = (await DbService().fetchAimPutts(userId: uid))
          .snapshot
          .value;
      if (_stopIfUserChanged(uid)) return;
      if (snap is Map) {
        _aimPutts = snap.values
            .map((v) => Map<String, dynamic>.from(v as Map))
            .toList();
      } else {
        _aimPutts = [];
      }
    } catch (_) {
      if (_stopIfUserChanged(uid)) return;
      _aimPutts = [];
    }
    _aimPuttsLoaded = true;
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  void markAimPuttsStale() {
    if (!_aimPuttsLoaded) return;
    _aimPuttsLoaded = false;
    notifyListeners();
  }

  void setTotalUserData(Map<String, dynamic> data) {
    _totalUserData = data;
    notifyListeners();
  }

  void setAllRounds(Map<String, dynamic> data) {
    _allRounds = data;
    notifyListeners();
  }

  void setJylyList(Map<String, dynamic> data) {
    _jylyList = data;
    notifyListeners();
  }

  /// Returns stats map for a user for the given period level.
  /// If no data, returns an empty map.
  Map<String, dynamic> getTotalsData({
    required String uid,
    required String level, // 'overall', 'year', 'month', 'day'
    int? year,
    int? month,
    int? day,
  }) {
    final userMap = _totalUserData;
    if (userMap == null) return <String, dynamic>{};

    if (level == 'overall') {
      return Map<String, dynamic>.from(userMap);
    }

    final yearMap = userMap['years'] as Map?;
    if (yearMap == null || year == null) return <String, dynamic>{};

    final yearStats = yearMap[year.toString()] as Map?;
    if (level == 'year') {
      return yearStats != null
          ? Map<String, dynamic>.from(yearStats)
          : <String, dynamic>{};
    }

    final monthMap = yearStats?['months'] as Map?;
    if (monthMap == null || month == null) return <String, dynamic>{};

    final monthStats = monthMap[month.toString()] as Map?;
    if (level == 'month') {
      return monthStats != null
          ? Map<String, dynamic>.from(monthStats)
          : <String, dynamic>{};
    }

    final dayMap = monthStats?['days'] as Map?;
    if (dayMap == null || day == null) return <String, dynamic>{};

    final dayStats = dayMap[day.toString()] as Map?;
    if (level == 'day') {
      return dayStats != null
          ? Map<String, dynamic>.from(dayStats)
          : <String, dynamic>{};
    }

    return <String, dynamic>{};
  }

  /// Returns a list of hit/putt chart data for a user for the given period.
  /// This is ready for plotting.
  List<Map<String, dynamic>> getTotalsChartData({
    required String uid,
    required String level, // 'overall', 'year', 'month', 'day'
    int? year,
    int? month,
    int? day,
    required bool isCircle1,
    bool previousMonth = false,
  }) {
    final stats = getTotalsData(
      uid: uid,
      level: level,
      year: year,
      month: month,
      day: day,
    );
    if (stats.isEmpty) return [];

    // Example: hitPerDst/puttPerDst should be available at this level.
    final key = isCircle1 ? 'circle1' : 'circle2';
    final hits = (stats['hitsPerDst'] ?? {})[key] as List<dynamic>? ?? [];
    final putts = (stats['puttsPerDst'] ?? {})[key] as List<dynamic>? ?? [];

    final List<Map<String, dynamic>> chartData = [];
    for (var i = 0; i < hits.length && i < putts.length; i++) {
      chartData.add({'dst': i, 'hits': hits[i], 'putts': putts[i]});
    }
    return chartData;
  }
}
