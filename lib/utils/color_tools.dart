import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// The user’s original color set:
final List<Color> kPrimaryHardcodedColors = [
  const Color(0xFF4A4A4A).withValues(alpha: 0.4),
  const Color(0xFFD32F2F), // Red 700
  const Color(0xFF303F9F), // Indigo 700
  const Color(0xFF388E3C), // Green 700
  const Color(0xFFFFA000), // Amber 700
  const Color(0xFF7B1FA2), // Purple 700
  const Color(0xFF1976D2), // Blue 700
  const Color(0xFFC2185B), // Pink 700
  const Color(0xFF689F38), // Light Green 700
  const Color(0xFF512DA8), // Deep Purple 700
  const Color(0xFF0288D1), // Light Blue 700
  const Color(0xFFF57C00), // Orange 700
  const Color(0xFF00796B), // Teal 700
  const Color(0xFF455A64), // Blue Grey 700
  const Color(0xFF5D4037), // Brown 700
  const Color(0xFF0097A7), // Cyan 700
  const Color(0xFFAFB42B), // Lime 700
  const Color(0xFFE64A19), // Deep Orange 700
];

Color getColorForGroup(int? groupIndex) {
  // Safeguard: if groupIndex is null, treat it as 0 or show a dash.
  final int index = groupIndex ?? 0;

  // If within the hardcoded range, use that color.
  if (index < kPrimaryHardcodedColors.length) {
    return kPrimaryHardcodedColors[index];
  }

  // Else fallback to the big extended palette.
  // Example: subtract so groupIndex 18 => palette[0], groupIndex 19 => palette[1], ...
  final fallbackIndex = index - kPrimaryHardcodedColors.length;

  // Also guard if fallbackIndex is larger than the extended palette.
  // A simple approach: wrap with modulo.
  return ColorTools.colorPalette[fallbackIndex %
      ColorTools.colorPalette.length];
}

final Map<String, List<Color>> _colorFamilies = {
  'Red': [
    const Color(0xFFD32F2F), // Red 700
    const Color(0xFFC62828), // Red 800
    const Color(0xFFB71C1C), // Red 900
  ],
  'Pink': [
    const Color(0xFFC2185B), // Pink 700
    const Color(0xFFAD1457), // Pink 800
    const Color(0xFF880E4F), // Pink 900
  ],
  'Purple': [
    const Color(0xFF7B1FA2), // Purple 700
    const Color(0xFF6A1B9A), // Purple 800
    const Color(0xFF4A148C), // Purple 900
  ],
  'DeepPurple': [
    const Color(0xFF512DA8), // Deep Purple 700
    const Color(0xFF4527A0), // Deep Purple 800
    const Color(0xFF311B92), // Deep Purple 900
  ],
  'Indigo': [
    const Color(0xFF303F9F), // Indigo 700
    const Color(0xFF283593), // Indigo 800
    const Color(0xFF1A237E), // Indigo 900
  ],
  'Blue': [
    const Color(0xFF1976D2), // Blue 700
    const Color(0xFF1565C0), // Blue 800
    const Color(0xFF0D47A1), // Blue 900
  ],
  'LightBlue': [
    const Color(0xFF0288D1), // Light Blue 700
    const Color(0xFF0277BD), // Light Blue 800
    const Color(0xFF01579B), // Light Blue 900
  ],
  'Cyan': [
    const Color(0xFF0097A7), // Cyan 700
    const Color(0xFF00838F), // Cyan 800
    const Color(0xFF006064), // Cyan 900
  ],
  'Teal': [
    const Color(0xFF00796B), // Teal 700
    const Color(0xFF00695C), // Teal 800
    const Color(0xFF004D40), // Teal 900
  ],
  'Green': [
    const Color(0xFF388E3C), // Green 700
    const Color(0xFF2E7D32), // Green 800
    const Color(0xFF1B5E20), // Green 900
  ],
  'LightGreen': [
    const Color(0xFF689F38), // Light Green 700
    const Color(0xFF558B2F), // Light Green 800
    const Color(0xFF33691E), // Light Green 900
  ],
  'Lime': [
    const Color(0xFFAFB42B), // Lime 700
    const Color(0xFF9E9D24), // Lime 800
    const Color(0xFF827717), // Lime 900
  ],
  'Amber': [
    const Color(0xFFFFA000), // Amber 700
    const Color(0xFFFF8F00), // Amber 800
    const Color(0xFFFF6F00), // Amber 900
  ],
  'Orange': [
    const Color(0xFFF57C00), // Orange 700
    const Color(0xFFEF6C00), // Orange 800
    const Color(0xFFE65100), // Orange 900
  ],
  'DeepOrange': [
    const Color(0xFFE64A19), // Deep Orange 700
    const Color(0xFFD84315), // Deep Orange 800
    const Color(0xFFBF360C), // Deep Orange 900
  ],
  'Brown': [
    const Color(0xFF5D4037), // Brown 700
    const Color(0xFF4E342E), // Brown 800
    const Color(0xFF3E2723), // Brown 900
  ],
  'BlueGrey': [
    const Color(0xFF455A64), // Blue Grey 700
    const Color(0xFF37474F), // Blue Grey 800
    const Color(0xFF263238), // Blue Grey 900
  ],
  'Grey': [
    const Color(0xFF616161), // Grey 700
    const Color(0xFF424242), // Grey 800
    const Color(0xFF212121), // Grey 900
  ],
};

class ColorTools {
  /// Shuffled *once* and stored here so it's not re-created on every build.
  static final List<Color> colorPalette = _buildDarkPaletteShuffled();

  static List<Color> _buildDarkPaletteShuffled() {
    final random = Random();

    final sevens = <Color>[];
    final eights = <Color>[];
    final nines = <Color>[];

    for (final family in _colorFamilies.values) {
      sevens.add(family[0]);
      eights.add(family[1]);
      nines.add(family[2]);
    }

    sevens.shuffle(random);
    eights.shuffle(random);
    nines.shuffle(random);

    return [...sevens, ...eights, ...nines];
  }
}
