import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/first_last_putts.dart';
import 'package:dgputt/utils/custom_game_session.dart';
import 'package:material_ui/material_ui.dart';

/// The score buttons for the station being putted at. They say what a score
/// does where that isn't points: lives lost, time added, or where to go next.
///
/// Give it a new key for every station, so nothing marked carries over.
class ScoreEntry extends StatefulWidget {
  const ScoreEntry({
    super.key,
    required this.session,
    required this.onChanged,
    required this.onUndo,
  });

  final CustomGameSession session;

  /// Called after a score is entered in [session].
  final VoidCallback onChanged;
  final VoidCallback onUndo;

  @override
  State<ScoreEntry> createState() => _ScoreEntryState();
}

class _ScoreEntryState extends State<ScoreEntry> {
  bool _first = false;
  bool _last = false;

  /// Survival where every putt is made in the end: out of lives, and asked
  /// how many went in before that.
  bool _askingMade = false;

  CustomGameSession get _session => widget.session;
  FormatConfig get _config => _session.config;

  void _enter(int hits) {
    final marked = FirstLastPutts(first: _first, last: _last);
    final problem = _session.problemWith(hits, marked);
    if (problem != null) {
      showErrorSnackbar('Check the score', problem, context);
      return;
    }
    _session.enter(hits, marked: marked);
    widget.onChanged();
  }

  void _enterMisses(int misses) {
    if (misses >= _session.livesLeft && _session.station.putts > 1) {
      setState(() => _askingMade = true);
      return;
    }
    _session.enterMisses(misses);
    widget.onChanged();
  }

  void _enterMade(int made) {
    _session.enterMisses(_session.livesLeft, made: made);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    if (_config.isSurvival) {
      return _askingMade
          ? _titled(
              'Putts made before the last miss',
              _buttons(
                max: _session.station.putts - 1,
                onScore: _enterMade,
                onUndo: () => setState(() => _askingMade = false),
              ),
            )
          : _titled(
              'Misses before they were all in',
              _buttons(
                max: _session.livesLeft,
                maxLabel: '${_session.livesLeft} · Out',
                misses: true,
                onScore: _enterMisses,
                onUndo: widget.onUndo,
              ),
            );
    }
    final rules = _session.puttOrderRules;
    return _buttons(
      max: _session.puttsNow,
      onScore: _enter,
      onUndo: widget.onUndo,
      captionFor: _config.isHorse
          ? _livesLost
          : _config.isGauntlet
          ? _nextStation
          : _config.isTimeRound
          ? _timeAdded
          : null,
      rules: rules,
    );
  }

  Widget _titled(String title, Widget buttons) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      AppText.bodySmall(title, fontWeight: FontWeight.bold),
      const VerticalGap.tiny(),
      buttons,
    ],
  );

  Widget _buttons({
    required int max,
    required ValueChanged<int> onScore,
    required VoidCallback onUndo,
    String? maxLabel,
    bool misses = false,
    String? Function(int)? captionFor,
    StationPointsRules? rules,
  }) {
    // One number button per hit below the maximum, which has its own.
    final between = max - 1;
    return ScoreButtons(
      gameInit: 0,
      finishedInit: 1,
      crossAxisCount: between > 0 ? between : 1,
      childAspectRatio: between > 0 ? 6 / between : 1,
      itemCount: between,
      maxHits: maxLabel ?? (max == 1 ? 'Hit' : '$max'),
      missesMode: misses,
      captionFor: captionFor,
      madeFirst: rules != null && rules.firstBonus.enabled ? _first : null,
      madeLast: rules != null && rules.lastBonus.enabled ? _last : null,
      onToggleFirst: () => setState(() => _first = !_first),
      onToggleLast: () => setState(() => _last = !_last),
      setScore: onScore,
      goBack: onUndo,
    );
  }

  String? _livesLost(int hits) {
    final lost = _session.livesLost(hits);
    if (lost <= 0) return null;
    if (lost >= _session.livesLeft) return 'Out';
    return '-$lost ${lost == 1 ? 'life' : 'lives'}';
  }

  /// The seconds the misses cost.
  String? _timeAdded(int hits) {
    final seconds =
        (_session.puttsNow - hits) * _config.effectiveMissPenaltySeconds;
    return seconds == 0 ? null : '+$seconds s';
  }

  /// Where [hits] leads. Staying is only said once, on 0, to keep the
  /// buttons quiet.
  String? _nextStation(int hits) {
    final before = _session.stationIndex;
    final after = _config.gauntletState(
      [..._session.hits, hits],
      [..._session.putts, _session.puttsNow],
    );
    if (after.finishedAt != null) return 'Finish';
    if (after.station == before) return hits == 0 ? 'Try again' : null;
    return 'To station ${after.station + 1}';
  }
}
