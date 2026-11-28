import 'dart:io';

import 'package:path/path.dart' as p;

String? _cachedRoot;

/// Locate the project root (the folder that contains `db/schema.sql`).
/// Looks upward from the running script first, then from the current directory.
String findProjectRoot() {
  final cached = _cachedRoot;
  if (cached != null) return cached;
  final starts = <String>[];
  try {
    starts.add(p.dirname(Platform.script.toFilePath()));
  } catch (_) {
    /* script is not a file URI (e.g. a test runner) */
  }
  starts.add(Directory.current.path);
  for (final start in starts) {
    var dir = p.normalize(p.absolute(start));
    while (true) {
      if (File(p.join(dir, 'db', 'schema.sql')).existsSync()) {
        return _cachedRoot = dir;
      }
      final parent = p.dirname(dir);
      if (parent == dir) break;
      dir = parent;
    }
  }
  throw StateError('Cannot locate the project root (db/schema.sql not found).');
}
