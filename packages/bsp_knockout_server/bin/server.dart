import 'dart:async';
import 'dart:io';

import 'package:bsp_knockout_server/bsp_knockout_server.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

/// Standalone server:
///   DATABASE_URL=postgres://user:pass@host:5432/db  [SUPABASE_JWT_SECRET=...] [PORT=8080]
///   [ID_SQL_TYPE=bigint|uuid] [CORS_ORIGIN=*]
Future<void> main() async {
  final env = Platform.environment;
  final url = env['DATABASE_URL'];
  if (url == null || url.isEmpty) {
    stderr.writeln('DATABASE_URL is required.');
    exit(64);
  }
  final port = int.tryParse(env['PORT'] ?? '') ?? 8080;
  final idType = (env['ID_SQL_TYPE'] ?? 'bigint').toLowerCase() == 'uuid' ? PgIdType.uuid : PgIdType.bigint;
  final secret = env['SUPABASE_JWT_SECRET'];
  if (secret == null || secret.isEmpty) {
    stderr.writeln('Warning: SUPABASE_JWT_SECRET is not set - every request is anonymous (read-only API only).');
  }

  final repo = PgKnockoutRepo.connect(url, idType: idType);
  final knockout = registerKnockout(
    repo: repo,
    authenticate: secret == null || secret.isEmpty ? anonymousAuthenticator : jwtAuthenticator(secret),
  );

  var pipeline = const Pipeline().addMiddleware(logRequests());
  final origin = env['CORS_ORIGIN'];
  if (origin != null && origin.isNotEmpty) pipeline = pipeline.addMiddleware(_cors(origin));
  final handler = pipeline.addHandler((Request r) async {
    if (r.url.path == 'healthz') return Response.ok('ok');
    return knockout.handler(r);
  });

  final server = await shelf_io.serve(handler, InternetAddress.anyIPv4, port);
  stdout.writeln('Knockout API listening on :${server.port}');

  Future<void> shutdown(ProcessSignal _) async {
    await knockout.stop();
    await server.close(force: true);
    exit(0);
  }

  ProcessSignal.sigint.watch().listen(shutdown);
  if (!Platform.isWindows) ProcessSignal.sigterm.watch().listen(shutdown);
}

Middleware _cors(String origin) {
  final headers = {
    'access-control-allow-origin': origin,
    'access-control-allow-headers': 'authorization, content-type, accept',
    'access-control-allow-methods': 'GET, POST, OPTIONS',
  };
  return (Handler inner) => (Request r) async {
        if (r.method == 'OPTIONS') return Response(204, headers: headers);
        final res = await inner(r);
        return res.change(headers: headers);
      };
}
