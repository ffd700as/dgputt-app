import 'package:dgputt/models/routine.dart';

/// [stored], or [fallback] when the profile has no name.
///
/// An account can exist without a complete profile in the database. The login
/// carries the name as well, so it stands in rather than showing a blank.
String displayNameOr(Object? stored, String? fallback) {
  final String name = stored is String ? stored.trim() : '';
  return name.isNotEmpty ? name : (fallback ?? '').trim();
}

/// Stored with its name: other players can read a profile, but not the putters
/// someone owns.
class FavouritePutter {
  const FavouritePutter({required this.id, required this.name});

  final String id;
  final String name;

  static FavouritePutter? fromJson(Object? json) =>
      json is Map && json['id'] is String && json['name'] is String
      ? FavouritePutter(id: json['id'] as String, name: json['name'] as String)
      : null;

  Map<String, Object?> toJson() => {'id': id, 'name': name};
}

/// The signed-in user's profile page, read from `_users/{uid}` and
/// `_totalStats/user/{uid}`. Anything missing gets a neutral value, so one
/// absent field never hides the rest.
class ProfileData {
  const ProfileData({
    required this.displayName,
    required this.memberSince,
    required this.country,
    required this.routine,
    required this.totalPutts,
    required this.totalHits,
    required this.totalRounds,
    required this.jylyRating,
    this.favouritePutter,
  });

  final String displayName;

  /// Null when neither the profile nor the login knows.
  final DateTime? memberSince;
  final String? country;
  final List<Routine> routine;
  final int totalPutts;
  final int totalHits;
  final int totalRounds;
  final int jylyRating;

  /// The putter the player shows on their profile.
  final FavouritePutter? favouritePutter;

  double get hitPercentage =>
      totalPutts == 0 ? 0 : totalHits / totalPutts * 100;

  factory ProfileData.fromJson(
    Object? user,
    Object? stats, {
    String? loginName,
    DateTime? loginCreated,
  }) {
    final Map<dynamic, dynamic> profile = _map(user);
    final Map<dynamic, dynamic> totals = _map(stats);
    final Object? created = profile['created'];
    final Object? country = profile['country'];
    final Object? routine = profile['routine'];
    return ProfileData(
      displayName: displayNameOr(profile['displayName'], loginName),
      memberSince:
          (created is String ? DateTime.tryParse(created) : null) ??
          loginCreated,
      country: country is String ? country : null,
      favouritePutter: FavouritePutter.fromJson(profile['favouritePutter']),
      routine: <Routine>[
        if (routine is List)
          for (final Object? step in routine)
            if (step is Map) Routine.fromJson(Map<String, dynamic>.from(step)),
      ],
      totalPutts: _int(totals['putts']),
      totalHits: _int(totals['hits']),
      totalRounds: _int(totals['rounds']),
      jylyRating: _int(
        _map(_map(totals['advancedGameStats'])['jyly'])['liveRating'],
      ),
    );
  }

  static Map<dynamic, dynamic> _map(Object? value) =>
      value is Map ? value : const <dynamic, dynamic>{};

  static int _int(Object? value) => value is num ? value.toInt() : 0;
}
