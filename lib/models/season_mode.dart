/// How a league's seasons are kept.
///
/// [manual] leaves the seasons to the admin. The other two work a season out
/// from an event's date, so an admin never has to tag events by hand.
enum SeasonMode {
  manual('manual', 'Manual'),

  /// A season runs over two calendar years and is named for both, like
  /// 2026/2027. It starts on 1 August; see [SeasonService.splitYearStartMonth].
  splitYear('splitYear', 'Split-year'),

  /// A season is a calendar year and is named for it, like 2026.
  calendarYear('calendarYear', 'Cross-year');

  const SeasonMode(this.key, this.label);

  /// What is stored on the league.
  final String key;
  final String label;

  bool get isAuto => this != SeasonMode.manual;

  /// The explanation shown next to the choice, with this year as the example.
  String get example {
    final int year = DateTime.now().year;
    return switch (this) {
      SeasonMode.manual => 'Add and tag seasons yourself.',
      SeasonMode.splitYear =>
        'A season runs over two calendar years. '
            'Example: $year/${year + 1}.',
      SeasonMode.calendarYear =>
        'One season per calendar year. Example: $year.',
    };
  }

  static SeasonMode parse(Object? raw) {
    for (final SeasonMode mode in SeasonMode.values) {
      if (mode.key == raw) return mode;
    }
    return SeasonMode.manual;
  }
}
