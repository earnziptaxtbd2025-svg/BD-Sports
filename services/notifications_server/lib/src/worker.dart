/// Background worker: dart run bin/worker.dart --db bsp.db [--once]
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'db.dart' as db;
import 'service.dart' as service;
import 'timeutil.dart';

Future<Map<String, Object?>> runOnce(Database conn, {service.PushProvider? provider, DateTime? now}) async {
  final n = now ?? utcnow();
  final push = provider != null && provider.configured;
  final reminders = service.runTomorrowJob(conn, n); // idempotent daily-reminder detection
  final events = service.processPendingEvents(conn, pushEnabled: push, now: n);
  final pushes = await service.dispatchPush(conn, provider, now: n);
  return {'reminder_events': reminders, 'events_processed': events, 'push': pushes};
}

Future<void> loop(String dbPath,
    {service.PushProvider? provider, int interval = 30, bool Function()? stop}) async {
  final conn = db.connect(dbPath);
  try {
    while (!(stop?.call() ?? false)) {
      try {
        final r = await runOnce(conn, provider: provider);
        if ((r['events_processed'] as int) > 0 || (r['reminder_events'] as int) > 0) {
          stderr.writeln('worker tick: $r');
        }
      } catch (e, st) {
        stderr.writeln('worker tick failed; will retry: $e\n$st');
      }
      await Future<void>.delayed(Duration(seconds: interval));
    }
  } finally {
    conn.dispose();
  }
}
