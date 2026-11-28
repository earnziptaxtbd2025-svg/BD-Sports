import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'auth.dart';
import 'errors.dart';
import 'paths.dart';
import 'repository.dart' as repo;
import 'result_service.dart';
import 'standings_service.dart';

const int _maxBodyBytes = 4 * 1024;
const int _maxDrainBytes = 1024 * 1024;

const Map<String, String> _mime = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
};

const Map<String, String> _securityHeaders = {
  'Content-Security-Policy':
      "default-src 'self'; img-src 'self' https: data:; style-src 'self'; script-src 'self'; base-uri 'none'; form-action 'self'; frame-ancestors 'self'",
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'same-origin',
};

/// Accept only "/path/{id}" or absolute https URLs as the existing team-details route.
String? _normalizeTeamUrlTemplate(String? template) {
  if (template == null || template.isEmpty) return null;
  if (!template.contains('{id}')) return null;
  final relative = template.startsWith('/') && !template.startsWith('//');
  if (!relative && !template.startsWith('https://')) return null;
  return template;
}

void _applyHeaders(HttpResponse res, Map<String, String> headers) {
  headers.forEach((k, v) => res.headers.set(k, v));
}

Future<void> _sendJson(HttpResponse res, int status, Object body,
    [Map<String, String> extraHeaders = const {}]) async {
  final bytes = utf8.encode(jsonEncode(body));
  res.statusCode = status;
  _applyHeaders(res, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
    ..._securityHeaders,
    ...extraHeaders,
  });
  res.contentLength = bytes.length;
  res.add(bytes);
  await res.close();
}

Future<void> _sendError(HttpResponse res, Object err, void Function(String, Object) log) {
  if (err is AppError) {
    return _sendJson(res, err.status, {
      'error': {
        'code': err.code,
        'message': err.message,
        if (err.details != null) 'details': err.details,
      },
    });
  }
  // SQLite surfaces engine failures as SqliteException; treat as an outage, never leak SQL.
  if (err is SqliteException) {
    log('[db]', err);
    final e = Errors.databaseUnavailable();
    return _sendJson(res, e.status, {
      'error': {'code': e.code, 'message': e.message},
    });
  }
  log('[unhandled]', err);
  return _sendJson(res, 500, {
    'error': {'code': 'INTERNAL_ERROR', 'message': 'Something went wrong. Please try again.'},
  });
}

Future<Object?> _readJsonBody(HttpRequest req) async {
  final chunks = <int>[];
  var size = 0;
  var tooLarge = false;
  await for (final chunk in req) {
    size += chunk.length;
    if (size > _maxBodyBytes) tooLarge = true;
    if (!tooLarge) chunks.addAll(chunk);
    if (size > _maxDrainBytes) break; // stop reading an abusive upload
  }
  if (tooLarge) throw Errors.validation('Request body is too large.');
  if (size == 0) return <String, Object?>{};
  try {
    return jsonDecode(utf8.decode(chunks));
  } on FormatException {
    throw Errors.validation('Request body is not valid JSON.');
  }
}

int _parseId(String raw, [String label = 'id']) {
  if (!RegExp(r'^\d{1,12}$').hasMatch(raw)) throw Errors.validation('Invalid $label.');
  return int.parse(raw);
}

/// Build the request handler. Dependencies are injected so tests can run against :memory: databases.
Future<void> Function(HttpRequest) createApp({
  required Database db,
  String? teamUrlTemplate,
  String? publicDir,
  void Function(String tag, Object error)? logError,
}) {
  final teamTemplate = _normalizeTeamUrlTemplate(teamUrlTemplate);
  final root = p.normalize(p.absolute(publicDir ?? p.join(findProjectRoot(), 'web')));
  void log(String tag, Object e) =>
      (logError ?? (t, x) => stderr.writeln('$t $x'))(tag, e);

  String? teamUrlFor(int teamId) => teamTemplate?.replaceFirst('{id}', '$teamId');

  final tournamentStandings = RegExp(r'^/api/tournaments/([^/]+)/standings$');
  final recalcRoute = RegExp(r'^/api/tournaments/([^/]+)/standings/recalculate$');
  final auditRoute = RegExp(r'^/api/admin/tournaments/([^/]+)/standings/audit$');
  final resultRoute = RegExp(r'^/api/matches/([^/]+)/result$');

  Future<void> handleApi(HttpRequest req, HttpResponse res, Uri url) async {
    final path = url.path;
    final method = req.method;
    RegExpMatch? m;

    if (method == 'GET' && path == '/api/health') {
      db.select('SELECT 1');
      return _sendJson(res, 200, {'status': 'ok'});
    }

    // Public: standings
    if (method == 'GET' && (m = tournamentStandings.firstMatch(path)) != null) {
      final tournamentId = _parseId(m!.group(1)!, 'tournament id');
      final groupParam = url.queryParameters['group'];
      final groupId = (groupParam != null && groupParam.isNotEmpty && groupParam != 'all')
          ? _parseId(groupParam, 'group id')
          : null;
      final payload = getStandings(db, tournamentId, groupId: groupId);
      final body = jsonEncode({'data': payload.toJson(teamUrl: teamUrlFor)});
      final digest = base64Url.encode(sha1.convert(utf8.encode(body)).bytes).replaceAll('=', '');
      final etag = '"$digest"';
      // no-cache = always revalidate; 304s keep slow connections cheap and results never stale.
      final headers = {'ETag': etag, 'Cache-Control': 'no-cache', ..._securityHeaders};
      if (req.headers.value('if-none-match') == etag) {
        res.statusCode = 304;
        _applyHeaders(res, headers);
        return res.close();
      }
      final bytes = utf8.encode(body);
      res.statusCode = 200;
      _applyHeaders(res, {'Content-Type': 'application/json; charset=utf-8', ...headers});
      res.contentLength = bytes.length;
      res.add(bytes);
      return res.close();
    }

    // Organizer/admin: force recalculation
    if (method == 'POST' && (m = recalcRoute.firstMatch(path)) != null) {
      final tournamentId = _parseId(m!.group(1)!, 'tournament id');
      final actor = authenticate(db, req.headers.value('authorization'));
      final tournament = repo.getTournament(db, tournamentId);
      if (tournament == null) {
        // 401/403 first for callers that aren't allowed to know whether the tournament exists
        assertCanManageTournament(actor, {'organizer_id': -1});
        throw Errors.tournamentNotFound(tournamentId);
      }
      assertCanManageTournament(actor, tournament);
      return _sendJson(
          res, 200, {'data': recalculateTournament(db, tournamentId).toJson(teamUrl: teamUrlFor)});
    }

    // Admin: consistency audit
    if (method == 'GET' && (m = auditRoute.firstMatch(path)) != null) {
      assertAdmin(authenticate(db, req.headers.value('authorization')));
      return _sendJson(
          res, 200, {'data': auditTournament(db, _parseId(m!.group(1)!, 'tournament id')).toJson()});
    }

    // Organizer/admin: submit or correct a result
    if (method == 'PUT' && (m = resultRoute.firstMatch(path)) != null) {
      final matchId = _parseId(m!.group(1)!, 'match id');
      final actor = authenticate(db, req.headers.value('authorization'));
      final body = await _readJsonBody(req);
      final out = submitResult(db, actor, matchId, body);
      return _sendJson(res, 200, {'data': out.toJson(teamUrl: teamUrlFor)});
    }

    // Organizer/admin: cancel/revert a result
    if (method == 'DELETE' && (m = resultRoute.firstMatch(path)) != null) {
      final matchId = _parseId(m!.group(1)!, 'match id');
      final actor = authenticate(db, req.headers.value('authorization'));
      final body = await _readJsonBody(req);
      final out = revertResult(db, actor, matchId, body);
      return _sendJson(res, 200, {'data': out.toJson(teamUrl: teamUrlFor)});
    }

    throw AppError('NOT_FOUND', 404, 'Endpoint not found.');
  }

  Future<void> handleStatic(HttpRequest req, HttpResponse res, Uri url) async {
    if (req.method != 'GET' && req.method != 'HEAD') {
      res.statusCode = 405;
      _applyHeaders(res, {'Allow': 'GET, HEAD', ..._securityHeaders});
      return res.close();
    }
    final rel = url.path == '/'
        ? 'index.html'
        : Uri.decodeComponent(url.path).replaceFirst(RegExp(r'^/+'), '');
    final full = p.normalize(p.join(root, rel));
    if (full != root && !p.isWithin(root, full)) {
      res.statusCode = 403;
      _applyHeaders(res, _securityHeaders);
      return res.close();
    }
    final List<int> data;
    try {
      data = await File(full).readAsBytes();
    } on FileSystemException {
      res.statusCode = 404;
      _applyHeaders(res, {'Content-Type': 'text/plain; charset=utf-8', ..._securityHeaders});
      res.write('Not found');
      return res.close();
    }
    res.statusCode = 200;
    _applyHeaders(res, {
      'Content-Type': _mime[p.extension(full)] ?? 'application/octet-stream',
      'Cache-Control': 'no-cache',
      ..._securityHeaders,
    });
    if (req.method == 'HEAD') return res.close();
    res.contentLength = data.length;
    res.add(data);
    return res.close();
  }

  return (HttpRequest req) async {
    final res = req.response;
    try {
      final url = req.uri;
      if (url.path.startsWith('/api/')) {
        await handleApi(req, res, url);
      } else {
        await handleStatic(req, res, url);
      }
    } catch (err) {
      try {
        await _sendError(res, err, log);
      } catch (_) {
        // headers were already sent; just end the response
        try {
          await res.close();
        } catch (_) {}
      }
    }
  };
}

/// Start the HTTP server. Use `port: 0` to let the OS choose a free port (see `server.port`).
Future<HttpServer> createServer({
  required Database db,
  String? teamUrlTemplate,
  String? publicDir,
  void Function(String tag, Object error)? logError,
  Object? host,
  int port = 0,
}) async {
  final handler = createApp(
    db: db,
    teamUrlTemplate: teamUrlTemplate,
    publicDir: publicDir,
    logError: logError,
  );
  final server = await HttpServer.bind(host ?? InternetAddress.loopbackIPv4, port);
  server.listen(handler);
  return server;
}
