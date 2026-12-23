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

  String get battleTitle =>
      this == LabParameter.other ? 'Battle' : '$label battle';

  /// What the two options start as when the player types them.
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

/// Which option is next. Every order is made of blocks with as many of A as of
/// B, all from the same distance, so the comparison stays fair.
enum LabOrder {
  balancedSets(
    'Balanced',
    'Neither always goes first. Best for most tests.',
    'ABBA',
  ),
  alternatingSets('Alternating', 'Switch after every set.', 'ABAB'),
  randomSets(
    'Random',
    'The strictest test. For things that are quick to switch.',
    '??',
  ),
  oneAtATime(
    'All A, then all B',
    '50 putts with each at a time. Less reliable. Use it for warm or cold.',
    'AABB',
  );

  const LabOrder(this.label, this.description, this.example);

  final String label;
  final String description;

  /// `?` stands for either.
  final String example;

  bool get isRandom => this == randomSets;

  static LabOrder parse(Object? name) => values.firstWhere(
    (LabOrder o) => o.name == name,
    orElse: () => balancedSets,
  );
}

/// One of the two things compared.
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
            option: options[i] == 'A' ? 0 : 1,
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
    'options': [for (final LabSet s in sets) 'AB'[s.option]].join(),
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

/// A question about the player's putting: which of two options hits more.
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
    this.sessions = const [],
  });

  static const int maxDistances = 3;
  static const int minPuttsPerSet = 1;
  static const int maxPuttsPerSet = 10;

  /// [LabOrder.oneAtATime] switches after this many putts.
  static const int _puttsAtATime = 50;

  /// A guess of "no difference".
  static const int guessedNone = 2;

  final String id;
  final LabParameter parameter;

  /// A and B.
  final List<LabOption> options;

  /// Indexes into the distance ladder.
  final List<int> distances;
  final int puttsPerSet;
  final LabOrder order;
  final int createdAt;

  /// Results stay hidden until there is an answer and the player has guessed.
  final bool sealed;
  final bool countInProgress;
  final int run;

  /// What the player guessed before a sealed answer was opened: an option,
  /// [guessedNone], or -1 for no guess. Null while it is unopened.
  final int? guess;

  /// Every session of every run, oldest first.
  final List<LabSession> sessions;

  String get title => '${options[0].name} or ${options[1].name}';

  /// What the setup starts with. Players own one of each putter, so they throw
  /// both and fetch them together. A stance can take a whole stack.
  static int usualPuttsPerSet(LabParameter parameter) =>
      parameter == LabParameter.putter ? 1 : 5;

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
    final int half = switch (order) {
      LabOrder.alternatingSets => 1,
      LabOrder.randomSets when _inPairs => 1,
      LabOrder.oneAtATime => (_puttsAtATime / puttsPerSet).ceil(),
      _ => 2,
    };
    final int block = index ~/ (2 * half);
    final int at = index % (2 * half);
    final int option = switch (order) {
      LabOrder.balancedSets => const [0, 1, 1, 0][at],
      LabOrder.randomSets when _inPairs => (at + _seed('$id/$run/$block')) % 2,
      LabOrder.randomSets =>
        _shuffles[_seed('$id/$run/$block') % _shuffles.length][at],
      _ => at ~/ half,
    };
    return (option: option, distanceIndex: distances[block % distances.length]);
  }

  /// With one of each putter, both are thrown before either comes back.
  bool get _inPairs => parameter == LabParameter.putter && byPutt;

  /// Every way to put two of A and two of B in a row.
  static const List<List<int>> _shuffles = [
    [0, 0, 1, 1],
    [0, 1, 0, 1],
    [0, 1, 1, 0],
    [1, 0, 0, 1],
    [1, 0, 1, 0],
    [1, 1, 0, 0],
  ];

  /// FNV-1a: the same on every phone, which hashCode does not promise.
  static int _seed(String text) {
    int hash = 0x811c9dc5;
    for (final int unit in text.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    // The low bits alone are not mixed well enough.
    return (hash ^ (hash >> 15)) & 0x7fffffff;
  }

  static LabExperiment? fromJson(String id, Object? json, Object? sessions) {
    if (json is! Map) return null;
    final List<int> distances = _ints(json['distances']);
    if (distances.isEmpty) return null;
    return LabExperiment(
      id: id,
      parameter: LabParameter.parse(json['parameter']),
      options: [LabOption.fromJson(json['a']), LabOption.fromJson(json['b'])],
      distances: distances,
      puttsPerSet: _int(json['puttsPerSet']).clamp(1, maxPuttsPerSet),
      order: LabOrder.parse(json['order']),
      createdAt: _int(json['createdAt']),
      sealed: json['sealed'] == true,
      countInProgress: json['countInProgress'] == true,
      run: _int(json['run']),
      guess: (json['guess'] as num?)?.toInt(),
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
    'a': options[0].toJson(),
    'b': options[1].toJson(),
    'distances': distances,
    'puttsPerSet': puttsPerSet,
    'order': order.name,
    'createdAt': createdAt,
    'sealed': sealed,
    'countInProgress': countInProgress,
    'run': run,
    'guess': ?guess,
  };

  LabExperiment copyWith({
    List<LabSession>? sessions,
    bool? sealed,
    int? guess,
  }) => _with(
    sessions: sessions ?? this.sessions,
    sealed: sealed ?? this.sealed,
    guess: guess ?? this.guess,
    run: run,
  );

  /// The same setup from zero. Sessions of earlier runs are kept.
  LabExperiment nextRun() =>
      _with(sessions: sessions, sealed: sealed, guess: null, run: run + 1);

  LabExperiment _with({
    required List<LabSession> sessions,
    required bool sealed,
    required int? guess,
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
    sessions: sessions,
  );
}
