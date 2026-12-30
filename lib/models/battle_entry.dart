/// What takes part in a battle: one of the player's putters, or anything else
/// they want to put to the test.
abstract interface class BattleEntry {
  String get id;
  String get shortName;

  /// Under [shortName] in smaller text, empty when there is nothing to add.
  String get secondLine;

  /// Everything in one line.
  String get name;

  /// No longer to be used in new tests.
  bool get retired;
}

/// A stance, a style or another option that is nothing more than its name.
class NamedEntry implements BattleEntry {
  const NamedEntry(this.id, this.name);

  @override
  final String id;
  @override
  final String name;
  @override
  String get shortName => name;
  @override
  String get secondLine => '';
  @override
  bool get retired => false;
}
