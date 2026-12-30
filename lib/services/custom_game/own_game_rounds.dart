import 'package:dgputt/services/data/db_service.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Reads the player's stored rounds of one setup.
typedef LoadGameRounds = Future<List<Map<Object?, Object?>>> Function(
  String gameKey,
);

/// The signed-in player's rounds stored under [gameKey].
Future<List<Map<Object?, Object?>>> loadOwnGameRounds(String gameKey) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return const [];
  final rounds = await DbService().fetchUserRoundsOfGame(uid, gameKey);
  return [
    for (final r in rounds.children)
      if (r.value case final Map m) m,
  ];
}
