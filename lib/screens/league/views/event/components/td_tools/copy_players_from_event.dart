import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/services/league/player_copy_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class CopyPlayersFromEvent extends StatefulWidget {
  const CopyPlayersFromEvent({super.key});

  @override
  State<CopyPlayersFromEvent> createState() => _CopyPlayersFromEventState();
}

class _CopyPlayersFromEventState extends State<CopyPlayersFromEvent> {
  bool _loadingEvents = true;
  bool _loadingPlayers = false;
  bool _copyingAll = false;
  int _copiedSoFar = 0;
  int _copyTotal = 0;
  String _selectedEventId = '';
  // Collapsed once an event is picked, so the players list is right there
  // instead of below the whole events list. "Change" reopens it.
  bool _eventsExpanded = true;
  List<Map<String, dynamic>> _events = <Map<String, dynamic>>[];
  List<LeaguePlayer> _players = <LeaguePlayer>[];
  final Set<String> _imported = <String>{};
  final Set<String> _importingSingle = <String>{};
  final TextEditingController _topNController = TextEditingController();
  Map<String, int> _placementByUid = <String, int>{};
  SourceEventField? _sourceField;
  bool _useTopNFilter = false;

  @override
  void dispose() {
    _topNController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  String _formatDate(String raw) {
    if (raw.isEmpty) return '';
    final DateTime? dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    final String mm = dt.month.toString().padLeft(2, '0');
    final String dd = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$mm-$dd';
  }

  Future<void> _loadEvents() async {
    final LeagueEventProvider provider = context.read<LeagueEventProvider>();
    setState(() => _loadingEvents = true);
    try {
      final List<Map<String, dynamic>> events = await provider
          .listCopyPlayerSourceEvents();
      if (!mounted) return;
      setState(() {
        _events = events;
        _loadingEvents = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingEvents = false);
      showErrorSnackbar('Load failed', e.toString(), context);
    }
  }

  Future<void> _selectEvent(String eventId) async {
    if (eventId.isEmpty) return;
    // Already loaded: tapping it again after "Change" just goes back to the
    // player view instead of reloading a roster it already has.
    if (eventId == _selectedEventId) {
      setState(() => _eventsExpanded = false);
      return;
    }
    final LeagueEventProvider provider = context.read<LeagueEventProvider>();
    setState(() {
      _selectedEventId = eventId;
      _eventsExpanded = false;
      _loadingPlayers = true;
      _players = <LeaguePlayer>[];
      _placementByUid = <String, int>{};
      _sourceField = null;
      _imported.clear();
      _importingSingle.clear();
    });
    try {
      // One read for the roster and the placements together.
      final SourceEventField field = await provider.loadSourceEventField(
        eventId,
      );
      if (!mounted) return;
      // A second tap while this one was in flight owns the screen now.
      if (_selectedEventId != eventId) return;
      final Set<String> existing = provider.players
          .map((p) => (p.uid ?? '').trim())
          .where((e) => e.isNotEmpty)
          .toSet();
      setState(() {
        _sourceField = field;
        _players = field.players;
        _placementByUid = field.placementByUid;
        _imported.addAll(existing);
        _loadingPlayers = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingPlayers = false);
      showErrorSnackbar('Load failed', e.toString(), context);
    }
  }

  Future<void> _copyAll() async {
    if (_selectedEventId.isEmpty) return;
    final LeagueEventProvider provider = context.read<LeagueEventProvider>();
    final List<LeaguePlayer> candidates = _filteredPlayers();
    final Set<String> filteredIds = candidates
        .map((p) => (p.uid ?? '').trim())
        .where((uid) => uid.isNotEmpty)
        .toSet();
    setState(() {
      _copyingAll = true;
      _copiedSoFar = 0;
      _copyTotal = 0;
    });
    try {
      final result = await provider.copyPlayersFromEvent(
        sourceEventId: _selectedEventId,
        selectedUids: _useTopNFilter ? filteredIds.toList() : null,
        // Already loaded to show the list, so it is not read again.
        field: _sourceField,
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _copiedSoFar = done;
            _copyTotal = total;
          });
        },
      );
      if (!mounted) return;
      final int added = result['added'] ?? 0;
      final int skipped = result['skipped'] ?? 0;
      final Set<String> existing = provider.players
          .map((p) => (p.uid ?? '').trim())
          .where((e) => e.isNotEmpty)
          .toSet();
      setState(() {
        _imported.addAll(existing);
        _copyingAll = false;
      });
      showSuccessSnackbar(
        'Players copied',
        'Added $added player${added == 1 ? '' : 's'}, skipped $skipped.',
        context,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _copyingAll = false);
      showErrorSnackbar('Copy failed', e.toString(), context);
    }
  }

  Future<void> _copySingle(String uid) async {
    if (uid.isEmpty || _selectedEventId.isEmpty) return;
    final LeagueEventProvider provider = context.read<LeagueEventProvider>();
    setState(() => _importingSingle.add(uid));
    try {
      final result = await provider.copyPlayersFromEvent(
        sourceEventId: _selectedEventId,
        selectedUids: <String>[uid],
      );
      if (!mounted) return;
      setState(() {
        _importingSingle.remove(uid);
        if ((result['added'] ?? 0) > 0) {
          _imported.add(uid);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _importingSingle.remove(uid));
      showErrorSnackbar('Copy failed', e.toString(), context);
    }
  }

  int _topNValue() {
    final int parsed = int.tryParse(_topNController.text.trim()) ?? 0;
    if (parsed <= 0) return 0;
    if (parsed > _players.length) return _players.length;
    return parsed;
  }

  List<LeaguePlayer> _playersSortedByPlacement() {
    final List<LeaguePlayer> sorted = List<LeaguePlayer>.from(_players);
    sorted.sort((a, b) {
      final String aUid = (a.uid ?? '').trim();
      final String bUid = (b.uid ?? '').trim();
      final int aPos = _placementByUid[aUid] ?? 1 << 30;
      final int bPos = _placementByUid[bUid] ?? 1 << 30;
      if (aPos != bPos) return aPos.compareTo(bPos);
      final String an = (a.displayName ?? aUid).toLowerCase();
      final String bn = (b.displayName ?? bUid).toLowerCase();
      return an.compareTo(bn);
    });
    return sorted;
  }

  List<LeaguePlayer> _filteredPlayers() {
    final List<LeaguePlayer> sorted = _playersSortedByPlacement();
    if (!_useTopNFilter) return sorted;
    final int topN = _topNValue();
    if (topN <= 0) return sorted;
    return sorted.take(topN).toList();
  }

  Map<String, dynamic> _selectedEvent() => _events.firstWhere(
    (e) => (e['id'] ?? '').toString() == _selectedEventId,
    orElse: () => const <String, dynamic>{},
  );

  /// Selected event's row, standing in for the full list once it is
  /// collapsed, with a way back to it.
  Widget _buildCollapsedEvent(BuildContext context) {
    final Map<String, dynamic> event = _selectedEvent();
    final String title = (event['title'] ?? 'Event').toString();
    final String date = _formatDate((event['date'] ?? '').toString());
    final int count = (event['playerCount'] as int?) ?? 0;
    return Card(
      margin: EdgeInsets.zero,
      color: context.appColors.secondary.withValues(alpha: 0.15),
      child: ListTile(
        title: AppText.bodySmall(title, fontWeight: FontWeight.bold),
        subtitle: AppText.bodySmall(
          '${date.isEmpty ? 'No date' : date} • $count players',
        ),
        trailing: _loadingPlayers
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator.adaptive(strokeWidth: 2),
              )
            : TextButton.icon(
                onPressed: () => setState(() => _eventsExpanded = true),
                icon: const Icon(Icons.unfold_more, size: 18),
                label: const Text('Change'),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.body(
          'Copy Users From Another Event',
          fontWeight: FontWeight.bold,
        ),
        const VerticalGap.small(),
        AppText.bodySmall(
          'Select a previous event in this league, then add all players or add players one by one.',
        ),
        const VerticalGap.small(),
        if (_loadingEvents)
          const Center(child: CircularProgressIndicator.adaptive())
        else if (_events.isEmpty)
          AppText.bodySmall('No previous events found.')
        else if (_selectedEventId.isNotEmpty && !_eventsExpanded)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.bodySmall('Selected event'),
              const VerticalGap.tiny(),
              _buildCollapsedEvent(context),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.bodySmall('Previous events'),
              const VerticalGap.tiny(),
              // No fixed-height scroller here: this list sits inside the
              // bottom sheet's own outer ListView, and a second scrollable
              // nested inside it can't win the drag gesture, which left long
              // lists impossible to scroll. Sizing to content and letting the
              // sheet do the scrolling fixes that.
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _events.length,
                itemBuilder: (context, index) {
                  final Map<String, dynamic> event = _events[index];
                  final String eventId = (event['id'] ?? '').toString();
                  final bool selected = eventId == _selectedEventId;
                  final String title = (event['title'] ?? 'Event').toString();
                  final String date = _formatDate(
                    (event['date'] ?? '').toString(),
                  );
                  final int count = (event['playerCount'] as int?) ?? 0;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: selected
                        ? context.appColors.secondary.withValues(alpha: 0.15)
                        : null,
                    child: ListTile(
                      onTap: _loadingPlayers
                          ? null
                          : () => _selectEvent(eventId),
                      title: AppText.bodySmall(
                        title,
                        fontWeight: FontWeight.bold,
                      ),
                      subtitle: AppText.bodySmall(
                        '${date.isEmpty ? 'No date' : date} • $count players',
                      ),
                      // The row you tapped says so while its players load,
                      // rather than leaving you to find a spinner further
                      // down the sheet.
                      trailing: !selected
                          ? null
                          : _loadingPlayers
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator.adaptive(
                                strokeWidth: 2,
                              ),
                            )
                          : Icon(
                              Icons.check_circle,
                              color: context.appColors.secondary,
                            ),
                    ),
                  );
                },
              ),
            ],
          ),
        const VerticalGap.small(),
        if (_selectedEventId.isNotEmpty) ...[
          Row(
            children: [
              AppText.bodySmall(
                'Players in selected event',
                fontWeight: FontWeight.bold,
              ),
              const Spacer(),
              AppButton.primary(
                label: _copyingAll
                    ? (_copyTotal > 0
                          ? 'Adding $_copiedSoFar/$_copyTotal'
                          : 'Adding...')
                    : 'Add all',
                icon: Icons.group_add,
                isLoading: _copyingAll,
                disabled: _copyingAll || _loadingPlayers,
                onPressed: _copyAll,
                size: AppButtonSize.compact,
              ),
            ],
          ),
          const VerticalGap.tiny(),
          // A Material rather than a decorated Container: the switch tile
          // below paints its ink on the nearest Material ancestor, so a
          // coloured box in between would hide it.
          Material(
            color: context.appColors.surface,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _useTopNFilter,
                    activeTrackColor: context.appColors.secondary,
                    onChanged: (v) => setState(() => _useTopNFilter = v),
                    title: AppText.bodySmall(
                      'Only include Top N players',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (_useTopNFilter)
                    TextFormField(
                      controller: _topNController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Top N',
                        hintText: 'e.g. 8',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                ],
              ),
            ),
          ),
          const VerticalGap.tiny(),
          if (_loadingPlayers)
            Center(
              child: Column(
                children: [
                  const CircularProgressIndicator.adaptive(),
                  const VerticalGap.small(),
                  AppText.bodySmall(
                    'Loading players...',
                    color: context.appColors.textMuted,
                  ),
                ],
              ),
            )
          else if (_players.isEmpty)
            AppText.bodySmall('No players found in this event.')
          else
            (() {
              final List<LeaguePlayer> filteredPlayers = _filteredPlayers();
              // Same fix as the events list above: no nested scrollable, so
              // the sheet's own scroll can reach every player in the list.
              return ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredPlayers.length,
                itemBuilder: (context, index) {
                  final LeaguePlayer player = filteredPlayers[index];
                  final String uid = (player.uid ?? '').trim();
                  final bool already = _imported.contains(uid);
                  final bool loading = _importingSingle.contains(uid);
                  final String name = (player.displayName ?? uid).trim();
                  final int? placement = _placementByUid[uid];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: AppText.bodySmall(
                        name.isEmpty ? uid : name,
                        fontWeight: FontWeight.bold,
                      ),
                      subtitle: AppText.bodySmall(
                        [
                          if (placement != null) '#$placement',
                          if (player.division?.isNotEmpty == true)
                            'Division ${player.division}'
                          else if (player.isDummy == true)
                            'Dummy player'
                          else
                            'dgputt user',
                        ].join(' • '),
                      ),
                      trailing: already
                          ? AppText.bodySmall(
                              'Added',
                              color: context.appColors.success,
                              fontWeight: FontWeight.bold,
                            )
                          : AppButton.primary(
                              label: loading ? 'Adding...' : 'Add',
                              size: AppButtonSize.compact,
                              isLoading: loading,
                              disabled: loading || uid.isEmpty,
                              onPressed: () => _copySingle(uid),
                            ),
                    ),
                  );
                },
              );
            })(),
        ],
      ],
    );
  }
}
