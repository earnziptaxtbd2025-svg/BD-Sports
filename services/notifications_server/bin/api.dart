/// API + (dev) in-process worker.
/// Run: dart run bin/api.dart --db bsp.db --port 8000
import 'dart:isolate';

import 'package:args/args.dart';
import 'package:bsp_notifications_server/bsp_server.dart';

void _workerEntry(List<Object> args) {
  loop(args[0] as String, interval: args[1] as int);
}

Future<void> main(List<String> argv) async {
  final p = ArgParser()
    ..addOption('db', defaultsTo: 'bsp.db')
    ..addOption('port', defaultsTo: '8000')
    ..addOption('host', defaultsTo: '127.0.0.1');
  final a = p.parse(argv);
  final dbPath = a['db'] as String;
  final port = int.parse(a['port'] as String);
  final app = ApiApp(dbPath);
  await Isolate.spawn(_workerEntry, <Object>[dbPath, 5]); // dev: in-process worker (own isolate + connection)
  await serve(app, host: a['host'] as String, port: port);
  print('Serving on http://${a['host']}:$port');
}
