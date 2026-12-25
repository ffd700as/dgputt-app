import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/league/active_league/stats_comparison.dart';
import 'package:dgputt/screens/league/views/event/components/share/league_event_share.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The list of what the stats can be compared with. Pops the
/// [CompareChoice] that was tapped.
class CompareSheet extends StatefulWidget {
  const CompareSheet({
    super.key,
    required this.selected,
    required this.me,
    required this.totals,
    required this.candidates,
    required this.oneSeason,
    required this.practice,
    required this.standings,
    required this.lastCompared,
  });

  final CompareChoice selected;
  final String me;
  final LeagueStatsTotals totals;

  /// Sorted by name.
  final List<CompareCandidate> candidates;

  /// Whether the stats show one season rather than all of them.
  final bool oneSeason;
  final Future<PuttTotals> practice;
  final Future<List<Standing>> standings;
  final Future<String?> lastCompared;

  @override
  State<CompareSheet> createState() => _CompareSheetState();
}

class _CompareSheetState extends State<CompareSheet> {
  /// Up to this many players fit on the screen, so there is nothing to
  /// suggest or search for.
  static const int _shortList = 8;

  final TextEditingController _search = TextEditingController();

  /// Neither is needed to choose a player, so a failed one is left out.
  late final Future<(List<Standing>, String?)> _hints = (
    _orElse(widget.standings, const <Standing>[]),
    _orElse(widget.lastCompared, null),
  ).wait;

  static Future<T> _orElse<T>(Future<T> load, T fallback) async {
    try {
      return await load.timeout(const Duration(seconds: 5));
    } catch (_) {
      return fallback;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(CompareChoice choice) => Navigator.of(context).pop(choice);

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final MediaQueryData media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: FractionallySizedBox(
        heightFactor: 0.92,
        child: Material(
          color: colors.surface,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(context.appDimensions.radiusSheet),
          ),
          child: Column(
            children: [
              const VerticalGap.small(),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.textPrimary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(
                    context.appDimensions.radiusSmall,
                  ),
                ),
              ),
              Padding(
                padding: context.appDimensions.paddingCard.copyWith(
                  top: 0,
                  bottom: 0,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: kMinInteractiveDimension,
                  ),
                  child: Row(
                    children: [
                      Expanded(child: AppText.heading2('Compare with')),
                      if (widget.selected != CompareChoice.none)
                        AppButton.text(
                          label: 'Turn off',
                          size: AppButtonSize.compact,
                          onPressed: () => _pick(CompareChoice.none),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: FutureBuilder(
                  future: _hints,
                  builder: (context, hints) => ListenableBuilder(
                    listenable: _search,
                    builder: (context, _) => SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.only(
                        bottom:
                            media.padding.bottom +
                            context.appSpacing.verticalSm,
                      ),
                      // Not a ListView: the search field moves up while
                      // searching, and would lose the keyboard in one.
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _rows(hints.data),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _rows((List<Standing>, String?)? hints) {
    final List<CompareCandidate> all = widget.candidates;
    final (List<Standing> standings, String? last) = hints ?? (const [], null);
    final Map<String, int> places = {for (final s in standings) s.uid: s.place};
    final Map<String, String> suggested = hints == null
        ? const {}
        : compareSuggestions(
            candidates: {for (final c in all) c.uid},
            standings: standings,
            me: widget.me,
            met: widget.totals.met,
            placeLabel: placeLabel,
            lastCompared: last,
          );
    final bool long = all.length > _shortList;
    final String query = _search.text.trim().toLowerCase();

    Widget player(CompareCandidate c, {String? note, String match = ''}) {
      final CompareChoice choice = CompareChoice.player(c.uid);
      final int? place = places[c.uid];
      return _Row(
        name: c.name,
        match: match,
        note: note ?? (place == null ? null : placeLabel(place)),
        putts: c.putts,
        selected: widget.selected == choice,
        onTap: () => _pick(choice),
      );
    }

    final Widget search = Padding(
      // Kept while the rows above it come and go.
      key: const ValueKey('search'),
      padding: context.appDimensions.paddingCard.copyWith(top: 0, bottom: 0),
      child: TextField(
        controller: _search,
        autocorrect: false,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Find a player',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: _search.clear,
                ),
        ),
      ),
    );

    if (query.isNotEmpty) {
      final List<CompareCandidate> found = [
        for (final c in all)
          if (c.name.toLowerCase().contains(query)) c,
      ];
      return [
        search,
        _Header(switch (found.length) {
          0 => 'No players found',
          1 => '1 player',
          final int n => '$n players',
        }),
        for (final c in found) player(c, match: query),
      ];
    }

    return [
      _Row(
        icon: Icons.groups,
        name: 'League average',
        note: 'All ${widget.totals.byUid.length} players',
        putts: widget.totals.league,
        selected: widget.selected == CompareChoice.league,
        onTap: () => _pick(CompareChoice.league),
      ),
      FutureBuilder<PuttTotals>(
        future: widget.practice,
        builder: (context, load) {
          final PuttTotals? putts = load.data;
          final bool empty = putts != null && putts.putts == 0;
          return _Row(
            icon: Icons.track_changes,
            name: 'My practice',
            note: load.hasError
                ? 'Could not be loaded'
                : putts == null
                ? 'Loading...'
                : empty
                ? (widget.oneSeason
                      ? 'No practice putts this season'
                      : 'No practice putts yet')
                : widget.oneSeason
                ? 'Same season. Only you see this'
                : 'Only you see this',
            putts: empty ? null : putts,
            selected: widget.selected == CompareChoice.practice,
            onTap: putts == null || empty
                ? null
                : () => _pick(CompareChoice.practice),
          );
        },
      ),
      Divider(
        height: context.appSpacing.verticalMd,
        color: context.appColors.textPrimary.withValues(alpha: 0.12),
      ),
      if (all.isEmpty)
        const _Header('Players show up here after 4 rounds')
      else if (hints == null) ...[
        // Held back so the list does not move under a finger.
        if (long) search,
        Padding(
          padding: context.appDimensions.paddingCard,
          child: const Center(child: CircularProgressIndicator.adaptive()),
        ),
      ] else if (!long) ...[
        const _Header('Players'),
        for (final c in all) player(c, note: suggested[c.uid]),
      ] else ...[
        search,
        if (suggested.isNotEmpty) ...[
          const _Header('Suggested'),
          for (final MapEntry<String, String> s in suggested.entries)
            player(all.firstWhere((c) => c.uid == s.key), note: s.value),
        ],
        const _Header('All players'),
        for (final c in all) player(c),
      ],
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: context.appDimensions.paddingCard.copyWith(bottom: 4),
      child: AppText.bodySmall(
        text,
        fontWeight: FontWeight.w600,
        color: context.appColors.textPrimary.withValues(alpha: 0.7),
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.name,
    required this.note,
    required this.putts,
    required this.selected,
    required this.onTap,
    this.icon,
    this.match = '',
  });

  final String name;
  final String? note;
  final PuttTotals? putts;
  final bool selected;

  /// Null while there is nothing to pick.
  final VoidCallback? onTap;

  /// Shown instead of the initials of [name].
  final IconData? icon;

  /// The part of [name] that was searched for, in lower case.
  final String match;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final Color quiet = colors.textPrimary.withValues(alpha: 0.7);
    final double? percent = putts?.hitPercent;
    final String? note = this.note;
    return Semantics(
      button: true,
      selected: selected,
      child: MergeSemantics(
        child: InkWell(
          onTap: onTap,
          child: Ink(
            color: selected ? colors.secondary.withValues(alpha: 0.18) : null,
            child: Padding(
              padding: context.appDimensions.paddingCard.copyWith(
                top: 8,
                bottom: 8,
              ),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: colors.textPrimary.withValues(
                        alpha: 0.1,
                      ),
                      child: icon == null
                          ? AppText.bodySmall(
                              _initials(name),
                              fontWeight: FontWeight.bold,
                            )
                          : Icon(icon, size: 20, color: colors.textPrimary),
                    ),
                  ),
                  const HorizontalGap.small(),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _name(context),
                        if (note != null)
                          AppText.bodySmall(
                            note,
                            color: quiet,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  const HorizontalGap.small(),
                  if (percent != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        AppText.body(
                          '${percent.round()}%',
                          fontWeight: FontWeight.bold,
                        ),
                        AppText.bodySmall(
                          '${NumberFormat.decimalPattern('en').format(putts!.putts)} putts',
                          color: quiet,
                        ),
                      ],
                    ),
                  const HorizontalGap.small(),
                  SizedBox(
                    width: 22,
                    child: selected
                        ? Icon(Icons.check, size: 22, color: colors.info)
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _name(BuildContext context) {
    final int at = match.isEmpty ? -1 : name.toLowerCase().indexOf(match);
    // Lower case can be longer than the name in a few alphabets.
    if (at < 0 || at + match.length > name.length) {
      return AppText.body(
        name,
        fontWeight: FontWeight.w600,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    final Color color = context.appColors.textPrimary;
    return Text.rich(
      TextSpan(
        style: context.appText.body.copyWith(
          color: color.withValues(alpha: 0.7),
        ),
        children: [
          TextSpan(text: name.substring(0, at)),
          TextSpan(
            text: name.substring(at, at + match.length),
            style: TextStyle(color: color, fontWeight: FontWeight.w800),
          ),
          TextSpan(text: name.substring(at + match.length)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  static String _initials(String name) {
    final List<String> words = [
      // Names can hold emoji, which make poor initials.
      for (final String w in name.split(RegExp(r'\s+')))
        if (w.startsWith(RegExp(r'[\p{L}\p{N}]', unicode: true))) w,
    ];
    if (words.isEmpty) return '?';
    return [
      words.first,
      if (words.length > 1) words.last,
    ].map((w) => w.characters.first.toUpperCase()).join();
  }
}
