/// Defensive JSON reading helpers. Damaged data raises
/// [FixtureParseException]; it never crashes with a raw cast error.
library;

class FixtureParseException extends FormatException {
  FixtureParseException(String message, [Object? source])
      : super(message, source);
}

abstract final class JsonRead {
  static Map<String, Object?> map(Object? value, String what) {
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    throw FixtureParseException('$what must be an object');
  }

  static String string(Map<String, Object?> json, String key) {
    final v = json[key];
    if (v is String && v.trim().isNotEmpty) return v;
    throw FixtureParseException('"$key" must be a non-empty string');
  }

  static String? stringOrNull(Map<String, Object?> json, String key) {
    final v = json[key];
    if (v == null) return null;
    if (v is String) return v.trim().isEmpty ? null : v;
    throw FixtureParseException('"$key" must be a string or null');
  }

  static int integer(Map<String, Object?> json, String key) {
    final v = json[key];
    if (v is int) return v;
    if (v is double && v == v.truncateToDouble()) return v.toInt();
    throw FixtureParseException('"$key" must be an integer');
  }

  static int? integerOrNull(Map<String, Object?> json, String key) {
    if (json[key] == null) return null;
    return integer(json, key);
  }

  static bool boolOr(Map<String, Object?> json, String key, bool fallback) {
    final v = json[key];
    if (v == null) return fallback;
    if (v is bool) return v;
    throw FixtureParseException('"$key" must be a boolean');
  }

  static List<Object?> list(Map<String, Object?> json, String key) {
    final v = json[key];
    if (v == null) return const <Object?>[];
    if (v is List) return List<Object?>.of(v);
    throw FixtureParseException('"$key" must be a list');
  }

  static List<String> stringList(Map<String, Object?> json, String key) {
    return list(json, key).map((e) {
      if (e is String && e.isNotEmpty) return e;
      throw FixtureParseException('"$key" must contain non-empty strings');
    }).toList(growable: false);
  }

  static DateTime dateTime(Map<String, Object?> json, String key) {
    final v = json[key];
    final parsed = v is String ? DateTime.tryParse(v) : null;
    if (parsed == null) {
      throw FixtureParseException('"$key" must be an ISO date-time');
    }
    return parsed.toUtc();
  }

  static T enumValue<T>(
    Map<String, Object?> json,
    String key,
    T? Function(Object?) parse,
  ) {
    final parsed = parse(json[key]);
    if (parsed == null) {
      throw FixtureParseException('"$key" has an unknown value');
    }
    return parsed;
  }

  /// Runs [read]; returns null instead of throwing for damaged data.
  static T? guard<T>(T Function() read) {
    try {
      return read();
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }
}

bool listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
