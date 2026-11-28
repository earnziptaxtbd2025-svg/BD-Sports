/// Loosely typed JSON object.
typedef Json = Map<String, dynamic>;

/// Ids are Strings inside the domain (they may be BIGINT or UUID in the database).
/// Two ids are equal when both exist and have the same textual form.
bool eq(Object? a, Object? b) => a != null && b != null && a.toString() == b.toString();

/// Like [eq], but two missing ids are also "the same".
bool same(Object? a, Object? b) => (a == null && b == null) || eq(a, b);

/// Negation of [same].
bool diff(Object? a, Object? b) => !same(a, b);

final RegExp _numericId = RegExp(r'^(0|[1-9][0-9]{0,14})$');

/// Wire format of an id: numeric ids stay numbers (compatible with the original API), others stay strings.
Object? idOut(String? id) {
  if (id == null) return null;
  return _numericId.hasMatch(id) ? int.parse(id) : id;
}

/// Reads an id from JSON (number or string) back into its String form.
String? idIn(Object? value) => value?.toString();
