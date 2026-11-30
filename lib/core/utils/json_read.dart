/// Tolerant readers for API JSON (numbers may arrive as strings, e.g. in
/// push data maps).
abstract final class JsonRead {
  static int? intOrNull(Object? v) => switch (v) {
        int i => i,
        num n => n.toInt(),
        String s => int.tryParse(s),
        _ => null,
      };

  static int intOr(Object? v, [int fallback = 0]) => intOrNull(v) ?? fallback;

  static double? doubleOrNull(Object? v) => switch (v) {
        num n => n.toDouble(),
        String s => double.tryParse(s),
        _ => null,
      };

  static String? stringOrNull(Object? v) => switch (v) {
        null => null,
        String s when s.isEmpty => null,
        String s => s,
        _ => v.toString(),
      };

  static String string(Object? v, [String fallback = '']) =>
      stringOrNull(v) ?? fallback;

  static bool boolean(Object? v) => switch (v) {
        bool b => b,
        num n => n != 0,
        String s => s == '1' || s.toLowerCase() == 'true',
        _ => false,
      };

  /// ISO 8601 with offset, e.g. `2026-11-27T15:00:00+05:30`.
  static DateTime? dateOrNull(Object? v) =>
      v is String ? DateTime.tryParse(v) : null;

  static List<Map<String, dynamic>> listOfMaps(Object? v) => v is List
      ? v.whereType<Map<String, dynamic>>().toList(growable: false)
      : const [];
}
