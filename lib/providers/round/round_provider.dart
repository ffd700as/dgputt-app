import 'package:material_ui/material_ui.dart';
import 'package:dgputt/models/round/round.dart';
import 'package:dgputt/services/round/round_service.dart';

class RoundProvider with ChangeNotifier {
  final RoundService _roundService = RoundService();

  Future<void>? _startFuture;

  Round? _currentRound;
  Round? get currentRound => _currentRound;

  List<Round> _allRounds = [];
  List<Round> get allRounds => _allRounds;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  Future<void> startRound(
    Round round,
    int startHole, {
    Offset? aimPoint,
  }) async {
    _isLoading = true;
    _errorMessage = null;

    final roundId = _roundService.generateRoundId(round.uid);
    final newRound = round.copyWith(id: roundId);
    _currentRound = newRound;
    notifyListeners();

    _startFuture = _roundService
        .startRoundCF(
          round.uid,
          round.layoutId,
          startHole,
          roundId,
          type: round.type,
          customTypeId: round.customTypeId,
          aimPoint: aimPoint,
        )
        .catchError((e) {
          _currentRound = null;
          _errorMessage = e.toString();
        })
        .whenComplete(() {
          _startFuture = null;
          _isLoading = false;
          notifyListeners();
        });

    return _startFuture;
  }

  /// Immediately use an already-loaded round (with its putts)
  void setCurrentRound(Round round) {
    _currentRound = round;
    notifyListeners();
  }

  /// Load one round (including its putts) by ID, then set as current
  Future<void> fetchRoundById(String uid, String id) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final full = await _roundService.getRoundById(uid, id);
      _currentRound = full;
    } catch (e) {
      _errorMessage = e.toString();
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> updateCurrentRound(Round updated) async {
    if (_currentRound == null) return;

    // Vent til start-kallet er ferdig
    if (_startFuture != null) {
      try {
        await _startFuture;
      } catch (_) {}
    }

    // **Sørg for at vi alltid har en gyldig id**
    final ensured = updated.id.isEmpty
        ? updated.copyWith(id: _currentRound!.id)
        : updated;

    _isLoading = true;
    notifyListeners();

    try {
      await _roundService.updateRound(ensured);
      _currentRound = ensured;
    } catch (e) {
      _errorMessage = e.toString();
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> finishRound({Offset? aimPointSnapshot}) async {
    if (_currentRound == null) return;

    // Vent til start-kallet er ferdig
    if (_startFuture != null) {
      try {
        await _startFuture;
      } catch (_) {}
    }
    if (_currentRound == null) return;

    _isLoading = true;
    notifyListeners();
    try {
      final ended = _currentRound!.copyWith(
        endTime: DateTime.now(),
        isFinished: true,
        aimPointSnapshot: aimPointSnapshot ?? _currentRound!.aimPointSnapshot,
      );
      await _roundService.updateRound(ended);
      _currentRound = ended;
    } catch (e) {
      _errorMessage = e.toString();
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addPutt(int hole, RoundPutt newPutt) async {
    if (_currentRound == null) return;

    // Vent til start-kallet er ferdig
    if (_startFuture != null) {
      try {
        await _startFuture;
      } catch (_) {}
    }
    if (_currentRound == null) return;

    final updatedPutts = Map<int, List<RoundPutt>>.from(
      _currentRound!.putts ?? {},
    );
    updatedPutts.putIfAbsent(hole, () => []);
    updatedPutts[hole]!.add(newPutt);

    final newTotalPutts = _currentRound!.totalPutts + 1;
    final newTotalHits = _currentRound!.totalHits + (newPutt.hit ? 1 : 0);

    final updatedRound = _currentRound!.copyWith(
      putts: updatedPutts,
      totalPutts: newTotalPutts,
      totalHits: newTotalHits,
    );
    await updateCurrentRound(updatedRound);
  }

  Future<void> fetchUserRounds(String uid) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _allRounds = await _roundService.getUserRounds(uid);
    } catch (e) {
      _errorMessage = e.toString();
    }
    _isLoading = false;
    notifyListeners();
  }

  List<Round> get ongoingRounds =>
      _allRounds.where((r) => r.isFinished == false).toList();
  List<Round> get finishedRounds =>
      _allRounds.where((r) => r.isFinished == true).toList();

  Future<void> deleteCurrentRound() async {
    if (_currentRound == null) return;
    if (_startFuture != null) {
      try {
        await _startFuture;
      } catch (_) {}
    }
    _isLoading = true;
    notifyListeners();
    try {
      await _roundService.deleteRound(_currentRound!.uid, _currentRound!.id);
      _allRounds.removeWhere((r) => r.id == _currentRound!.id);
      _currentRound = null;
    } catch (e) {
      _errorMessage = e.toString();
    }
    _isLoading = false;
    notifyListeners();
  }
}
