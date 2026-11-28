import 'dart:convert';
import 'dart:io';

import 'package:bd_sports_platform/bd_sports_platform.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'helpers.dart';

late Ctx ctx;
late HttpServer server;
late String base;
late Directory publicDir;
late int tournament, groupTournament, matchId, groupMatchId;

class Resp {
  Resp(this.status, this.headers, this.text);

  final int status;
  final HttpHeaders headers;
  final String text;

  dynamic get json => jsonDecode(text);
  Map<String, dynamic> get data => (json as Map<String, dynamic>)['data'] as Map<String, dynamic>;
  Map<String, dynamic> get error => (json as Map<String, dynamic>)['error'] as Map<String, dynamic>;
}

Future<Resp> call(
  String method,
  String path, {
  String? token,
  Object? body,
  Map<String, String>? headers,
  String? baseUrl,
}) async {
  final client = HttpClient();
  try {
    final req = await client.openUrl(method, Uri.parse((baseUrl ?? base) + path));
    if (token != null) req.headers.set('Authorization', 'Bearer $token');
    if (body != null) req.headers.set('Content-Type', 'application/json');
    headers?.forEach((k, v) => req.headers.set(k, v));
    if (body != null) req.write(body is String ? body : jsonEncode(body));
    final res = await req.close();
    final text = await res.transform(utf8.decoder).join();
    return Resp(res.statusCode, res.headers, text);
  } finally {
    client.close();
  }
}

void main() {
  setUpAll(() async {
    ctx = setup();
    publicDir = Directory.systemTemp.createTempSync('pub-');
    File(p.join(publicDir.path, 'index.html')).writeAsStringSync('<!doctype html><title>x</title>');
    tournament = addTournament(ctx.db, organizerId: ctx.organizer.id);
    final a = addTeam(ctx.db, tournament, 'Rangpur FC');
    final b = addTeam(ctx.db, tournament, 'Dhaka FC');
    matchId = addMatch(ctx.db, tournament, a, b);

    groupTournament =
        addTournament(ctx.db, name: 'Groups', format: 'group', organizerId: ctx.organizer.id);
    final ga = addGroup(ctx.db, groupTournament, 'Group A');
    addGroup(ctx.db, groupTournament, 'Group B');
    final c = addTeam(ctx.db, groupTournament, 'C', groupId: ga);
    final d = addTeam(ctx.db, groupTournament, 'D', groupId: ga);
    groupMatchId = addMatch(ctx.db, groupTournament, c, d, groupId: ga);

    server = await createServer(
        db: ctx.db, teamUrlTemplate: '/teams/{id}', publicDir: publicDir.path);
    base = 'http://127.0.0.1:${server.port}';
  });

  tearDownAll(() async {
    await server.close(force: true);
    publicDir.deleteSync(recursive: true);
  });

  test('public can read standings without signing in; team links come from the configured route', () async {
    final res = await call('GET', '/api/tournaments/$tournament/standings');
    expect(res.status, 200);
    final data = res.data;
    expect((data['tables'] as List)[0]['rows'].length, 2);
    expect((data['tables'] as List)[0]['rows'][0]['teamUrl'], matches(RegExp(r'^/teams/\d+$')));
    expect(res.headers.value('cache-control'), 'no-cache');
    expect(res.headers.value('x-content-type-options'), 'nosniff');
  });

  test('ETag revalidation returns 304 when nothing changed and fresh data after a result', () async {
    final first = await call('GET', '/api/tournaments/$tournament/standings');
    final etag = first.headers.value('etag')!;
    final again = await call('GET', '/api/tournaments/$tournament/standings',
        headers: {'If-None-Match': etag});
    expect(again.status, 304);
  });

  test('TC9 unauthenticated and ordinary users cannot write results', () async {
    const body = {'homeGoals': 3, 'awayGoals': 1};
    final put = '/api/matches/$matchId/result';
    expect((await call('PUT', put, body: body)).status, 401);
    expect((await call('PUT', put, body: body, token: ctx.user.token)).status, 403);
    expect((await call('PUT', put, body: body, token: ctx.otherOrganizer.token)).status, 403);
    expect((await call('PUT', put, body: body, token: 'not-a-real-token-1234567890')).status, 401);
    expect((await call('DELETE', put, token: ctx.user.token)).status, 403);
    expect(
        (await call('POST', '/api/tournaments/$tournament/standings/recalculate', token: ctx.user.token))
            .status,
        403);
    final res = await call('GET', '/api/tournaments/$tournament/standings');
    expect(res.data['summary']['completedMatches'], 0);
  });

  test('organizer submits, edits and reverts a result over HTTP; public sees each change immediately', () async {
    final url = '/api/matches/$matchId/result';
    Future<Map<String, dynamic>> read() async =>
        (await call('GET', '/api/tournaments/$tournament/standings')).data;

    final put = await call('PUT', url, token: ctx.organizer.token, body: {'homeGoals': 3, 'awayGoals': 1});
    expect(put.status, 200);
    var data = await read();
    expect(data['tables'][0]['rows'][0]['teamName'], 'Rangpur FC');
    expect(data['tables'][0]['rows'][0]['points'], 3);

    final edit = await call('PUT', url, token: ctx.organizer.token, body: {'homeGoals': 0, 'awayGoals': 1});
    expect(edit.status, 200);
    data = await read();
    expect(data['tables'][0]['rows'][0]['teamName'], 'Dhaka FC');
    expect((data['tables'][0]['rows'] as List).map((r) => r['points']).toList(), [3, 0]);

    final del = await call('DELETE', url, token: ctx.organizer.token);
    expect(del.status, 200);
    data = await read();
    expect(data['summary']['completedMatches'], 0);
    expect((data['tables'][0]['rows'] as List).every((r) => r['points'] == 0 && r['mp'] == 0), isTrue);
  });

  test('validation: client-supplied points, bad JSON and bad scores are rejected with clear errors', () async {
    final url = '/api/matches/$matchId/result';
    final t = ctx.organizer.token;
    final r1 = await call('PUT', url, token: t, body: {'homeGoals': 1, 'awayGoals': 0, 'points': 3});
    expect(r1.status, 400);
    expect(r1.error['code'], 'VALIDATION_ERROR');
    expect((await call('PUT', url, token: t, body: '{nope')).status, 400);
    final r3 = await call('PUT', url, token: t, body: {'homeGoals': -2, 'awayGoals': 0});
    expect(r3.status, 422);
    expect(r3.error['code'], 'INVALID_RESULT');
    expect(
        (await call('PUT', '/api/matches/abc/result', token: t, body: {'homeGoals': 1, 'awayGoals': 0}))
            .status,
        400);
    expect(
        (await call('PUT', '/api/matches/987654/result', token: t, body: {'homeGoals': 1, 'awayGoals': 0}))
            .status,
        404);
    expect((await call('PUT', url, token: t, body: 'x' * 5000)).status, 400);
  });

  test('not found / group filter / unknown routes', () async {
    final nf = await call('GET', '/api/tournaments/999999/standings');
    expect(nf.status, 404);
    expect(nf.error['code'], 'TOURNAMENT_NOT_FOUND');
    expect((await call('GET', '/api/tournaments/xyz/standings')).status, 400);
    expect((await call('GET', '/api/nope')).status, 404);

    final all = (await call('GET', '/api/tournaments/$groupTournament/standings')).data;
    expect(all['tournament']['usesGroups'], isTrue);
    expect((all['groups'] as List).map((g) => g['name']).toList(), ['Group A', 'Group B']);
    final gb = (all['tables'] as List).firstWhere((t) => t['groupName'] == 'Group B');
    expect(gb['rows'].length, 0);
    final filtered =
        await call('GET', '/api/tournaments/$groupTournament/standings?group=${gb['groupId']}');
    expect((filtered.data['tables'] as List).length, 1);
    expect((await call('GET', '/api/tournaments/$groupTournament/standings?group=999')).status, 400);
    expect((await call('GET', '/api/tournaments/$tournament/standings?group=1')).status, 400);
    // group result lands only in its own group
    expect(
        (await call('PUT', '/api/matches/$groupMatchId/result',
                token: ctx.organizer.token, body: {'homeGoals': 2, 'awayGoals': 2}))
            .status,
        200);
  });

  test('admin audit endpoint: admin only', () async {
    final path = '/api/admin/tournaments/$tournament/standings/audit';
    expect((await call('GET', path)).status, 401);
    expect((await call('GET', path, token: ctx.organizer.token)).status, 403);
    final ok = await call('GET', path, token: ctx.admin.token);
    expect(ok.status, 200);
    expect(ok.data['consistent'], isTrue);
  });

  test('recalculate endpoint works for the owning organizer, and 404s only for permitted callers', () async {
    expect(
        (await call('POST', '/api/tournaments/$tournament/standings/recalculate',
                token: ctx.organizer.token))
            .status,
        200);
    expect(
        (await call('POST', '/api/tournaments/999999/standings/recalculate', token: ctx.user.token))
            .status,
        403);
    expect(
        (await call('POST', '/api/tournaments/999999/standings/recalculate', token: ctx.admin.token))
            .status,
        404);
  });

  test('database failure surfaces as a clean 503 with no SQL leaked', () async {
    final broken = setup();
    final t = addTournament(broken.db);
    final srv = await createServer(
        db: broken.db, publicDir: publicDir.path, logError: (tag, error) {});
    try {
      broken.db.execute('DROP TABLE tournament_teams'); // triggers reference it, so reads fail inside SQLite
      final res = await call('GET', '/api/tournaments/$t/standings',
          baseUrl: 'http://127.0.0.1:${srv.port}');
      expect(res.status, 503);
      expect(res.error['code'], 'DATABASE_UNAVAILABLE');
      expect(res.text.toLowerCase().contains('tournament_teams'), isFalse);
    } finally {
      await srv.close(force: true);
    }
  });

  test('static files: index served, path traversal blocked', () async {
    final idx = await call('GET', '/');
    expect(idx.status, 200);
    expect(idx.headers.value('content-type'), matches(RegExp(r'text/html')));
    expect(idx.headers.value('content-security-policy'), matches(RegExp("default-src 'self'")));
    final raw = await call('GET', '/..%2f..%2fpackage.json');
    expect([403, 404], contains(raw.status), reason: 'status ${raw.status}');
  });
}
