import 'package:dgputt/components/progress/putts_hits_card.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/hit_putt_data.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:dgputt/utils/own_game_stats.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

typedef LoadGameRounds = Future<List<Map<Object?, Object?>>> Function(
  String gameKey,
);

/// Progress for one of the player's own games, as it is set up now.
///
/// Counted from the rounds themselves, so games kept out of the totals have
/// their own statistics too.
class OwnGameProgress extends StatefulWidget {
  const OwnGameProgress({
    super.key,
    required this.game,
    required this.dst,
    required this.compareData,
    required this.since,
    required this.refreshedWith,
    this.loadRounds,
  });

  final CustomGame game;
  final List<String?> dst;

  /// All games' putts and hits, drawn behind this game's.
  final List<HitPuttData> compareData;

  /// Leaves out older rounds, or null for all of them.
  final DateTime? since;

  /// The rounds are read again when this is another object.
  final Object? refreshedWith;

  final LoadGameRounds? loadRounds;

  @override
  State<OwnGameProgress> createState() => _OwnGameProgressState();
}

class _OwnGameProgressState extends State<OwnGameProgress> {
  late Future<List<Map<Object?, Object?>>> _rounds = _load();

  String get _gameKey => StationVariant.gameKeyFor(widget.game.config);

  Future<List<Map<Object?, Object?>>> _load() =>
      (widget.loadRounds ?? _fromDatabase)(_gameKey);

  static Future<List<Map<Object?, Object?>>> _fromDatabase(
    String gameKey,
  ) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const [];
    final rounds = await DbService().fetchUserRoundsOfGame(uid, gameKey);
    return [
      for (final r in rounds.children)
        if (r.value case final Map m) m,
    ];
  }

  @override
  void didUpdateWidget(OwnGameProgress old) {
    super.didUpdateWidget(old);
    if (StationVariant.gameKeyFor(old.game.config) != _gameKey ||
        !identical(old.refreshedWith, widget.refreshedWith)) {
      _rounds = _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final padding = context.appDimensions.paddingPage;
    return FutureBuilder(
      future: _rounds,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Padding(
            padding: padding,
            child: const Center(child: CircularProgressIndicator.adaptive()),
          );
        }
        if (snapshot.hasError) {
          return Padding(
            padding: padding,
            child: Column(
              children: [
                AppText.body("Your rounds couldn't be loaded."),
                AppButton.text(
                  label: 'Try again',
                  onPressed: () => setState(() {
                    _rounds = _load();
                  }),
                ),
              ],
            ),
          );
        }
        final stats = OwnGameStats.of(
          _gameKey,
          snapshot.data!,
          since: widget.since,
        );
        if (stats.rounds == 0) {
          return Padding(
            padding: padding,
            child: AppText.body(
              snapshot.data!.isEmpty
                  ? 'No rounds with this setup yet. Rounds from an earlier '
                        'setup come back if you change the game back.'
                  : 'No rounds in this period.',
              textAlign: TextAlign.center,
            ),
          );
        }
        return Column(
          children: [
            _Results(stats),
            const VerticalGap.small(),
            PuttsHitsCard(
              data: stats.perDistance(widget.dst),
              compareData: widget.compareData,
              color: context.gameColors.colorForKey(_gameKey),
            ),
          ],
        );
      },
    );
  }
}

class _Results extends StatelessWidget {
  const _Results(this.stats);

  final OwnGameStats stats;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final unfinished = stats.unfinished;
    return Card(
      child: Padding(
        padding: context.appDimensions.paddingCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.body('Results', fontWeight: FontWeight.bold),
            const VerticalGap.small(),
            Row(
              children: [
                _figure(stats.averageText, 'avg ${stats.unit}', colors.info),
                _figure(stats.bestText, 'best ${stats.unit}', colors.success),
                _figure('${stats.rounds}', 'rounds', colors.primary),
              ],
            ),
            if (unfinished > 0) ...[
              const VerticalGap.small(),
              AppText.bodySmall(
                '$unfinished ${unfinished == 1 ? 'round' : 'rounds'} not '
                'completed: counted in putts and hits, not in average or best.',
                color: colors.textMuted,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _figure(String value, String label, Color color) => Expanded(
    child: Card(
      color: color.withValues(alpha: 0.12),
      elevation: 0,
      child: Column(
        children: [
          const VerticalGap.tiny(),
          AppText.heading2(value),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: AppText.bodySmall(label.toUpperCase()),
          ),
          const VerticalGap.tiny(),
        ],
      ),
    ),
  );
}
