import 'package:dgputt/models/round/round.dart'
    show Stance, StanceX, Style, StyleX;

/// The one thing an experiment changes.
enum LabParameter {
  putter('Putter', 'putter', 'putters', []),
  stance('Stance', 'stance', 'stances', []),
  style('Throwing style', 'style', 'styles', []),
  aimPoint('Aim point', 'aim point', 'aim points', [
    'High chains',
    'Center chains',
  ]),
  routine('Routine', 'routine', 'routines', ['Full routine', 'No routine']),
  music('Music', 'one', 'options', ['Music', 'No music']),
  other('Something else', 'one', 'options', ['', '']);

  const LabParameter(this.label, this.noun, this.plural, this.suggestions);

  final String label;

  /// Completes "Pick the ... you like".
  final String noun;

  /// Completes "6 ...".
  final String plural;

  /// Completes "If one ... is better".
  String get single => noun == 'one' ? 'option' : noun;

  String get battleTitle =>
      this == LabParameter.other ? 'Battle' : '$label battle';

  /// What the options start as when the player types them.
  final List<String> suggestions;

  /// Fixed options to pick from; empty when they are putters or typed.
  List<String> get choices => switch (this) {
    LabParameter.stance => [for (final Stance s in Stance.values) s.label],
    LabParameter.style => [for (final Style s in Style.values) s.label],
    _ => const [],
  };

  bool get isTyped => suggestions.isNotEmpty;

  static LabParameter parse(Object? name) => values.firstWhere(
    (LabParameter p) => p.name == name,
    orElse: () => other,
  );
}

/// Names the options: A, B, C and so on.
const String labLetters = 'ABCDEFGHIJ';

/// Which option is next. Every order is made of blocks with as many sets of
/// each option, all from the same distance, so the comparison stays fair.
enum LabOrder {
  balancedSets('Balanced', 'None always goes first. Best for most tests.'),
  alternatingSets('Alternating', 'The same round again and again.'),
  randomSets(
    'Random',
    'The strictest test. For things that are quick to switch.',
  ),
  oneAtATime(
    'One at a time',
    '50 putts with each at a time. Less reliable. Use it for warm or cold.',
  );

  const LabOrder(this.label, this.description);

  final String label;
  final String description;

  /// How it goes with this many options, like `ABBA`. `?` stands for any, and
  /// `…` for the ones there is no room for.
  String example(int options) {
    final int shown = options.clamp(2, 3);
    final String more = options > shown ? '…' : '';
    final String round = labLetters.substring(0, shown);
    return switch (this) {
      balancedSets => '$round$more${round.split('').reversed.join()}',
      alternatingSets => options == 2 ? '$round$round' : '$round$more',
      randomSets => '${'?' * shown}$more',
      oneAtATime =>
        '${[for (final String l in round.split('')) l * 2].join()}$more',
    };
  }

  bool get isRandom => this == randomSets;

  static LabOrder parse(Object? name) => values.firstWhere(
    (LabOrder o) => o.name == name,
    orElse: () => balancedSets,
  );
}

/// All options in a random order, always the same for the same [seed].
List<int> labShuffled(int count, String seed) {
  final List<int> all = [for (int i = 0; i < count; i++) i];
  for (int i = count - 1; i > 0; i--) {
    final int j = _seed('$seed/$i') % (i + 1);
    final int moved = all[i];
    all[i] = all[j];
    all[j] = moved;
  }
  return all;
}

/// FNV-1a: the same on every phone, which hashCode does not promise.
int _seed(String text) {
  int hash = 0x811c9dc5;
  for (final int unit in text.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  // The low bits alone are not mixed well enough.
  return (hash ^ (hash >> 15)) & 0x7fffffff;
}

/// One of the things compared.
class LabOption {
  const LabOption(this.name, {this.putterId});

  final String name;
  final String? putterId;

  static LabOption fromJson(Object? json) => json is Map
      ? LabOption('${json['name'] ?? ''}', putterId: json['putter'] as String?)
      : const LabOption('');

  Map<String, Object?> toJson() => {'name': name, 'putter': ?putterId};
}

/// Putts taken in a row with one option from one distance.
typedef LabSet = ({int option, int distanceIndex, int hits});

/// One visit to the basket.
class LabSession {
  const LabSession({
    required this.id,
    required this.run,
    required this.startedAt,
    required this.finishedAt,
    required this.puttsPerSet,
    required this.sets,
    this.counted = false,
  });

  final String id;

  /// Which run of the experiment it belongs to; a reset starts the next.
  final int run;
  final int startedAt;
  final int finishedAt;
  final int puttsPerSet;
  final List<LabSet> sets;

  /// Whether its putts are already in the player's statistics.
  final bool counted;

  int get putts => sets.length * puttsPerSet;

  static LabSession? fromJson(String id, Object? json) {
    if (json is! Map) return null;
    final String options = '${json['options'] ?? ''}';
    final List<int> hits = _ints(json['hits']);
    final List<int> distances = _ints(json['distances']);
    if (hits.length != options.length || distances.length != options.length) {
      return null;
    }
    return LabSession(
      id: id,
      run: _int(json['run']),
      startedAt: _int(json['startedAt']),
      finishedAt: _int(json['finishedAt']),
      puttsPerSet: _int(json['puttsPerSet']),
      counted: json['counted'] == true,
      sets: [
        for (int i = 0; i < hits.length; i++)
          (
            option: labLetters.indexOf(options[i]).clamp(0, 9),
            distanceIndex: distances[i],
            hits: hits[i],
          ),
      ],
    );
  }

  Map<String, Object?> toJson() => {
    'run': run,
    'startedAt': startedAt,
    'finishedAt': finishedAt,
    'puttsPerSet': puttsPerSet,
    'options': [for (final LabSet s in sets) labLetters[s.option]].join(),
    'distances': [for (final LabSet s in sets) s.distanceIndex],
    'hits': [for (final LabSet s in sets) s.hits],
    if (counted) 'counted': true,
  };

  LabSession copyWith({List<LabSet>? sets, int? finishedAt, bool? counted}) =>
      LabSession(
        id: id,
        run: run,
        startedAt: startedAt,
        finishedAt: finishedAt ?? this.finishedAt,
        puttsPerSet: puttsPerSet,
        sets: sets ?? this.sets,
        counted: counted ?? this.counted,
      );
}

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

/// A list comes back as a map when most of it is missing.
List<int> _ints(Object? node) =>
    node is List ? [for (final Object? v in node) _int(v)] : const [];

/// A question about the player's putting: which of the options hits more.
class LabExperiment {
  const LabExperiment({
    required this.id,
    required this.parameter,
    required this.options,
    required this.distances,
    required this.puttsPerSet,
    required this.order,
    required this.createdAt,
    this.sealed = false,
    this.countInProgress = true,
    this.run = 1,
    this.guess,
    this.finished = false,
    this.sessions = const [],
  });

  static const int minOptions = 2;
  static const int maxOptions = 10;

  static const int maxDistances = 3;
  static const int minPuttsPerSet = 1;
  static const int maxPuttsPerSet = 10;

  /// More of the same putter than this is a lot to carry.
  static const int maxPuttsPerPutter = 5;

  /// [LabOrder.oneAtATime] switches after this many putts.
  static const int _puttsAtATime = 50;

  /// Results opened before there was an answer, or without a guess.
  static const int openedWithoutGuess = -1;

  /// A guess of "no difference", the number after the last option.
  int get guessedNone => options.length;

  final String id;
  final LabParameter parameter;

  /// Two to ten: A, B and so on.
  final List<LabOption> options;

  /// Indexes into the distance ladder.
  final List<int> distances;
  final int puttsPerSet;
  final LabOrder order;
  final int createdAt;

  /// Results stay hidden while putting, and until the player opens them.
  final bool sealed;
  final bool countInProgress;
  final int run;

  /// What the player guessed before sealed results were opened: an option,
  /// [guessedNone], or [openedWithoutGuess]. Null while they are unopened.
  final int? guess;

  /// The player is satisfied with the answer as it stands.
  final bool finished;

  /// Every session of every run, oldest first.
  final List<LabSession> sessions;

  String get title => switch (options.length) {
    > 3 =>
      '${options[0].name}, ${options[1].name} and ${options.length - 2} more',
    _ =>
      '${[for (final LabOption o in options.take(options.length - 1)) o.name].join(', ')}'
          ' or ${options.last.name}',
  };

  /// What the setup starts with. Most players have one of each putter. A stance
  /// can take a whole stack.
  static int usualPuttsPerSet(LabParameter parameter) =>
      parameter == LabParameter.putter ? 1 : 5;

  /// Sealed, and the player has not seen the answer.
  bool get isUnopened => sealed && guess == null;

  /// All options are thrown, and then the misses or hits are tapped. Only discs
  /// can show what missed, so anything else is putted set by set.
  bool get allAtOnce => parameter == LabParameter.putter;

  /// Scored as made or missed.
  bool get byPutt => puttsPerSet == 1;

  List<LabSession> sessionsOf(int run) => [
    for (final LabSession s in sessions)
      if (s.run == run && s.sets.isNotEmpty) s,
  ];

  List<LabSession> get current => sessionsOf(run);

  /// The option and distance of set number [index] of this run, from 0. Always
  /// the same for the same set, so undo and a new session just carry on.
  ({int option, int distanceIndex}) plan(int index) {
    final int count = options.length;
    // Sets with each option in a block.
    final int each = switch (order) {
      LabOrder.alternatingSets => 1,
      LabOrder.randomSets when _byRound => 1,
      LabOrder.oneAtATime => (_puttsAtATime / puttsPerSet).ceil(),
      _ => 2,
    };
    final int block = index ~/ (count * each);
    final int at = index % (count * each);
    final int option = switch (order) {
      LabOrder.balancedSets => at < count ? at : 2 * count - 1 - at,
      LabOrder.randomSets when count == 2 && _byRound =>
        (at + _seed('$id/$run/$block')) % 2,
      LabOrder.randomSets when count == 2 =>
        _shuffles[_seed('$id/$run/$block') % _shuffles.length][at],
      LabOrder.randomSets => labShuffled(count, '$id/$run/$block')[at],
      _ => at ~/ each,
    };
    return (option: option, distanceIndex: distances[block % distances.length]);
  }

  /// Whether random takes every option once before any comes back. With one of
  /// each putter all are thrown first, and with many options a longer wait
  /// would leave one out for too long.
  bool get _byRound =>
      options.length > 2 || (parameter == LabParameter.putter && byPutt);

  /// Every way to put two of A and two of B in a row.
  static const List<List<int>> _shuffles = [
    [0, 0, 1, 1],
    [0, 1, 0, 1],
    [0, 1, 1, 0],
    [1, 0, 0, 1],
    [1, 0, 1, 0],
    [1, 1, 0, 0],
  ];

  static LabExperiment? fromJson(String id, Object? json, Object? sessions) {
    if (json is! Map) return null;
    final List<int> distances = _ints(json['distances']);
    // The first experiments had two options, saved as a and b.
    final List<LabOption> options = [
      for (final Object? option in switch (json['options']) {
        final List<Object?> all => all,
        _ => [json['a'], json['b']],
      })
        LabOption.fromJson(option),
    ];
    if (distances.isEmpty ||
        options.length < minOptions ||
        options.length > maxOptions) {
      return null;
    }
    return LabExperiment(
      id: id,
      parameter: LabParameter.parse(json['parameter']),
      options: options,
      distances: distances,
      puttsPerSet: _int(json['puttsPerSet']).clamp(1, maxPuttsPerSet),
      order: LabOrder.parse(json['order']),
      createdAt: _int(json['createdAt']),
      sealed: json['sealed'] == true,
      countInProgress: json['countInProgress'] == true,
      run: _int(json['run']),
      guess: (json['guess'] as num?)?.toInt(),
      finished: json['finished'] == true,
      sessions: [
        if (sessions is Map)
          for (final MapEntry<Object?, Object?> e in sessions.entries)
            ?LabSession.fromJson('${e.key}', e.value),
      ]..sort((LabSession a, LabSession b) => a.startedAt - b.startedAt),
    );
  }

  /// Without the sessions, which are stored on their own.
  Map<String, Object?> toJson() => {
    'parameter': parameter.name,
    'options': [for (final LabOption o in options) o.toJson()],
    'distances': distances,
    'puttsPerSet': puttsPerSet,
    'order': order.name,
    'createdAt': createdAt,
    'sealed': sealed,
    'countInProgress': countInProgress,
    'run': run,
    'guess': ?guess,
    if (finished) 'finished': true,
  };

  LabExperiment copyWith({
    List<LabSession>? sessions,
    int? guess,
    bool? finished,
  }) => _with(
    sessions: sessions ?? this.sessions,
    guess: guess ?? this.guess,
    finished: finished ?? this.finished,
    run: run,
  );

  /// The same setup from zero. Sessions of earlier runs are kept.
  LabExperiment nextRun() =>
      _with(sessions: sessions, guess: null, finished: false, run: run + 1);

  LabExperiment _with({
    required List<LabSession> sessions,
    required int? guess,
    required bool finished,
    required int run,
  }) => LabExperiment(
    id: id,
    parameter: parameter,
    options: options,
    distances: distances,
    puttsPerSet: puttsPerSet,
    order: order,
    createdAt: createdAt,
    sealed: sealed,
    countInProgress: countInProgress,
    run: run,
    guess: guess,
    finished: finished,
    sessions: sessions,
  );
}
