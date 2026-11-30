/// Client-side search: the API has no search parameters, so lists are
/// filtered locally (case-insensitive; every word must match some field).
abstract final class SearchHelper {
  static bool matches(String query, Iterable<String?> fields) {
    final words = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return true;
    final haystack = fields
        .whereType<String>()
        .map((f) => f.toLowerCase())
        .join(' ');
    return words.every(haystack.contains);
  }
}
