// "Build" for this project: static analysis, load the schema into a fresh database, check the
// public assets exist, and compile the browser UI (Dart -> JavaScript).
// Exits non-zero on any failure.   Run:  dart run tool/build_check.dart
import 'dart:io';

import 'package:bd_sports_platform/bd_sports_platform.dart';
import 'package:path/path.dart' as p;

Future<int> _run(String label, List<String> args, String root) async {
  final r = await Process.run(Platform.resolvedExecutable, args, workingDirectory: root);
  if (r.exitCode != 0) {
    stderr.writeln('$label FAILED\n${r.stdout}${r.stderr}');
  } else {
    stdout.writeln('$label OK');
  }
  return r.exitCode;
}

Future<void> main() async {
  final root = findProjectRoot();
  var failed = false;

  // 1. static analysis (the Dart equivalent of the old syntax check)
  if (await _run('dart analyze', ['analyze'], root) != 0) failed = true;

  // 2. schema loads and the Step 1.10 tables exist
  try {
    final db = openDatabase(':memory:');
    final tables = db
        .select("SELECT name FROM sqlite_master WHERE type='table'")
        .map((r) => r['name'] as String)
        .toSet();
    for (final needed in ['tournament_standings', 'standings_snapshots']) {
      if (!tables.contains(needed)) throw StateError('missing table $needed');
    }
    stdout.writeln('Schema loads cleanly; Step 1.10 tables present');
  } catch (e) {
    failed = true;
    stderr.writeln('SCHEMA ERROR $e');
  }

  // 3. browser UI: Dart -> JavaScript
  final jsOut = p.join('web', 'points-table.js');
  if (await _run('compile web UI', ['compile', 'js', p.join('web', 'points_table.dart'), '-o', jsOut, '-O2'], root) != 0) {
    failed = true;
  }

  // 4. assets
  for (final asset in ['web/index.html', 'web/points-table.css', 'web/points_table.dart', 'web/points-table.js']) {
    if (!File(p.join(root, asset)).existsSync()) {
      failed = true;
      stderr.writeln('Missing asset $asset');
    }
  }
  stdout.writeln(failed ? 'BUILD FAILED' : 'BUILD OK');
  exit(failed ? 1 : 0);
}
