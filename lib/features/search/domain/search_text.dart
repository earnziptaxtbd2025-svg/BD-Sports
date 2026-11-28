/// Helpers for the text the user types.
class SearchText {
  const SearchText._();

  static const int maxLength = 80;
  static const int noMatch = 9;

  static final RegExp _control = RegExp(r'[\u0000-\u001F\u007F]');
  static final RegExp _spaces = RegExp(r'\s+');

  /// Trim, remove control characters, single spaces, at most 80 characters.
  static String normalize(String? input) {
    if (input == null) return '';
    final cleaned =
        input.replaceAll(_control, ' ').replaceAll(_spaces, ' ').trim();
    final runes = cleaned.runes.toList();
    if (runes.length <= maxLength) return cleaned;
    return String.fromCharCodes(runes.take(maxLength)).trim();
  }

  /// Escapes % _ and \ so the text is matched as plain text.
  static String escapeLike(String input) => input
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');

  /// Lower is better. 0 exact name, 1 name starts, 2 name contains,
  /// 3 other field starts, 4 other field contains, 9 no match.
  static int rank(
    String query, {
    required String name,
    List<String?> others = const <String?>[],
  }) {
    final q = query.toLowerCase();
    if (q.isEmpty) return 0;
    final n = name.toLowerCase();
    if (n == q) return 0;
    if (n.startsWith(q)) return 1;
    if (n.contains(q)) return 2;
    var best = noMatch;
    for (final other in others) {
      if (other == null) continue;
      final o = other.toLowerCase();
      if (o == q || o.startsWith(q)) return 3;
      if (o.contains(q)) best = 4;
    }
    return best;
  }
}
