import 'package:dgputt/models/battle_entry.dart';

/// A mold in the putter catalog.
class PutterMold {
  const PutterMold({
    required this.id,
    required this.name,
    required this.maker,
    required this.popularity,
    required this.plasticIds,
  });

  final String id;
  final String name;

  /// The maker's name, not its id.
  final String maker;

  /// A is most common, C least.
  final String popularity;
  final List<String> plasticIds;
}

/// Every mold and plastic a player can choose from (`_putterCatalog`).
class PutterCatalog {
  const PutterCatalog({required this.molds, required this.plastics});

  factory PutterCatalog.fromJson(Object? json) {
    final Map<Object?, Object?> root = json is Map ? json : const {};
    final Map<Object?, Object?> makers = _map(root['makers']);
    return PutterCatalog(
      plastics: {
        for (final e in _map(root['plastics']).entries)
          '${e.key}': '${e.value}',
      },
      molds: {
        for (final e in _map(root['molds']).entries)
          if (e.value case final Map<Object?, Object?> mold)
            '${e.key}': PutterMold(
              id: '${e.key}',
              name: '${mold['name']}',
              maker: '${makers[mold['maker']] ?? ''}',
              popularity: '${mold['popularity'] ?? 'C'}',
              plasticIds: switch (mold['plastics']) {
                final List<Object?> ids => [
                  for (final Object? id in ids)
                    if (id != null) '$id',
                ],
                _ => const [],
              },
            ),
      },
    );
  }

  final Map<String, PutterMold> molds;

  /// Names, by id.
  final Map<String, String> plastics;

  bool get isEmpty => molds.isEmpty;

  /// Molds whose name or maker holds every word of [query], in any order.
  /// Common molds first, then by name.
  List<PutterMold> search(String query) {
    final List<String> words = query.toLowerCase().split(RegExp(r'\s+'));
    return [
      for (final PutterMold mold in molds.values)
        if (words.every('${mold.name} ${mold.maker}'.toLowerCase().contains))
          mold,
    ]..sort((PutterMold a, PutterMold b) {
      final int byPopularity = a.popularity.compareTo(b.popularity);
      if (byPopularity != 0) return byPopularity;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  }

  static Map<Object?, Object?> _map(Object? node) =>
      node is Map ? node : const {};
}

/// A putter the player owns: a mold in a plastic.
class Putter implements BattleEntry {
  const Putter({
    required this.id,
    required this.moldId,
    required this.plasticId,
    required this.mold,
    required this.plastic,
    this.maker,
    this.nickname,
    this.createdAt = 0,
    this.retired = false,
  });

  factory Putter.fromJson(
    String id,
    Map<Object?, Object?> json,
    PutterCatalog catalog,
  ) {
    final String moldId = '${json['mold']}';
    final String plasticId = '${json['plastic']}';
    return Putter(
      id: id,
      moldId: moldId,
      plasticId: plasticId,
      mold: catalog.molds[moldId]?.name ?? moldId,
      plastic: catalog.plastics[plasticId] ?? plasticId,
      maker: catalog.molds[moldId]?.maker,
      nickname: json['nickname'] as String?,
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      retired: json['retiredAt'] != null,
    );
  }

  Putter copyWith({bool? retired}) =>
      _with(retired: retired ?? this.retired, nickname: nickname);

  /// Null for none.
  Putter withNickname(String? nickname) =>
      _with(retired: retired, nickname: nickname);

  Putter _with({required bool retired, required String? nickname}) => Putter(
    id: id,
    moldId: moldId,
    plasticId: plasticId,
    mold: mold,
    plastic: plastic,
    maker: maker,
    nickname: nickname,
    createdAt: createdAt,
    retired: retired,
  );

  @override
  final String id;
  final String moldId;
  final String plasticId;

  /// Names from the catalog, or what the player typed for one not in it.
  final String mold;
  final String plastic;

  /// Null for a mold that is not in the catalog.
  final String? maker;

  /// What the player calls it.
  final String? nickname;

  final int createdAt;

  /// No longer offered for new battles, but its results are kept.
  @override
  final bool retired;

  /// What it is, whatever the player calls it.
  String get fullName => '$mold $plastic';

  /// The nickname, or else the mold.
  @override
  String get shortName => nickname ?? mold;

  @override
  String get name => nickname ?? fullName;

  /// Under [shortName] in smaller text: the plastic, and the mold when a
  /// nickname has taken its place.
  @override
  String get secondLine => nickname == null ? plastic : fullName;

  /// What there is to say besides [shortName].
  String get details =>
      [?maker, if (nickname != null) mold, plastic].join(', ');
}
