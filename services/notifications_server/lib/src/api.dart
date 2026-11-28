/// JSON API. Run: dart run bin/api.dart --db bsp.db --port 8000
///
/// [ApiApp.handle] is transport-independent (used directly by the tests); [serve] binds it to dart:io.
import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'db.dart' as db;
import 'fixtures.dart' show hashToken;
import 'service.dart' as service;
import 'service.dart' show AppError, NotFound, ValidationError;

const int maxBody = 16 * 1024;

class TooMany extends AppError {
  TooMany(super.message);
  @override
  int get status => 429;
  @override
  String get code => 'rate_limited';
}

class Unauthorized extends AppError {
  Unauthorized() : super('Please sign in to continue.');
  @override
  int get status => 401;
  @override
  String get code => 'unauthorized';
}

/// In-memory sliding-window limiter (per process).
class RateLimiter {
  final int limit;
  final double window;
  final Map<Object, List<double>> _hits = {};
  final Stopwatch _clock = Stopwatch()..start();

  RateLimiter(this.limit, [this.window = 60]);

  void check(Object key) {
    final now = _clock.elapsedMicroseconds / 1e6;
    final q = _hits.putIfAbsent(key, () => []);
    while (q.isNotEmpty && now - q.first > window) {
      q.removeAt(0);
    }
    if (q.length >= limit) {
      throw TooMany('Too many requests. Please slow down.');
    }
    q.add(now);
  }
}

class ApiResponse {
  final int status;
  final List<int> body;
  final String contentType;
  ApiResponse(this.status, this.body, [this.contentType = 'application/json']);

  Map<String, dynamic> get json => jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
}

typedef _Handler = Object? Function(
    Database c, int u, List<String> m, Map<String, String> q, Map<String, dynamic> b);

class _Route {
  final String method;
  final RegExp pattern;
  final _Handler fn;
  _Route(this.method, String pattern, this.fn) : pattern = RegExp('^$pattern\$');
}

int _int(String s) {
  final v = int.tryParse(s);
  if (v == null) throw ValidationError('Invalid id.');
  return v;
}

final List<_Route> _routes = [
  _Route('GET', r'/api/notifications', (c, u, m, q, b) => service.listNotifications(c, u,
      limit: q['limit'] ?? 20,
      beforeId: (q['cursor'] == null || q['cursor']!.isEmpty) ? null : q['cursor'],
      unreadOnly: q['unread'] == '1',
      ntype: q['type'],
      group: q['group'])),
  _Route('GET', r'/api/notifications/unread-count',
      (c, u, m, q, b) => {'unread_count': service.unreadCount(c, u)}),
  _Route('PATCH', r'/api/notifications/read-all', (c, u, m, q, b) => service.markAllRead(c, u)),
  _Route('GET', r'/api/notifications/preferences', (c, u, m, q, b) => service.getPreferences(c, u)),
  _Route('PUT', r'/api/notifications/preferences',
      (c, u, m, q, b) => service.updatePreferences(c, u, b)),
  _Route('POST', r'/api/notifications/devices',
      (c, u, m, q, b) => service.registerDevice(c, u, b['device_token'], b['platform'])),
  _Route('DELETE', r'/api/notifications/devices/([^/]+)',
      (c, u, m, q, b) => service.unregisterDevice(c, u, Uri.decodeComponent(m[0]))),
  _Route('PATCH', r'/api/notifications/(\d+)/read', (c, u, m, q, b) => service.markRead(c, u, _int(m[0]))),
  _Route('PATCH', r'/api/notifications/(\d+)/unread', (c, u, m, q, b) => service.markUnread(c, u, _int(m[0]))),
  _Route('DELETE', r'/api/notifications/(\d+)',
      (c, u, m, q, b) => service.deleteNotification(c, u, _int(m[0]))),
  // Trusted organizer actions. Notifications are derived server-side from the resulting state change;
  // the client can never submit a notification type or recipient list.
  _Route('PATCH', r'/api/tournaments/(\d+)/status',
      (c, u, m, q, b) => service.changeTournamentStatus(c, _int(m[0]), b['status'], u)),
  _Route('PATCH', r'/api/matches/(\d+)/schedule',
      (c, u, m, q, b) => service.setMatchSchedule(c, _int(m[0]), b['scheduled_at'], u)),
];

Object? route(Database conn, int uid, String method, String path, Map<String, String> q,
    Map<String, dynamic> body) {
  var known = false;
  for (final r in _routes) {
    final mt = r.pattern.firstMatch(path);
    if (mt != null) {
      known = true;
      if (r.method == method) {
        return r.fn(conn, uid, [for (var i = 1; i <= mt.groupCount; i++) mt.group(i)!], q, body);
      }
    }
  }
  throw known ? AppError('Method not allowed.') : NotFound('Route not found.');
}

class ApiApp {
  final String dbPath;
  final RateLimiter limiter;

  ApiApp(this.dbPath, {int writeLimit = 60}) : limiter = RateLimiter(writeLimit) {
    final init = db.connect(dbPath);
    db.initSchema(init);
    init.dispose();
  }

  ApiResponse _respond(int status, Object body, [String ctype = 'application/json']) =>
      ApiResponse(status, utf8.encode(body is String ? body : jsonEncode(body)), ctype);

  /// Handle one request. Never throws.
  ApiResponse handle({
    required String method,
    required String path,
    Map<String, String> query = const {},
    String? authorization,
    List<int> body = const [],
  }) {
    if (method == 'GET' && (path == '/' || path == '/index.html')) {
      return _respond(200, {'ok': true, 'data': {'service': 'bsp-notifications'}});
    }
    Database? conn;
    try {
      conn = db.connect(dbPath);
      final auth = authorization ?? '';
      if (!auth.startsWith('Bearer ')) {
        throw Unauthorized();
      }
      final u = db.fetchOne(conn, 'SELECT id FROM users WHERE token_hash=? AND is_active=1',
          [hashToken(auth.substring(7).trim())]);
      if (u == null) {
        throw Unauthorized();
      }
      final uid = u['id'] as int;
      var parsed = <String, dynamic>{};
      if (method == 'POST' || method == 'PUT' || method == 'PATCH') {
        if (body.length > maxBody) {
          throw ValidationError('Request body too large.');
        }
        if (body.isNotEmpty) {
          Object? v;
          try {
            v = jsonDecode(utf8.decode(body));
          } on FormatException {
            throw ValidationError('Body must be valid JSON.');
          }
          if (v is! Map) {
            throw ValidationError('Body must be a JSON object.');
          }
          parsed = Map<String, dynamic>.from(v);
        }
      }
      if (method != 'GET') {
        limiter.check(uid);
      }
      final data = route(conn, uid, method, path, query, parsed);
      return _respond(200, {'ok': true, 'data': data});
    } on AppError catch (e) {
      return _respond(e.status, {
        'ok': false,
        'error': {'code': e.code, 'message': e.message}
      });
    } catch (e, st) {
      stderr.writeln('unhandled error: $e\n$st'); // details only in server log, never in the response
      return _respond(500, {
        'ok': false,
        'error': {'code': 'server_error', 'message': 'Something went wrong. Please try again.'}
      });
    } finally {
      conn?.dispose();
    }
  }
}

/// Bind [app] to a dart:io HTTP server.
Future<HttpServer> serve(ApiApp app, {String host = '127.0.0.1', int port = 8000}) async {
  final server = await HttpServer.bind(host, port);
  server.listen((req) => _dispatch(app, req));
  return server;
}

Future<void> _dispatch(ApiApp app, HttpRequest req) async {
  try {
    final bytes = <int>[];
    if (req.method == 'POST' || req.method == 'PUT' || req.method == 'PATCH') {
      await for (final chunk in req) {
        bytes.addAll(chunk);
        if (bytes.length > maxBody) break; // too large: handle() answers 422
      }
    }
    final res = app.handle(
      method: req.method,
      path: req.uri.path,
      query: req.uri.queryParameters,
      authorization: req.headers.value(HttpHeaders.authorizationHeader),
      body: bytes,
    );
    req.response
      ..statusCode = res.status
      ..headers.set(HttpHeaders.contentTypeHeader, res.contentType)
      ..headers.set('Cache-Control', 'no-store')
      ..headers.set('X-Content-Type-Options', 'nosniff')
      ..contentLength = res.body.length
      ..add(res.body);
    await req.response.close();
  } catch (e) {
    try {
      req.response.statusCode = 500;
      await req.response.close();
    } catch (_) {}
  }
}
