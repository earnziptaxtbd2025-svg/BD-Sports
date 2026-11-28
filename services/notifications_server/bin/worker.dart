/// Production worker (separate process) or cron: dart run bin/worker.dart --db bsp.db [--once]
import 'package:args/args.dart';
import 'package:bsp_notifications_server/bsp_server.dart';

Future<void> main(List<String> argv) async {
  final p = ArgParser()
    ..addOption('db', defaultsTo: 'bsp.db')
    ..addFlag('once', negatable: false)
    ..addOption('interval', defaultsTo: '30');
  final a = p.parse(argv);
  final dbPath = a['db'] as String;
  if (a['once'] as bool) {
    final c = connect(dbPath);
    initSchema(c);
    print(await runOnce(c));
    c.dispose();
  } else {
    await loop(dbPath, interval: int.parse(a['interval'] as String));
  }
}
