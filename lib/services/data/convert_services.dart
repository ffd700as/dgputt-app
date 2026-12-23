import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

class _DisplayNameCacheEntry {
  final String value;
  final DateTime expiresAt;

  const _DisplayNameCacheEntry({required this.value, required this.expiresAt});
}

class ConvertServices {
  static const Duration _displayNameTtl = Duration(minutes: 15);
  static final Map<String, _DisplayNameCacheEntry> _displayNameCache = {};
  static final Map<String, Future<String>> _inFlightDisplayName = {};

  // gets the users displayName from the UserData collection and returns it as a Strings
  Future<String> getDisplayNameFromUid(String? uid) async {
    final String normalizedUid = (uid ?? '').trim();
    if (normalizedUid.isEmpty) return '';

    final DateTime now = DateTime.now();
    final _DisplayNameCacheEntry? cached = _displayNameCache[normalizedUid];
    if (cached != null && cached.expiresAt.isAfter(now)) {
      return cached.value;
    }

    final Future<String>? inFlight = _inFlightDisplayName[normalizedUid];
    if (inFlight != null) return inFlight;

    final Future<String> request = () async {
      DatabaseReference dbRef = FirebaseDatabase.instance
          .ref('_users')
          .child(normalizedUid)
          .child('displayName');
      DatabaseEvent dbEvent = await dbRef.once();
      final dynamic rawValue = dbEvent.snapshot.value;
      final String displayName =
          (rawValue is String && rawValue.trim().isNotEmpty)
          ? rawValue
          : normalizedUid;
      _displayNameCache[normalizedUid] = _DisplayNameCacheEntry(
        value: displayName,
        expiresAt: now.add(_displayNameTtl),
      );
      return displayName;
    }();

    _inFlightDisplayName[normalizedUid] = request;
    try {
      return await request;
    } finally {
      _inFlightDisplayName.remove(normalizedUid);
    }
  }

  // gets the users email from the UserData collection and returns it as a Strings
  Future<String> getEmailFromUid(String uid) async {
    final dbUserData = FirebaseFirestore.instance
        .collection('UserData')
        .doc(uid)
        .get();
    String email = await dbUserData.then((snapshot) => snapshot.get('email'));
    return email;
  }

  int hitsAndPuttsPerDst(int index, String key, List item) {
    return item.map((e) => e[key][index]).fold(0, (a, b) => a + b as int);
  }

  // Converts the game string from the database (typically shuffle018 or runsjo4) to the plain gamename
  String convertDbGameString(String game) {
    final String? stations = StationVariant.nameOf(game);
    if (stations != null) return stations;
    if (game == 'stations') return 'Stations';
    if (game == 'stormputt') {
      return 'StormPutt';
    } else if (game == 'stormputt18') {
      return 'StormPutt18';
    } else if (game.contains('twenty')) {
      return 'Twenty';
    } else if (game.contains('fifty')) {
      return 'Fifty';
    } else if (game == 'jyly') {
      return 'JYLY';
    } else if (game == 'jylylong') {
      return 'JYLY Long';
    } else if (game.contains('hundred')) {
      return 'Hundred';
    } else if (game.contains('shuffle')) {
      return 'Shuffle';
    } else if (game.contains('aim')) {
      return 'Aim';
    } else if (game.contains('runsjo')) {
      return 'Runsjø';
    } else if (game.contains('survival')) {
      return 'Survival';
    } else if (game.contains('froysa')) {
      return 'Frøysa';
    } else if (game.contains('madslien')) {
      return 'Madslien';
    } else if (game.contains('charlotte')) {
      return 'Cornhole';
    } else if (game.contains('cornhole')) {
      return 'Cornhole';
    } else if (game.contains('sevens')) {
      return 'Sevens';
    } else if (game.contains('streak')) {
      return 'Streak';
    } else if (game == 'puttinglab') {
      return 'Putting Lab';
    } else if (game.contains('all')) {
      return 'All';
    }
    return ' ';
  }

  String convertDstIndexToMeterFeet(String game) {
    if (StationVariant.isStationsGame(game)) return '';
    final String normalizedGame = game.toLowerCase();
    if (normalizedGame.startsWith('sevens')) {
      final String suffix = normalizedGame.substring('sevens'.length);
      if (suffix.endsWith('m') || suffix.endsWith('ft')) {
        return ' $suffix';
      }
    }
    if (game.contains('stormputt')) {
      return '';
    }
    if (game.contains('shuffle')) {
      if (game.substring(7, 8) == '0') {
        return ' 4-6m/13-20ft';
      } else if (game.substring(7, 8) == '1') {
        return ' 5-7m/16-23ft';
      } else if (game.substring(7, 8) == '2') {
        return ' 6-8m/20-26ft';
      } else if (game.substring(7, 8) == '3') {
        return ' 5-10m/16-33ft';
      } else if (game.substring(7, 8) == '4') {
        return ' 6-11m/20-36ft';
      } else if (game.substring(7, 8) == '5') {
        return ' 7-12m/23-40ft';
      } else if (game.substring(7, 8) == '6') {
        return ' 8-13m/26-43ft';
      } else if (game.substring(7, 8) == '7') {
        return ' 9-14m/30-46ft';
      } else if (game.substring(7, 8) == '8') {
        return ' 10-15m/33-50ft';
      }
    }
    if (game.contains('runsjo')) {
      if (game.endsWith('0')) {
        return ' 4-6m/13-20ft';
      } else if (game.endsWith('1')) {
        return ' 5-7m/16-23ft';
      } else if (game.endsWith('2')) {
        return ' 6-8m/20-26ft';
      } else if (game.endsWith('3')) {
        return ' 5-10m/16-33ft';
      } else if (game.endsWith('4')) {
        return ' 6-11m/20-36ft';
      } else if (game.endsWith('5')) {
        return ' 7-12m/23-40ft';
      } else if (game.endsWith('6')) {
        return ' 8-13m/26-43ft';
      } else if (game.endsWith('7')) {
        return ' 9-14m/30-46ft';
      } else if (game.endsWith('8')) {
        return ' 10-15m/33-50ft';
      }
    }
    if (game.contains('survival')) {
      if (game.endsWith('0')) {
        return ' 4-8m/13-26ft';
      } else if (game.endsWith('1')) {
        return ' 4-10m/13-33ft';
      } else if (game.endsWith('2')) {
        return ' 4-15m/13-50ft';
      } else if (game.endsWith('2s')) {
        return ' Classic 2';
      } else if (game.endsWith('3s')) {
        return ' Classic 3';
      } else if (game.endsWith('2r')) {
        return ' Rienk 2';
      } else if (game.endsWith('4r')) {
        return ' Rienk 4';
      } else if (game.endsWith('6r')) {
        return ' Rienk 6';
      }
    } else {
      if (game.endsWith('0')) {
        return ' 4m/13ft';
      } else if (game.endsWith('1') && game.endsWith('11') == false) {
        return ' 5m/16ft';
      } else if (game.endsWith('2')) {
        return ' 6m/20ft';
      } else if (game.endsWith('3')) {
        return ' 7m/23ft';
      } else if (game.endsWith('4')) {
        return ' 8m/26ft';
      } else if (game.endsWith('5')) {
        return ' 9m/30ft';
      } else if (game.endsWith('6')) {
        return ' 10m/33ft';
      } else if (game.endsWith('7')) {
        return ' 11m/36ft';
      } else if (game.endsWith('8')) {
        return ' 12m/40ft';
      } else if (game.endsWith('9')) {
        return ' 13m/43ft';
      } else if (game.endsWith('10')) {
        return ' 14m/46ft';
      } else if (game.endsWith('11')) {
        return ' 15m/50ft';
      }
    }
    return '';
  }

  // survival
  String convertAvgToDstAndLives({
    String? game,
    double? avg,
    List<String?>? dst,
  }) {
    if (kDebugMode) {
      print('convertAvgToDstAndLives: game=$game, avg=$avg, dst=$dst');
    }
    if (game == 'survival0') {
      if (avg == 8) {
        return '${dst![4]!}+3';
      } else if (avg! >= 7 && avg < 8) {
        return '${dst![4]!}+2';
      } else if (avg >= 6 && avg < 7) {
        return '${dst![4]!}+1';
      } else if (avg >= 5 && avg < 6) {
        return '${dst![3]!}+0';
      } else if (avg >= 3 && avg < 5) {
        return '${dst![2]!}+0';
      } else if (avg >= 2 && avg < 3) {
        return '${dst![1]!}+0';
      } else if (avg >= 1 && avg < 2) {
        return '${dst![0]!}+0';
      } else if (avg >= 0 && avg < 1) {
        return '0+0';
      }
    }
    if (game == 'survival1') {
      if (avg == 10) {
        return '${dst![6]!}+3';
      } else if (avg! >= 9 && avg < 10) {
        return '${dst![6]!}+2';
      } else if (avg >= 8 && avg < 9) {
        return '${dst![6]!}+1';
      } else if (avg >= 7 && avg < 8) {
        return '${dst![6]!}+0';
      } else if (avg >= 6 && avg < 7) {
        return '${dst![5]!}+0';
      } else if (avg >= 5 && avg < 6) {
        return '${dst![4]!}+0';
      } else if (avg >= 4 && avg < 5) {
        return '${dst![3]!}+0';
      } else if (avg >= 3 && avg < 4) {
        return '${dst![2]!}+0';
      } else if (avg >= 2 && avg < 3) {
        return '${dst![1]!}+0';
      } else if (avg >= 1 && avg < 2) {
        return '${dst![0]!}+0';
      } else if (avg >= 0 && avg < 1) {
        return '0+0';
      }
    }
    if (game == 'survival2') {
      if (avg == 15) {
        return '${dst![11]!}+3';
      } else if (avg! >= 14 && avg < 15) {
        return '${dst![11]!}+2';
      } else if (avg >= 13 && avg < 14) {
        return '${dst![11]!}+1';
      } else if (avg >= 12 && avg < 13) {
        return '${dst![10]!}+0';
      } else if (avg >= 10 && avg < 12) {
        return '${dst![9]!}+0';
      } else if (avg >= 9 && avg < 10) {
        return '${dst![8]!}+0';
      } else if (avg >= 8 && avg < 9) {
        return '${dst![7]!}+0';
      } else if (avg >= 7 && avg < 8) {
        return '${dst![6]!}+0';
      } else if (avg >= 6 && avg < 7) {
        return '${dst![5]!}+0';
      } else if (avg >= 5 && avg < 6) {
        return '${dst![4]!}+0';
      } else if (avg >= 4 && avg < 5) {
        return '${dst![3]!}+0';
      } else if (avg >= 3 && avg < 4) {
        return '${dst![2]!}+0';
      } else if (avg >= 2 && avg < 3) {
        return '${dst![1]!}+0';
      } else if (avg >= 1 && avg < 2) {
        return '${dst![0]!}+0';
      } else if (avg >= 0 && avg < 1) {
        return '0+0';
      }
    }
    if (game == 'survival3') {
      if (avg == 15) {
        return '${dst![11]!}+3';
      } else if (avg! >= 14 && avg < 15) {
        return '${dst![11]!}+2';
      } else if (avg >= 13 && avg < 14) {
        return '${dst![11]!}+1';
      } else if (avg >= 12 && avg < 13) {
        return '${dst![10]!}+0';
      } else if (avg >= 10 && avg < 12) {
        return '${dst![9]!}+0';
      } else if (avg >= 9 && avg < 10) {
        return '${dst![8]!}+0';
      } else if (avg >= 8 && avg < 9) {
        return '${dst![7]!}+0';
      } else if (avg >= 7 && avg < 8) {
        return '${dst![6]!}+0';
      } else if (avg >= 6 && avg < 7) {
        return '${dst![5]!}+0';
      } else if (avg >= 5 && avg < 6) {
        return '${dst![4]!}+0';
      } else if (avg >= 4 && avg < 5) {
        return '${dst![3]!}+0';
      } else if (avg >= 3 && avg < 4) {
        return '${dst![2]!}+0';
      } else if (avg >= 2 && avg < 3) {
        return '${dst![1]!}+0';
      } else if (avg >= 1 && avg < 2) {
        return '${dst![0]!}+0';
      } else if (avg >= 0 && avg < 1) {
        return '0+0';
      }
    }
    return '00';
  }

  String convertPbToDstAndLives({String? game, int? pb, List<String?>? dst}) {
    if (kDebugMode) {
      print('convertPbToDstAndLives: game=$game, pb=$pb, dst=$dst');
    }
    if (game == 'survival0') {
      if (pb == 8) {
        return '${dst![4]!}+3';
      } else if (pb == 7) {
        return '${dst![4]!}+2';
      } else if (pb == 6) {
        return '${dst![4]!}+1';
      } else if (pb == 4) {
        return '${dst![3]!}+0';
      } else if (pb == 3) {
        return '${dst![2]!}+0';
      } else if (pb == 2) {
        return '${dst![1]!}+0';
      } else if (pb == 1) {
        return '${dst![0]!}+0';
      } else if (pb == 0) {
        return '0+0';
      }
    }
    if (game == 'survival1') {
      if (pb == 10) {
        return '${dst![6]!}+3';
      } else if (pb == 9) {
        return '${dst![6]!}+2';
      } else if (pb == 8) {
        return '${dst![6]!}+1';
      } else if (pb == 6) {
        return '${dst![5]!}+0';
      } else if (pb == 5) {
        return '${dst![4]!}+0';
      } else if (pb == 4) {
        return '${dst![3]!}+0';
      } else if (pb == 3) {
        return '${dst![2]!}+0';
      } else if (pb == 2) {
        return '${dst![1]!}+0';
      } else if (pb == 1) {
        return '${dst![0]!}+0';
      } else if (pb == 0) {
        return '0+0';
      }
    }
    if (game == 'survival2') {
      if (pb == 15) {
        return '${dst![11]!}+3';
      } else if (pb == 14) {
        return '${dst![11]!}+2';
      } else if (pb == 13) {
        return '${dst![11]!}+1';
      } else if (pb == 11) {
        return '${dst![10]!}+0';
      } else if (pb == 10) {
        return '${dst![9]!}+0';
      } else if (pb == 9) {
        return '${dst![8]!}+0';
      } else if (pb == 8) {
        return '${dst![7]!}+0';
      } else if (pb == 7) {
        return '${dst![6]!}+0';
      } else if (pb == 6) {
        return '${dst![5]!}+0';
      } else if (pb == 5) {
        return '${dst![4]!}+0';
      } else if (pb == 4) {
        return '${dst![3]!}+0';
      } else if (pb == 3) {
        return '${dst![2]!}+0';
      } else if (pb == 2) {
        return '${dst![1]!}+0';
      } else if (pb == 1) {
        return '${dst![0]!}+0';
      } else if (pb == 0) {
        return '0+0';
      }
    }
    if (game == 'survival3') {
      if (pb == 15) {
        return '${dst![11]!}+3';
      } else if (pb == 14) {
        return '${dst![11]!}+2';
      } else if (pb == 13) {
        return '${dst![11]!}+1';
      } else if (pb == 11) {
        return '${dst![10]!}+0';
      } else if (pb == 10) {
        return '${dst![9]!}+0';
      } else if (pb == 9) {
        return '${dst![8]!}+0';
      } else if (pb == 8) {
        return '${dst![7]!}+0';
      } else if (pb == 7) {
        return '${dst![6]!}+0';
      } else if (pb == 6) {
        return '${dst![5]!}+0';
      } else if (pb == 5) {
        return '${dst![4]!}+0';
      } else if (pb == 4) {
        return '${dst![3]!}+0';
      } else if (pb == 3) {
        return '${dst![2]!}+0';
      } else if (pb == 2) {
        return '${dst![1]!}+0';
      } else if (pb == 1) {
        return '${dst![0]!}+0';
      } else if (pb == 0) {
        return '0+0';
      }
    }
    return '';
  }
}
