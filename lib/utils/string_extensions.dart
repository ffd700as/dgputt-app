extension StringExtensions on String {
  /// Capitalizes the first letter of each word in the string.
  /// Replaces the removed GetX `String.capitalize` extension.
  /// Example: 'hello world' → 'Hello World'
  String get capitalize {
    if (isEmpty) return this;
    return split(' ')
        .map((word) {
          if (word.isEmpty) return word;
          return '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}';
        })
        .join(' ');
  }

  /// Capitalizes only the first letter of the string.
  /// Replaces the removed GetX `String.capitalizeFirst` extension.
  /// Example: 'hello world' → 'Hello world'
  String get capitalizeFirst {
    if (isEmpty) return this;
    return '${this[0].toUpperCase()}${substring(1)}';
  }
}
