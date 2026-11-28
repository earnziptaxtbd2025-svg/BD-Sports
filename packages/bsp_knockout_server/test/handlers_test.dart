import 'dart:async';
import 'dart:convert';

import 'package:bsp_knockout_server/bsp_knockout_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Request get(String path, {Actor? actor}) => Request('GET', Uri.parse('http://localhost$path'), context: {if (actor != null) 'actor': actor});

Request post(String path, {Actor? actor, String body = '{}'}) =>
    Request('POST', Uri.parse('http://localhost$path'), body: body, context: {if (actor != null) 'actor': actor});

Future<Map<String, dynamic>> readJson(Response r) async => jsonDecode(await r.readAsString()) as Map<String, dynamic>;

void main() {
  late MemoryKnockoutRepo repo;
  late KnockoutService svc;
  late KnockoutHandlers h;

  setUp(() async {
    repo = seed(4);
    svc = KnockoutService(repo: repo);
    h = KnockoutHandlers(service: svc, bus: repo.bus, heartbeat: const Duration(milliseconds: 40), onError: (e, s) {});
    await svc.initializeBracket(tournamentId: '1', actor: org);
  });

  test('public read endpoints return JSON; bad ids are rejected; unknown tournaments are 404', () async {
    final ok = await h.getBracket(get('/x'), '1');
    expect(ok.statusCode, 200);
    final body = await readJson(ok);
    expect(body['state'], 'ready');
    expect((body['tournament'] as Map)['id'], 1); // numeric ids stay numbers on the wire
    expect((await h.getBracket(get('/x'), '../etc')).statusCode, 400);
    final missing = await h.getBracket(get('/x'), '404');
    expect(missing.statusCode, 404);
    expect(((await readJson(missing))['error'] as Map)['code'], 'NOT_FOUND');
    expect((await h.getRound(get('/x'), '1', '1')).statusCode, 200);
    expect((await h.getRound(get('/x'), '1', 'abc')).statusCode, 400);
    expect((await h.getProgress(get('/x'), '1')).statusCode, 200);
    expect((await h.getChampion(get('/x'), '1')).statusCode, 200);
    expect((await h.getHistory(get('/x?limit=5'), '1')).statusCode, 200);
  });

  test('canView hides a tournament as 404', () async {
    final hidden = KnockoutHandlers(service: svc, canView: (r, t) => false);
    expect((await hidden.getBracket(get('/x'), '1')).statusCode, 404);
  });

  test('advance needs a signed-in organizer; the winner comes from the stored result, not the client', () async {
    final m = at(repo, 1, 0);
    setResult(repo, m.id, '1');
    expect((await h.advance(post('/x'), '1', m.id)).statusCode, 401);
    expect((await h.advance(post('/x', actor: stranger), '1', m.id)).statusCode, 403);
    final ok = await h.advance(post('/x', actor: org, body: '{"winnerTeamId": 2}'), '1', m.id);
    expect(ok.statusCode, 200);
    final result = (await readJson(ok))['result'] as Map;
    expect([result['outcome'], result['toTeamId']], ['applied', 1]);
    expect((await h.advance(post('/x', actor: org, body: 'not json{'), '1', m.id)).statusCode, 200); // body is ignored
  });

  test('a blocked correction answers 409 DOWNSTREAM_LOCKED and the conflict can be listed and resolved', () async {
    final m = at(repo, 1, 0);
    await finish(svc, repo, m, '1');
    await finish(svc, repo, at(repo, 1, 1), '3');
    repo.patchMatch(at(repo, 2, 0).id, (f) => f.status = MatchStatus.ongoing);
    setResult(repo, m.id, '2');
    final blocked = await h.advance(post('/x', actor: org), '1', m.id);
    expect(blocked.statusCode, 409);
    final err = (await readJson(blocked))['error'] as Map;
    expect(err['code'], 'DOWNSTREAM_LOCKED');
    final conflictId = (err['details'] as Map)['conflictId'];

    expect((await h.conflicts(get('/x'), '1')).statusCode, 401);
    final list = (await readJson(await h.conflicts(get('/x', actor: org), '1')))['conflicts'] as List;
    expect(list.length, 1);
    expect((await h.resolveConflict(post('/x', actor: official, body: '{"resolution":"retry"}'), '1', '$conflictId')).statusCode, 403);
    final done = await h.resolveConflict(post('/x', actor: org, body: '{"resolution":"reset_downstream"}'), '1', '$conflictId');
    expect(done.statusCode, 200);
    expect((await readJson(done))['outcome'], 'resolved');
  });

  test('live stream: ready, change on commit, keep-alive, and cleanup on disconnect', () async {
    final res = await h.events(get('/x'), '1');
    expect(res.statusCode, 200);
    expect(res.headers['content-type'], contains('text/event-stream'));
    final text = StringBuffer();
    final sub = res.read().listen((b) => text.write(utf8.decode(b)));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(text.toString(), contains('event: ready'));
    expect(repo.bus.count('1'), 1);
    expect(h.openStreams, 1);

    await finish(svc, repo, at(repo, 1, 0), '1'); // commit publishes a change
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(text.toString(), contains('event: change'));
    expect(text.toString(), contains(': keep-alive'));

    await sub.cancel();
    expect(repo.bus.count('1'), 0);
    expect(h.openStreams, 0);
  });

  test('live stream is unavailable without a bus and limited by maxStreams', () async {
    expect((await KnockoutHandlers(service: svc).events(get('/x'), '1')).statusCode, 501);
    final tiny = KnockoutHandlers(service: svc, bus: repo.bus, maxStreams: 1);
    final first = await tiny.events(get('/x'), '1');
    final sub = first.read().listen((_) {});
    expect((await tiny.events(get('/x'), '1')).statusCode, 503);
    await sub.cancel();
  });

  test('initialize endpoint: third place flag from the JSON body', () async {
    final fresh = seed(4);
    final s2 = KnockoutService(repo: fresh);
    final h2 = KnockoutHandlers(service: s2, bus: fresh.bus, onError: (e, s) {});
    final res = await h2.initialize(post('/x', actor: org, body: '{"thirdPlace": true}'), '1');
    expect(res.statusCode, 200);
    expect((await readJson(res))['thirdPlace'], true);
  });
}
