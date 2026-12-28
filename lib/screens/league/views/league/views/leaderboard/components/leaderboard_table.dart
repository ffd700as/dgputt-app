import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:material_ui/material_ui.dart';

/// What the leaderboard ranks on, and so what its big number is.
enum LeaderboardColumn {
  /// Season points. Overall, and the Standings of a single format.
  points('Points'),

  /// Hits across the rounds that count.
  score('Score'),

  /// Cornhole matches won.
  wins('Wins');

  const LeaderboardColumn(this.label);

  final String label;
}

/// One player in a [LeaderboardTable], with every text ready to show.
class LeaderboardRow {
  const LeaderboardRow({
    required this.position,
    required this.name,
    required this.details,
    required this.value,
    required this.hitPercent,
    this.isMe = false,
  });

  /// Reads a row from `LeaderboardProvider`, whose two lists name their fields
  /// differently.
  factory LeaderboardRow.fromData(
    Map<String, dynamic> data, {
    required LeaderboardColumn column,
    required int index,
    String? currentUid,
  }) {
    int number(String key) => (data[key] as num?)?.toInt() ?? 0;
    final num? hits =
        data[column == LeaderboardColumn.score ? 'overallHitPercent' : 'hitPct']
            as num?;
    return LeaderboardRow(
      position: (data['pos'] as int?) ?? index + 1,
      name: (data['player'] ?? 'Unknown').toString(),
      details: switch (column) {
        LeaderboardColumn.points => [
          _count(number('events'), 'event'),
          if (number('eventWins') > 0) _count(number('eventWins'), 'win'),
        ].join(' · '),
        LeaderboardColumn.score => _count(number('rounds'), 'round'),
        LeaderboardColumn.wins =>
          '${_count(number('matches'), 'match', 'matches')}'
              ' · ${number('matchLosses')} lost',
      },
      value: number(switch (column) {
        LeaderboardColumn.points => 'points',
        LeaderboardColumn.score => 'bestRounds',
        LeaderboardColumn.wins => 'matchWins',
      }),
      hitPercent: hits == null ? '–' : '${hits.round()}%',
      isMe: currentUid != null && data['uid'] == currentUid,
    );
  }

  static String _count(int n, String one, [String? many]) =>
      '$n ${n == 1 ? one : many ?? '${one}s'}';

  final int position;
  final String name;

  /// The small line under the name.
  final String details;
  final int value;
  final String hitPercent;
  final bool isMe;
}

/// The one table behind every leaderboard view: position, player, the number
/// the list is ranked on, and hit %.
///
/// The player's own row is highlighted, and stays at the bottom edge until the
/// list is scrolled down to it.
class LeaderboardTable extends StatefulWidget {
  const LeaderboardTable({super.key, required this.column, required this.rows});

  final LeaderboardColumn column;
  final List<LeaderboardRow> rows;

  @override
  State<LeaderboardTable> createState() => _LeaderboardTableState();
}

class _LeaderboardTableState extends State<LeaderboardTable> {
  /// Whether the own row is still below the visible part of the list.
  final ValueNotifier<bool> _pinned = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _pinned.dispose();
    super.dispose();
  }

  void _updatePinned(ScrollMetrics metrics) {
    final int mine = widget.rows.indexWhere((r) => r.isMe);
    if (mine < 0) {
      _pinned.value = false;
      return;
    }
    // Every row is as tall as the prototype, so the full height gives one.
    final double height =
        (metrics.maxScrollExtent + metrics.viewportDimension) /
        widget.rows.length;
    // Half a pixel of slack, so rounding does not pin a row in full view.
    _pinned.value =
        (mine + 1) * height > metrics.pixels + metrics.viewportDimension + 0.5;
  }

  @override
  Widget build(BuildContext context) {
    final List<LeaderboardRow> rows = widget.rows;
    final int mine = rows.indexWhere((r) => r.isMe);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        border: Border.all(
          color: context.appColors.textMuted.withValues(alpha: 0.2),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _HeaderRow(column: widget.column),
            Flexible(
              child: Stack(
                children: [
                  // Metrics change on layout, scrolling on a drag: both can
                  // move the own row in or out of view.
                  NotificationListener<ScrollMetricsNotification>(
                    onNotification: (n) {
                      _updatePinned(n.metrics);
                      return false;
                    },
                    child: NotificationListener<ScrollUpdateNotification>(
                      onNotification: (n) {
                        _updatePinned(n.metrics);
                        return false;
                      },
                      child: ListView.builder(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        prototypeItem: _PlayerRow(row: rows.first),
                        itemCount: rows.length,
                        itemBuilder: (_, i) => _PlayerRow(row: rows[i]),
                      ),
                    ),
                  ),
                  if (mine >= 0)
                    ValueListenableBuilder<bool>(
                      valueListenable: _pinned,
                      builder: (_, pinned, _) => !pinned
                          ? const SizedBox.shrink()
                          : Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Material(
                                elevation: 8,
                                color: context.appColors.surface,
                                child: _PlayerRow(row: rows[mine]),
                              ),
                            ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Column widths shared by the header and the rows, so they line up.
const double _positionWidth = 40;
const double _valueWidth = 60;
const double _hitWidth = 56;

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.column});

  final LeaderboardColumn column;

  @override
  Widget build(BuildContext context) {
    AppText label(String text, TextAlign align) => AppText.bodySmall(
      text,
      color: context.appColors.textMuted,
      textAlign: align,
      maxLines: 1,
    );
    return Padding(
      padding: EdgeInsets.only(
        top: context.appSpacing.verticalSm,
        bottom: context.appSpacing.verticalSm,
        right: context.appDimensions.paddingCard.right,
      ),
      child: _Columns(
        position: label('#', TextAlign.center),
        player: label('Player', TextAlign.start),
        value: label(column.label, TextAlign.end),
        hit: label('Hit %', TextAlign.end),
      ),
    );
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({required this.row});

  final LeaderboardRow row;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final TextStyle nameStyle = context.appText.body.copyWith(
      fontWeight: row.isMe ? FontWeight.bold : FontWeight.w600,
      color: colors.textPrimary,
    );
    return MergeSemantics(
      child: Container(
        decoration: BoxDecoration(
          color: row.isMe ? colors.primary.withValues(alpha: 0.18) : null,
          border: Border(
            top: BorderSide(color: colors.textMuted.withValues(alpha: 0.2)),
          ),
        ),
        padding: EdgeInsets.only(
          top: context.appSpacing.verticalSm,
          bottom: context.appSpacing.verticalSm,
          right: context.appDimensions.paddingCard.right,
        ),
        child: _Columns(
          position: AppText.body(
            '${row.position}',
            fontWeight: FontWeight.bold,
            color: colors.textPrimary,
            maxLines: 1,
          ),
          player: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Not AppText: the strut keeps names with emojis, which are drawn
              // taller, at the height every row shares.
              Text(
                row.name,
                style: nameStyle,
                strutStyle: StrutStyle.fromTextStyle(
                  nameStyle,
                  forceStrutHeight: true,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              AppText.bodySmall(
                row.details,
                color: colors.textMuted,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          value: AppText.heading2(
            '${row.value}',
            color: colors.textPrimary,
            maxLines: 1,
          ),
          hit: AppText.body(
            row.hitPercent,
            color: colors.textPrimary,
            maxLines: 1,
          ),
        ),
      ),
    );
  }
}

class _Columns extends StatelessWidget {
  const _Columns({
    required this.position,
    required this.player,
    required this.value,
    required this.hit,
  });

  final Widget position;
  final Widget player;
  final Widget value;
  final Widget hit;

  /// Shrinks a number that large system text would push out of its column.
  static Widget _fit(double width, Alignment alignment, Widget child) =>
      SizedBox(
        width: width,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: child,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _fit(_positionWidth, Alignment.center, position),
        Expanded(child: player),
        const HorizontalGap.small(),
        _fit(_valueWidth, Alignment.centerRight, value),
        _fit(_hitWidth, Alignment.centerRight, hit),
      ],
    );
  }
}
