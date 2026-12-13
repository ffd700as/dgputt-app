/// Returns human-readable labels for variants of the specified game.
Map<String, String> getVariantLabels(String game, List<String?> dst) {
  switch (game) {
    case 'survival':
      return {
        '2s': '2 lives',
        '3s': '3 lives',
        '2r': '2 discs',
        '4r': '4 discs',
        '6r': '6 discs',
      };
    case 'runsjo':
      // Runsjø: codes 0–2 span 3 distances, 3–8 span 6 distances
      final labels = <String, String>{};
      const codes = ['0', '1', '2', '3', '4', '5', '6', '7', '8'];
      for (var code in codes) {
        final idx = int.parse(code);
        String range;
        if (idx <= 2 && idx + 2 < dst.length) {
          range = '${dst[idx]} - ${dst[idx + 2]}';
        } else {
          final start = idx - 2;
          if (start >= 0 && start + 5 < dst.length) {
            range = '${dst[start]} - ${dst[start + 5]}';
          } else {
            range = code;
          }
        }
        labels[code] = range;
      }
      return labels;
    case 'shuffle':
      final labels = <String, String>{};
      const codes = ['0', '1', '2', '3', '4', '5', '6', '7', '8'];
      for (var code in codes) {
        final idx = int.parse(code);
        String range;
        if (idx <= 2 && idx + 2 < dst.length) {
          range = '${dst[idx]} - ${dst[idx + 2]}';
        } else {
          final start = idx - 2;
          if (start >= 0 && start + 5 < dst.length) {
            range = '${dst[start]} - ${dst[start + 5]}';
          } else {
            range = code;
          }
        }
        // Add labels for both putt counts (18 and 36)
        labels['${code}18'] = '$range, 18 putts';
        labels['${code}36'] = '$range, 36 putts';
      }
      return labels;
    case 'sevens':
      return {'': 'Sevens'};
    case 'twenty':
    case 'fifty':
    case 'hundred':
    case 'streak':
      final labels = <String, String>{};
      for (var i = 0; i < dst.length; i++) {
        final code = '$i';
        labels[code] = dst[i] ?? '';
      }
      return labels;
    case 'cornhole':
      // Opponents: 0=Chris, 1=Sam, 2=Taylor
      // Codes are opponentIndex + distanceIndex (e.g., '00', '110', '211')
      final labels = <String, String>{};
      const oppNames = ['Chris', 'Sam', 'Taylor'];
      for (var opp = 0; opp < oppNames.length; opp++) {
        for (var i = 0; i < dst.length; i++) {
          final code = '$opp$i';
          final distanceLabel = dst[i] ?? '';
          labels[code] = distanceLabel;
        }
      }
      return labels;

    case 'stormputt':
      return {'': 'StormPutt', '18': 'StormPutt18'};
    case 'froysa':
      return {'': 'Frøysa'};
    case 'jyly':
      return {'': 'Jyly'};
    case 'jylylong':
      return {'': 'Jyly long'};
    default:
      return const {};
  }
}
