/// Form validator for a cornhole event's basket count: empty means no limit,
/// otherwise a whole number from 1 to 50.
String? validateBaskets(String? value) {
  final String raw = value?.trim() ?? '';
  if (raw.isEmpty) return null;
  final int? parsed = int.tryParse(raw);
  if (parsed == null) return 'Enter a whole number';
  if (parsed < 1) return 'Minimum is 1';
  if (parsed > 50) return 'Maximum is 50';
  return null;
}
