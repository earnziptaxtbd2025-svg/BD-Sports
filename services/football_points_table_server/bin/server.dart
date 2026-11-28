// Run directly: `dart run bin/server.dart`
import 'dart:io';

import 'package:bd_sports_platform/bd_sports_platform.dart';
import 'package:path/path.dart' as p;

Future<void> main() async {
  final env = Platform.environment;
  final dbPath = env['DATABASE_PATH'] ?? p.join(findProjectRoot(), 'data', 'app.sqlite');
  Directory(p.dirname(dbPath)).createSync(recursive: true);
  final db = openDatabase(dbPath);
  final port = int.parse(env['PORT'] ?? '3000');
  await createServer(
    db: db,
    teamUrlTemplate: env['TEAM_DETAIL_URL_TEMPLATE'],
    host: InternetAddress.anyIPv4,
    port: port,
  );
  stdout.writeln('Football points table running on http://localhost:$port');
}
