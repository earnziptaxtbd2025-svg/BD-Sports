import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'paths.dart';

/// Open (and migrate) the database. Foreign keys are always enforced.
/// [path] is a file path or ':memory:'.
Database openDatabase([String path = ':memory:']) {
  final inMemory = path == ':memory:';
  final db = inMemory ? sqlite3.openInMemory() : sqlite3.open(path);
  db.execute('PRAGMA foreign_keys = ON; PRAGMA busy_timeout = 5000;');
  if (!inMemory) db.execute('PRAGMA journal_mode = WAL;');
  final schema =
      File(p.join(findProjectRoot(), 'db', 'schema.sql')).readAsStringSync();
  db.execute(schema);
  return db;
}

final Expando<int> _depth = Expando<int>('transaction depth');

/// Run [fn] atomically. Re-entrant: a nested call joins the outer transaction.
/// BEGIN IMMEDIATE takes the write lock up front so concurrent recalculations serialize
/// instead of deadlocking or interleaving.
T transaction<T>(Database db, T Function() fn) {
  if ((_depth[db] ?? 0) > 0) return fn();
  db.execute('BEGIN IMMEDIATE');
  _depth[db] = 1;
  try {
    final result = fn();
    db.execute('COMMIT');
    return result;
  } catch (_) {
    try {
      db.execute('ROLLBACK');
    } catch (_) {
      /* connection already rolled back */
    }
    rethrow;
  } finally {
    _depth[db] = 0;
  }
}
