import 'package:dgputt/components/game_listtile.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/compete/matches/cornhole_match_screen.dart';
import 'package:dgputt/screens/compete/matches/jyly_match_screen.dart';
import 'package:dgputt/screens/compete/matches/match_format_registry.dart';
import 'package:dgputt/screens/compete/matches/match_guest_setup.dart';
import 'package:dgputt/screens/compete/matches/match_setup_coordinator.dart';
import 'package:dgputt/screens/compete/matches/widgets/match_setup_widgets.dart';
import 'package:dgputt/screens/compete/matches/sevens_match_screen.dart';
import 'package:dgputt/services/compete/compete_match_service.dart';
import 'package:dgputt/services/compete/match_distances.dart';
import 'package:dgputt/services/compete/match_setup_service.dart';
import 'package:dgputt/services/compete/standalone_match_creator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// How the match counts: rated affects the player rating, casual does not, and
/// handicap lets each player use their own distance (always unrated).
enum MatchSettingMode {
  rated,
  casual,
  handicap;

  /// The mode a match with these flags was played under. Handicap wins over
  /// the rated flag, since a handicap match is never rated.
  static MatchSettingMode of({
    required bool isHandicap,
    required bool isRated,
  }) {
    if (isHandicap) return MatchSettingMode.handicap;
    return isRated ? MatchSettingMode.rated : MatchSettingMode.casual;
  }
}

/// The settings a finished match hands to the setup screen so the next one can
/// be set up from where the last one left off.
///
/// Distances are given from the current player's point of view:
/// [player1DistanceIndex] is theirs, [player2DistanceIndex] the opponent's.
@immutable
class NewMatchPrefill {
  const NewMatchPrefill({
    required this.formatType,
    this.settingMode = MatchSettingMode.rated,
    this.distanceIndex,
    this.player1DistanceIndex,
    this.player2DistanceIndex,
    this.opponentUid = '',
    this.opponentName = '',
  });

  /// The prefill for playing this match again, stated from [viewerUid]'s side
  /// rather than the stored player1/player2 order.
  ///
  /// A finished match is stored as challenger-then-opponent, but the player
  /// setting up the next one is only ever one of the two - so whoever they are,
  /// the *other* side is the opponent and their own distance is player 1's. The
  /// distances are given in stored order and swapped along with the names.
  factory NewMatchPrefill.fromViewer({
    required String formatType,
    required MatchSettingMode settingMode,
    required String viewerUid,
    required String player1Uid,
    required String player1Name,
    required String player2Uid,
    required String player2Name,
    int? distanceIndex,
    int? player1DistanceIndex,
    int? player2DistanceIndex,
  }) {
    final bool viewerIsPlayer2 =
        viewerUid.isNotEmpty && viewerUid == player2Uid;
    return NewMatchPrefill(
      formatType: formatType,
      settingMode: settingMode,
      distanceIndex: distanceIndex,
      player1DistanceIndex: viewerIsPlayer2
          ? player2DistanceIndex
          : player1DistanceIndex,
      player2DistanceIndex: viewerIsPlayer2
          ? player1DistanceIndex
          : player2DistanceIndex,
      opponentUid: viewerIsPlayer2 ? player1Uid : player2Uid,
      opponentName: viewerIsPlayer2 ? player1Name : player2Name,
    );
  }

  final String formatType;
  final MatchSettingMode settingMode;
  final int? distanceIndex;
  final int? player1DistanceIndex;
  final int? player2DistanceIndex;
  final String opponentUid;
  final String opponentName;

  bool get isGuestOpponent => opponentUid.startsWith('dummy_');

  /// A dgputt player we can start against right away, as opposed to a guest or
  /// a missing opponent.
  bool get hasPlayerOpponent =>
      opponentUid.isNotEmpty && opponentName.isNotEmpty && !isGuestOpponent;
}

/// Common setup screen for every match format. Format, match settings and
/// opponent are picked here; the format screens only run the match itself.
class NewMatchScreen extends StatefulWidget {
  const NewMatchScreen({super.key, this.prefill});

  /// Carried over from a finished match: same format, settings and opponent,
  /// all still editable here.
  final NewMatchPrefill? prefill;

  @override
  State<NewMatchScreen> createState() => _NewMatchScreenState();
}

class _NewMatchScreenState extends State<NewMatchScreen> {
  static const int _defaultDistanceIndex = MatchDistances.defaultIndex;
  static const int _jylyStartDistanceIndex = MatchDistances.jylyStartIndex;
  static const int _jylyMinMaxDistanceIndex = 5;
  static const int _jylyMaxDistanceIndex = 11;

  final DatabaseReference _db = FirebaseDatabase.instance.ref();
  late final MatchSetupCoordinator _setup = MatchSetupCoordinator(
    db: _db,
    onChanged: () {
      if (mounted) setState(() {});
    },
  );

  String? _formatType;
  MatchSettingMode _settingMode = MatchSettingMode.rated;
  int _distanceIndex = _defaultDistanceIndex;
  int _distanceIndex1 = _defaultDistanceIndex;
  int _distanceIndex2 = _defaultDistanceIndex;
  bool _jylyLong = false;
  int _jylyMaxDistanceIndex1 = _jylyMaxDistanceIndex;
  int _jylyMaxDistanceIndex2 = _jylyMaxDistanceIndex;
  ChallengeableUser? _selectedOpponent;

  /// The opponent from the match we came from: picking them again starts the
  /// match on the spot instead of sending a challenge, since they are already
  /// standing next to the player.
  String _instantOpponentUid = '';
  bool _isStartingMatch = false;

  List<Game> get _formats => MatchFormatRegistry.createGames;
  MatchOpponentEntryMode get _entryMode => _setup.entryMode;
  bool get _isGuest => _entryMode == MatchOpponentEntryMode.dummy;
  bool get _isHandicap => _settingMode == MatchSettingMode.handicap;
  bool get _isJyly => _formatType == MatchFormatRegistry.jyly;
  String get _guestName => _setup.dummyOpponentController.text.trim();

  @override
  void initState() {
    super.initState();
    _applyPrefill();
    _bootstrap();
  }

  void _applyPrefill() {
    final NewMatchPrefill? prefill = widget.prefill;
    if (prefill == null) return;

    _formatType = prefill.formatType == MatchFormatRegistry.jylyLong
        ? MatchFormatRegistry.jyly
        : prefill.formatType;
    _jylyLong = prefill.formatType == MatchFormatRegistry.jylyLong;
    _settingMode = prefill.settingMode;

    if (_isJyly) {
      // Only carried from a match that actually had a per-player max. Normal
      // and long jyly walk a fixed ladder, so their stored distance is its
      // start rung - reading that as a max would preselect the lowest one the
      // moment the player switched this match to Handicap.
      final bool carriesMax = prefill.settingMode == MatchSettingMode.handicap;
      _jylyMaxDistanceIndex1 = _clampJylyMax(
        (carriesMax ? prefill.player1DistanceIndex : null) ??
            _jylyMaxDistanceIndex,
      );
      _jylyMaxDistanceIndex2 = _clampJylyMax(
        (carriesMax ? prefill.player2DistanceIndex : null) ??
            _jylyMaxDistanceIndex,
      );
    } else {
      _distanceIndex =
          prefill.distanceIndex ??
          prefill.player1DistanceIndex ??
          _defaultDistanceIndex;
      _distanceIndex1 = prefill.player1DistanceIndex ?? _distanceIndex;
      _distanceIndex2 = prefill.player2DistanceIndex ?? _distanceIndex;
    }

    if (prefill.isGuestOpponent && prefill.opponentName.isNotEmpty) {
      _setup.entryMode = MatchOpponentEntryMode.dummy;
      _setup.dummyOpponentController.text = prefill.opponentName;
      if (_settingMode == MatchSettingMode.rated) {
        _settingMode = MatchSettingMode.casual;
      }
    }
  }

  Future<void> _bootstrap() async {
    await _setup.bootstrap(currentUser: FirebaseAuth.instance.currentUser);
    final NewMatchPrefill? prefill = widget.prefill;
    if (!mounted || prefill == null || !prefill.hasPlayerOpponent) return;

    final int rating = await MatchSetupService.resolvePlayerRating(
      db: _db,
      uid: prefill.opponentUid,
    );
    if (!mounted) return;
    setState(() {
      _instantOpponentUid = prefill.opponentUid;
      _selectedOpponent = ChallengeableUser(
        uid: prefill.opponentUid,
        name: prefill.opponentName,
        rating: rating,
      );
    });
  }

  int _clampJylyMax(int index) =>
      index.clamp(_jylyMinMaxDistanceIndex, _jylyMaxDistanceIndex);

  @override
  void dispose() {
    _setup.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final List<String> distances = settings.dst;

    return Scaffold(
      backgroundColor: context.appColors.background,
      appBar: AppBar(title: AppText.heading2('New match')),
      body: _setup.loadingSetup
          ? const Center(child: CircularProgressIndicator.adaptive())
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: context.appDimensions.paddingPage.copyWith(
                      top: context.appSpacing.verticalSm,
                      bottom: context.appSpacing.verticalSm,
                    ),
                    children: [
                      _formatSection(),
                      const VerticalGap.small(),
                      _matchSettingsSection(distances),
                      const VerticalGap.small(),
                      _opponentSection(),
                    ],
                  ),
                ),
                _bottomAction(),
              ],
            ),
    );
  }

  // ---------------------------------------------------------------- format

  Widget _formatSection() {
    return MatchSetupCard(
      children: [
        const MatchSetupHeading(
          'Format',
          info: MatchFormatRegistry.aboutGameFormatsText,
        ),
        const VerticalGap.tiny(),
        SizedBox(
          // Square tiles three section gaps tall, so the row stays on the
          // spacing scale instead of a hand-picked height.
          height: context.appSpacing.verticalLg * 3,
          child: Row(
            children: [
              for (int index = 0; index < _formats.length; index++)
                Expanded(
                  // Square tiles, centred in their share of the row, so the
                  // spare width lands as even padding between them.
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: GameListTile(
                        games: _formats,
                        index: index,
                        locked: false,
                        selected: _formatType == _formats[index].dbString,
                        press: () => _selectFormat(_formats[index].dbString),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _selectFormat(String type) {
    setState(() {
      _formatType = type;
      _distanceIndex = _defaultDistanceIndex;
      _distanceIndex1 = _defaultDistanceIndex;
      _distanceIndex2 = _defaultDistanceIndex;
      _jylyLong = false;
      _jylyMaxDistanceIndex1 = _jylyMaxDistanceIndex;
      _jylyMaxDistanceIndex2 = _jylyMaxDistanceIndex;
    });
  }

  // -------------------------------------------------------- match settings

  Widget _matchSettingsSection(List<String> distances) {
    return MatchSetupCard(
      children: [
        const MatchSetupHeading(
          'Match settings',
          info:
              'Rated matches affect your match rating.\n\n'
              'Casual matches are played without rating.\n\n'
              'Handicap lets each player putt from their own distance. '
              'Handicap matches are always unrated.',
        ),
        const VerticalGap.tiny(),
        Row(
          children: [
            for (final MatchSettingMode mode in MatchSettingMode.values) ...[
              Expanded(
                child: MatchChoiceChip(
                  label: _settingModeLabel(mode),
                  selected: _settingMode == mode,
                  disabled: mode == MatchSettingMode.rated && _isGuest,
                  onTap: () => setState(() => _settingMode = mode),
                ),
              ),
              if (mode != MatchSettingMode.values.last)
                const HorizontalGap.small(),
            ],
          ],
        ),
        if (_isGuest) ...[
          const VerticalGap.tiny(),
          AppText.bodySmall(
            'Matches against a guest are always unrated.',
            color: context.appColors.textMuted,
          ),
        ],
        if (_formatType != null) ...[
          const VerticalGap.small(),
          _distanceSubsection(distances),
        ],
      ],
    );
  }

  String _settingModeLabel(MatchSettingMode mode) {
    return switch (mode) {
      MatchSettingMode.rated => 'Rated',
      MatchSettingMode.casual => 'Casual',
      MatchSettingMode.handicap => 'Handicap',
    };
  }

  // -------------------------------------------------------------- distance

  Widget _distanceSubsection(List<String> distances) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall(
          'Distance',
          fontWeight: FontWeight.bold,
          color: context.appColors.textMuted,
        ),
        const VerticalGap.tiny(),
        if (_isJyly)
          _jylyDistanceControls(distances)
        else if (_isHandicap)
          _handicapDistancePair(
            prefix: 'Putt from',
            distances: distances,
            indexes: _fullDistanceIndexes(distances),
            playerIndex: _distanceIndex1,
            opponentIndex: _distanceIndex2,
            onPlayerSelected: (index) =>
                setState(() => _distanceIndex1 = index),
            onOpponentSelected: (index) =>
                setState(() => _distanceIndex2 = index),
          )
        else
          MatchDistancePicker(
            label: 'Putt from',
            distances: distances,
            indexes: _fullDistanceIndexes(distances),
            selectedIndex: _distanceIndex,
            onSelected: (index) => setState(() => _distanceIndex = index),
          ),
      ],
    );
  }

  Widget _jylyDistanceControls(List<String> distances) {
    if (!_isHandicap) {
      return Row(
        children: [
          Expanded(
            child: MatchChoiceChip(
              label: 'Normal',
              selected: !_jylyLong,
              onTap: () => setState(() => _jylyLong = false),
            ),
          ),
          const HorizontalGap.small(),
          Expanded(
            child: MatchChoiceChip(
              label: 'Long',
              selected: _jylyLong,
              onTap: () => setState(() => _jylyLong = true),
            ),
          ),
        ],
      );
    }

    return _handicapDistancePair(
      prefix: 'Starting from',
      distances: distances,
      indexes: List<int>.generate(
        _jylyMaxDistanceIndex - _jylyMinMaxDistanceIndex + 1,
        (offset) => _jylyMinMaxDistanceIndex + offset,
      ),
      playerIndex: _jylyMaxDistanceIndex1,
      opponentIndex: _jylyMaxDistanceIndex2,
      onPlayerSelected: (index) =>
          setState(() => _jylyMaxDistanceIndex1 = index),
      onOpponentSelected: (index) =>
          setState(() => _jylyMaxDistanceIndex2 = index),
    );
  }

  /// Handicap needs a distance per player: one full-width row each, with the
  /// player named inside the selector ahead of what the distance means.
  Widget _handicapDistancePair({
    required String prefix,
    required List<String> distances,
    required List<int> indexes,
    required int playerIndex,
    required int opponentIndex,
    required ValueChanged<int> onPlayerSelected,
    required ValueChanged<int> onOpponentSelected,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MatchDistancePicker(
          label: '${_setup.playerName} - $prefix',
          distances: distances,
          indexes: indexes,
          selectedIndex: playerIndex,
          onSelected: onPlayerSelected,
        ),
        const VerticalGap.tiny(),
        MatchDistancePicker(
          label: '$_opponentLabel - $prefix',
          distances: distances,
          indexes: indexes,
          selectedIndex: opponentIndex,
          onSelected: onOpponentSelected,
        ),
      ],
    );
  }

  List<int> _fullDistanceIndexes(List<String> distances) =>
      List<int>.generate(distances.length, (index) => index);

  String get _opponentLabel {
    if (_isGuest) {
      return _guestName.isEmpty ? 'Guest' : _guestName;
    }
    return _selectedOpponent?.name ?? 'Opponent';
  }

  // -------------------------------------------------------------- opponent

  Widget _opponentSection() {
    return MatchSetupCard(
      children: [
        const MatchSetupHeading(
          'Opponent',
          info:
              'Choose a dgputt player to send a challenge.\n\n'
              'Or add a guest to play right away against someone without a '
              'dgputt account. Guest matches are always unrated.',
        ),
        const VerticalGap.tiny(),
        Row(
          children: [
            Expanded(
              child: MatchChoiceChip(
                label: 'dgputt player',
                selected: !_isGuest,
                onTap: () => _setEntryMode(MatchOpponentEntryMode.challenge),
              ),
            ),
            const HorizontalGap.small(),
            Expanded(
              child: MatchChoiceChip(
                label: 'Guest',
                selected: _isGuest,
                onTap: () => _setEntryMode(MatchOpponentEntryMode.dummy),
              ),
            ),
          ],
        ),
        const VerticalGap.small(),
        if (_isGuest)
          TextField(
            controller: _setup.dummyOpponentController,
            decoration: matchSetupFieldDecoration(
              context,
              label: 'Guest name',
              icon: Icons.person_outline,
            ),
            onChanged: (_) => setState(() {}),
          )
        else ...[
          TextField(
            controller: _setup.searchController,
            decoration: matchSetupFieldDecoration(
              context,
              label: 'Search for name or email',
              icon: Icons.search,
            ),
            onChanged: _setup.onSearchChanged,
          ),
          const VerticalGap.small(),
          if (_setup.searchWord.length >= 3)
            MatchPlayerList(
              future: _setup.searchFuture,
              emptyLabel: 'No players found.',
              selectedUid: _selectedOpponent?.uid,
              onSelected: _selectOpponent,
            )
          else
            MatchPlayerList(
              future: _setup.recentOpponentsFuture,
              heading: 'Recent opponents',
              emptyLabel: 'No recent opponents yet.',
              selectedUid: _selectedOpponent?.uid,
              onSelected: _selectOpponent,
              // The opponent we came from leads the list even before the
              // finished match has landed in the recent-opponents index.
              pinned: _selectedOpponent?.uid == _instantOpponentUid
                  ? _selectedOpponent
                  : null,
            ),
        ],
      ],
    );
  }

  void _selectOpponent(ChallengeableUser user) {
    setState(() => _selectedOpponent = user);
  }

  void _setEntryMode(MatchOpponentEntryMode mode) {
    setState(() {
      _setup.entryMode = mode;
      if (mode == MatchOpponentEntryMode.dummy &&
          _settingMode == MatchSettingMode.rated) {
        _settingMode = MatchSettingMode.casual;
      }
    });
  }

  // ------------------------------------------------------------ selection

  // ----------------------------------------------------------- bottom CTA

  Widget _bottomAction() {
    final String? missing = _missingSelectionLabel;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.appDimensions.paddingPage.left,
        vertical: context.appSpacing.verticalSm,
      ),
      decoration: BoxDecoration(
        color: context.appColors.background,
        border: Border(
          top: BorderSide(
            color: context.appColors.textMuted.withValues(alpha: 0.12),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          child: AppButton.primary(
            label: missing ?? _readyActionLabel,
            disabled: missing != null,
            isLoading: _setup.isSendingChallenge || _isStartingMatch,
            onPressed: missing != null ? null : _submit,
          ),
        ),
      ),
    );
  }

  String? get _missingSelectionLabel {
    if (_formatType == null) return 'Choose a game';
    if (_isGuest) {
      return _guestName.isEmpty ? 'Enter a guest name' : null;
    }
    return _selectedOpponent == null ? 'Select an opponent' : null;
  }

  String get _readyActionLabel {
    if (_isGuest) return 'Start match with $_guestName';
    final String name = _selectedOpponent?.name ?? '';
    return _startsImmediately
        ? 'Start match with $name'
        : 'Send challenge to $name';
  }

  /// The opponent we just played is here in person, so there is nothing to wait
  /// for - the match starts as soon as the button is pressed.
  bool get _startsImmediately =>
      _instantOpponentUid.isNotEmpty &&
      _selectedOpponent?.uid == _instantOpponentUid;

  // --------------------------------------------------------- setup values

  String get _challengeType {
    if (_isJyly && _jylyLong && !_isHandicap) {
      return MatchFormatRegistry.jylyLong;
    }
    return _formatType!;
  }

  String get _jylyGameMode {
    if (_isHandicap) return 'handicap';
    return _jylyLong ? 'long' : 'normal';
  }

  int get _player1DistanceIndex {
    if (_isJyly) {
      return _isHandicap ? _jylyMaxDistanceIndex1 : _jylyStartDistanceIndex;
    }
    return _isHandicap ? _distanceIndex1 : _distanceIndex;
  }

  int get _player2DistanceIndex {
    if (_isJyly) {
      return _isHandicap ? _jylyMaxDistanceIndex2 : _jylyStartDistanceIndex;
    }
    return _isHandicap ? _distanceIndex2 : _distanceIndex;
  }

  /// The match's one distance, for the formats and settings that share one.
  /// Where the two sides differ (handicap), player 1's stands for the match -
  /// the same convention the match payloads store.
  int get _sharedDistanceIndex => _player1DistanceIndex;

  // ---------------------------------------------------------------- submit

  Future<void> _submit() async {
    if (_formatType == null) return;
    if (_isGuest) {
      _startGuestMatch();
      return;
    }
    if (_startsImmediately) {
      await _startMatchNow();
      return;
    }
    await _sendChallenge();
  }

  Future<void> _startMatchNow() async {
    final ChallengeableUser? opponent = _selectedOpponent;
    final String type = _challengeType;
    final MatchFormatDefinition? format = MatchFormatRegistry.byType(type);
    if (opponent == null || format == null || _isStartingMatch) return;
    if (_setup.playerUid.isEmpty) return;

    setState(() => _isStartingMatch = true);
    try {
      final String matchId = await StandaloneMatchCreator.createActiveMatch(
        db: _db,
        type: type,
        challengerUid: _setup.playerUid,
        challengerName: _setup.playerName,
        opponentUid: opponent.uid,
        opponentName: opponent.name,
        isHandicap: _isHandicap,
        isRated: _settingMode == MatchSettingMode.rated,
        distanceIndex: _sharedDistanceIndex,
        player1DistanceIndex: _player1DistanceIndex,
        player2DistanceIndex: _player2DistanceIndex,
        pointsToWin: 11,
        losingScore: 7,
        starterUid: _setup.chooseStarter(opponent.uid),
      );

      final DataSnapshot snapshot = await CompeteMatchService.matchRef(
        _db,
        matchId,
      ).get();
      if (!mounted) return;
      final Map<dynamic, dynamic> raw = snapshot.value is Map
          ? Map<dynamic, dynamic>.from(snapshot.value! as Map<dynamic, dynamic>)
          : <dynamic, dynamic>{'id': matchId};

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => format.buildActiveMatchPage(
            MatchFormatRouteContext(
              db: _db,
              matchId: matchId,
              challengeId: '',
              raw: raw,
            ),
          ),
        ),
      );
    } catch (error) {
      debugPrint('[dgputt match] start error: $error');
      if (!mounted) return;
      setState(() => _isStartingMatch = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: AppText.bodySmall(
            "Couldn't start the match. Please try again.",
          ),
        ),
      );
    }
  }

  Future<void> _sendChallenge() async {
    final ChallengeableUser? opponent = _selectedOpponent;
    final String type = _challengeType;
    final MatchFormatDefinition? format = MatchFormatRegistry.byType(type);
    if (opponent == null || format == null) return;

    final MatchSetupSendResult result = await _setup.sendChallenge(
      type: type,
      opponent: opponent,
      buildExtraData: (String starterUid) => format.buildChallengeExtraData(
        MatchChallengeSetupData(
          isHandicap: _isHandicap,
          isRated: _settingMode == MatchSettingMode.rated,
          starterUid: starterUid,
          distanceIndex: _sharedDistanceIndex,
          player1DistanceIndex: _player1DistanceIndex,
          player2DistanceIndex: _player2DistanceIndex,
          pointsToWin: _formatType == MatchFormatRegistry.cornhole ? 11 : null,
          losingScore: _formatType == MatchFormatRegistry.sevens ? 7 : null,
          gameMode: _isJyly ? _jylyGameMode : null,
        ),
      ),
    );

    if (!mounted) return;
    if (result.isSuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: AppText.bodySmall('Challenge sent to ${opponent.name}'),
        ),
      );
      Navigator.of(context).maybePop();
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppText.bodySmall(
          result.errorMessage ?? 'Failed to create challenge.',
        ),
      ),
    );
  }

  void _startGuestMatch() {
    final String guestName = _guestName;
    if (guestName.isEmpty) return;

    final MatchGuestSetup guestSetup = MatchGuestSetup(
      guestName: guestName,
      isHandicap: _isHandicap,
      distanceIndex: _sharedDistanceIndex,
      player1DistanceIndex: _player1DistanceIndex,
      player2DistanceIndex: _player2DistanceIndex,
    );

    final Widget? screen = switch (_formatType) {
      MatchFormatRegistry.cornhole => CornholeMatchScreen(
        guestSetup: guestSetup,
      ),
      MatchFormatRegistry.sevens => SevensMatchScreen(guestSetup: guestSetup),
      MatchFormatRegistry.jyly => JylyMatchScreen(
        initialGameMode: _jylyGameMode,
        guestSetup: guestSetup,
      ),
      _ => null,
    };
    if (screen == null) return;

    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => screen));
  }
}
