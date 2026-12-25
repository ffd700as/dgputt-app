import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/services/data/db_service.dart';

/// Reads a game's stored personal best from the live per-game stats and decides
/// whether a just-finished session beat it. Reused across game share flows.
///
/// The PB lives at `_totalStats/user/{uid}/statsPerGame/{statsKey}.pb` and is
/// aggregated server-side after a round is saved. Read it *before* saving the
/// current round (e.g. when the session starts or its summary appears) so the
/// value reflects the previous best and the comparison is meaningful.
class PersonalBestService {
  PersonalBestService({DbService? db}) : _db = db ?? DbService();

  final DbService _db;

  /// Games where a *lower* result is better (fewer putts to finish), mirroring
  /// the scoring direction used elsewhere in the app.
  static const Set<String> _lowerIsBetter = {'hundred', 'runsjo'};

  /// Whether a *lower* result is better for [game].
  static bool lowerIsBetter(String game) =>
      _lowerIsBetter.contains(game.toLowerCase()) ||
      switch (StationVariant.roundEndOf(game)) {
        RoundEnd.targetScore || RoundEnd.time || RoundEnd.gauntlet => true,
        RoundEnd.allStations || RoundEnd.survival || null => false,
      };

  /// The stored PB for [statsKey] (`statsPerGame/<statsKey>`), or null when
  /// there's no meaningful record yet (never played / zeroed / offline).
  Future<int?> storedPb(String statsKey) async {
    try {
      final event = await _db.fetchTotalGameData(statsKey);
      final value = event.snapshot.value;
      final pb = (value is Map) ? value['pb'] : null;
      final asInt = (pb is num) ? pb.toInt() : null;
      return (asInt != null && asInt > 0) ? asInt : null;
    } catch (_) {
      // Offline / missing node - treat as "no PB" so the card falls back.
      return null;
    }
  }

  /// Whether [value] beats [storedPb] for [game], respecting scoring direction.
  ///
  /// Returns false when there's no prior PB - a first-ever session isn't
  /// announced as a personal best.
  static bool beats({
    required String game,
    required int? storedPb,
    required int value,
  }) {
    if (storedPb == null) return false;
    return lowerIsBetter(game) ? value < storedPb : value > storedPb;
  }
}
