// Dart port of tests/test_notifications.py (all 42 tests).  Run: dart test
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:bsp_notifications_server/bsp_server.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

int count(Database c, {int? uid, String? ntype}) {
  var sql = 'SELECT COUNT(*) FROM user_notifications WHERE 1=1';
  final a = <Object?>[];
  if (uid != null) {
    sql += ' AND user_id=?';
    a.add(uid);
  }
  if (ntype != null) {
    sql += ' AND notification_type=?';
    a.add(ntype);
  }
  return scalarInt(c, sql, a);
}

List<Map<String, Object?>> items(Map<String, Object?> r) => (r['items'] as List).cast<Map<String, Object?>>();

/// Per-test environment (the Python `Base` class).
class Fx {
  late final String dir;
  late final String path;
  late Database conn;
  late int org, a, b, far, t, cap1, cap2, p1, team1, team2;
  late String orgTok, aTok, bTok;

  Fx() {
    dir = Directory.systemTemp.createTempSync('bsp_test_').path;
    path = '$dir/test.db';
    conn = connect(path);
    initSchema(conn);
    final uOrg = addUser(conn, 'Organizer', 'Rangpur');
    org = uOrg.$1;
    orgTok = uOrg.$2;
    final uA = addUser(conn, 'Alice', 'Rangpur');
    a = uA.$1;
    aTok = uA.$2;
    final uB = addUser(conn, 'Bob', 'Rangpur');
    b = uB.$1;
    bTok = uB.$2;
    far = addUser(conn, 'Far', 'Sylhet').$1;
    t = addTournament(conn, org, startDate: '2026-12-10');
    cap1 = addUser(conn, 'Cap1', 'Rangpur').$1;
    cap2 = addUser(conn, 'Cap2', 'Dhaka').$1;
    p1 = addUser(conn, 'Player1', 'Rangpur').$1;
    team1 = addTeam(conn, 'Rangpur FC', captainId: cap1, members: [p1], tournamentId: t);
    team2 = addTeam(conn, 'Dhaka FC', captainId: cap2, tournamentId: t);
  }

  void close() {
    try {
      conn.dispose();
    } catch (_) {}
    try {
      Directory(dir).deleteSync(recursive: true);
    } catch (_) {}
  }

  int work({int limit = 100, bool pushEnabled = false, int batchSize = batchSizeDefault, DateTime? now}) =>
      processPendingEvents(conn, limit: limit, pushEnabled: pushEnabled, batchSize: batchSize, now: now);

  Json status(String st, [int? tid]) => changeTournamentStatus(conn, tid ?? t, st, org);

  /// Call the API like the Python WSGI `call` helper.
  (int, Map<String, dynamic>) call(String method, String pathWithQuery, {String? token, Object? body}) {
    final uri = Uri.parse(pathWithQuery);
    final res = ApiApp(path, writeLimit: 1000).handle(
      method: method,
      path: uri.path,
      query: uri.queryParameters,
      authorization: token == null ? null : 'Bearer $token',
      body: body == null ? const [] : utf8.encode(jsonEncode(body)),
    );
    return (res.status, res.json);
  }

  void bulkUsers(String prefix, int n) {
    conn.execute('BEGIN');
    final st = conn.prepare('INSERT INTO users(name,area) VALUES(?,?)');
    for (var i = 0; i < n; i++) {
      st.execute(['$prefix$i', 'Rangpur']);
    }
    st.dispose();
    conn.execute('COMMIT');
  }
}

late Fx fx;
void useFx() {
  setUp(() => fx = Fx());
  tearDown(() => fx.close());
}

Matcher throwsValidation = throwsA(isA<ValidationError>());

void main() {
  group('TestEvents', () {
    useFx();

    test('test01 new tournament published once and draft silent', () {
      fx.status('pending_approval');
      fx.work();
      expect(count(fx.conn), 0); // draft/pending never notify
      fx.status('published');
      fx.work();
      fx.work();
      expect(count(fx.conn, uid: fx.a, ntype: 'new_tournament'), 1);
      expect(count(fx.conn, uid: fx.far), 0); // other area excluded
      expect(count(fx.conn, uid: fx.org), 0); // organizer excluded
      final n = items(listNotifications(fx.conn, fx.a))[0];
      expect(n['message'], contains('Rangpur Champions Cup'));
      expect(n['action_target'], '/tournaments/${fx.t}');
    });

    test('test02 registration started no duplicates and reopen', () {
      fx.status('published');
      fx.status('registration_open');
      expect(fx.status('registration_open')['changed'], false); // repeated status -> no new event
      fx.work();
      fx.work();
      expect(count(fx.conn, uid: fx.a, ntype: 'registration_started'), 1);
      fx.status('registration_closed');
      fx.status('registration_open');
      fx.work(); // confirmed reopen
      expect(count(fx.conn, uid: fx.a, ntype: 'registration_started'), 2);
    });

    test('test03 registration closed once', () {
      fx.status('published');
      fx.status('registration_open');
      fx.status('registration_closed');
      fx.work();
      fx.work();
      expect(count(fx.conn, uid: fx.cap1, ntype: 'registration_closed'), 1);
      expect(count(fx.conn, uid: fx.p1, ntype: 'registration_closed'), 1);
      expect(count(fx.conn, uid: fx.a, ntype: 'registration_closed'), 0); // not associated with tournament
    });

    test('test04/05 schedule change and unchanged', () {
      final t0 = DateTime.utc(2026, 11, 25, 9, 0); // 3:00 PM Dhaka
      final m = addMatch(fx.conn, fx.t, fx.team1, fx.team2, t0);
      fx.status('published');
      expect(setMatchSchedule(fx.conn, m, iso(t0), fx.org)['changed'], false); // test 5
      fx.work();
      expect(count(fx.conn, ntype: 'match_schedule_change'), 0);
      setMatchSchedule(fx.conn, m, iso(t0.add(const Duration(days: 1, hours: 1))), fx.org);
      fx.work();
      fx.work();
      final n = items(listNotifications(fx.conn, fx.cap1))[0];
      expect(n['notification_type'], 'match_schedule_change');
      expect(n['message'], contains('Previous Schedule: 25 November 2026, 3:00 PM'));
      expect(n['message'], contains('Updated Schedule: 26 November 2026, 4:00 PM'));
      expect(n['message'], contains('Venue: Rangpur Stadium'));
      for (final u in [fx.cap1, fx.cap2, fx.p1]) {
        expect(count(fx.conn, uid: u, ntype: 'match_schedule_change'), 1);
      }
      expect(count(fx.conn, uid: fx.a, ntype: 'match_schedule_change'), 0);
    });

    test('schedule requires organizer and offset', () {
      final m = addMatch(fx.conn, fx.t, fx.team1, fx.team2, '2026-11-25T09:00:00Z');
      expect(() => setMatchSchedule(fx.conn, m, '2026-11-26T09:00:00Z', fx.a), throwsA(isA<Forbidden>()));
      expect(() => setMatchSchedule(fx.conn, m, '2026-11-26T09:00:00', fx.org), throwsValidation);
      expect(() => setMatchSchedule(fx.conn, 9999, '2026-11-26T09:00:00Z', fx.org), throwsA(isA<NotFound>()));
    });

    test('other match changes do not notify', () {
      final m = addMatch(fx.conn, fx.t, fx.team1, fx.team2, '2026-11-25T09:00:00Z');
      setMatchStatus(fx.conn, m, 'live', fx.org);
      fx.work();
      expect(count(fx.conn), 0);
    });
  });

  group('TestTomorrow', () {
    final now = DateTime.utc(2026, 11, 24, 18, 30); // 00:30 on 25 Nov in Dhaka -> "tomorrow" = 26 Nov
    setUp(() {
      fx = Fx();
      fx.status('published');
    });
    tearDown(() => fx.close());

    void runJob([int hour = 0]) {
      runTomorrowJob(fx.conn, now, hour);
      fx.work(now: now);
    }

    test('test06 reminder and repeat safety', () {
      addMatch(fx.conn, fx.t, fx.team1, fx.team2, DateTime.utc(2026, 11, 26, 9, 0));
      runJob();
      runJob();
      runJob();
      expect(count(fx.conn, uid: fx.cap1, ntype: 'tomorrow_match'), 1);
      final n = items(listNotifications(fx.conn, fx.p1))[0];
      expect(n['message'], contains('Date: 26 November 2026'));
      expect(n['message'], contains('tomorrow at 3:00 PM'));
      expect(n['message'], contains('Tournament: Rangpur Champions Cup'));
    });

    test('test07 cancelled postponed completed invalid excluded', () {
      for (final st in ['cancelled', 'postponed', 'completed']) {
        addMatch(fx.conn, fx.t, fx.team1, fx.team2, DateTime.utc(2026, 11, 26, 9, 0), status: st);
      }
      addMatch(fx.conn, fx.t, fx.team1, fx.team2, null);
      addMatch(fx.conn, fx.t, fx.team1, fx.team2, 'garbage');
      runJob();
      expect(count(fx.conn, ntype: 'tomorrow_match'), 0);
    });

    test('test15 timezone Asia/Dhaka', () {
      // 25 Nov 19:00Z = 26 Nov 01:00 Dhaka -> tomorrow (UTC date would say 25th)
      final yes1 = addMatch(fx.conn, fx.t, fx.team1, fx.team2, DateTime.utc(2026, 11, 25, 19, 0));
      // 26 Nov 17:59Z = 26 Nov 23:59 Dhaka -> tomorrow
      final yes2 = addMatch(fx.conn, fx.t, fx.team1, fx.team2, DateTime.utc(2026, 11, 26, 17, 59));
      // 26 Nov 18:00Z = 27 Nov 00:00 Dhaka -> NOT tomorrow
      final no1 = addMatch(fx.conn, fx.t, fx.team1, fx.team2, DateTime.utc(2026, 11, 26, 18, 0));
      // 25 Nov 10:00Z = 25 Nov 16:00 Dhaka -> today, not tomorrow
      final no2 = addMatch(fx.conn, fx.t, fx.team1, fx.team2, DateTime.utc(2026, 11, 25, 10, 0));
      runJob();
      final refs = fetchAll(fx.conn, 'SELECT event_reference_id FROM notification_events')
          .map((r) => r.values.first as int)
          .toSet();
      expect(refs, {yes1, yes2});
      expect(refs.intersection({no1, no2}), isEmpty);
    });

    test('reminder hour gate', () {
      addMatch(fx.conn, fx.t, fx.team1, fx.team2, DateTime.utc(2026, 11, 26, 9, 0));
      runJob(18);
      expect(count(fx.conn, ntype: 'tomorrow_match'), 0); // 00:30 local < 18:00
    });

    test('match moved after event is skipped', () {
      final m = addMatch(fx.conn, fx.t, fx.team1, fx.team2, DateTime.utc(2026, 11, 26, 9, 0));
      runTomorrowJob(fx.conn, now, 0);
      setMatchSchedule(fx.conn, m, '2026-12-30T09:00:00Z', fx.org);
      fx.work(now: now);
      expect(count(fx.conn, ntype: 'tomorrow_match'), 0);
    });
  });

  group('TestExtras', () {
    useFx();

    test('other timezone with DST', () {
      final t = addTournament(fx.conn, fx.org,
          name: 'NY Cup', sport: 'cricket', timezone: 'America/New_York', status: 'published');
      final h = addTeam(fx.conn, 'NY A', captainId: fx.a, tournamentId: t);
      final w = addTeam(fx.conn, 'NY B', captainId: fx.b, tournamentId: t);
      final now = DateTime.utc(2026, 10, 31, 23, 30); // 7:30 PM EDT, 31 Oct -> tomorrow = 1 Nov
      final yes = addMatch(fx.conn, t, h, w, DateTime.utc(2026, 11, 2, 4, 30)); // 1 Nov 23:30 EST (DST ended)
      addMatch(fx.conn, t, h, w, DateTime.utc(2026, 11, 2, 5, 30)); // 2 Nov 00:30 EST
      runTomorrowJob(fx.conn, now);
      processPendingEvents(fx.conn, now: now);
      final refs = fetchAll(fx.conn, 'SELECT event_reference_id FROM notification_events')
          .map((r) => r.values.first as int)
          .toSet();
      expect(refs, {yes});
    });

    test('category filter, image and registration info', () {
      fx.conn.execute(
          "UPDATE tournaments SET logo_url='https://cdn.example/logo.png', registration_deadline='2026-12-01T10:00:00Z' WHERE id=?",
          [fx.t]);
      fx.status('published');
      fx.status('registration_open');
      fx.work();
      final only = items(listNotifications(fx.conn, fx.a, ntype: 'registration_started'));
      expect(only.map((i) => i['notification_type']).toList(), ['registration_started']);
      expect(only[0]['image_url'], 'https://cdn.example/logo.png');
      expect(only[0]['message'], contains('Deadline: 1 December 2026, 4:00 PM'));
      expect(() => listNotifications(fx.conn, fx.a, ntype: 'bogus'), throwsValidation);
    });

    test('new tournament includes registration info when directly open', () {
      fx.status('published');
      fx.work(); // published only -> no registration line
      expect(items(listNotifications(fx.conn, fx.a))[0]['message'], isNot(contains('Registration: Open now')));
      final t2 = addTournament(fx.conn, fx.org, name: 'Cup Two');
      changeTournamentStatus(fx.conn, t2, 'published', fx.org);
      changeTournamentStatus(fx.conn, t2, 'registration_open', fx.org);
      fx.work();
      final msgs = items(listNotifications(fx.conn, fx.b))
          .where((i) => i['notification_type'] == 'new_tournament')
          .map((i) => i['message'] as String);
      expect(msgs.any((m) => m.contains('Cup Two')), true);
    });

    test('missing device token and user not found', () {
      expect(() => registerDevice(fx.conn, fx.a, null, 'android'), throwsValidation);
      expect(() => changeTournamentStatus(fx.conn, fx.t, 'published', 99999), throwsA(isA<NotFound>()));
      expect(() => changeTournamentStatus(fx.conn, 99999, 'published', fx.org), throwsA(isA<NotFound>()));
    });
  });

  group('TestSpec2', () {
    useFx();

    test('test17 empty history', () {
      final d = listNotifications(fx.conn, fx.a);
      expect(d['items'], isEmpty);
      expect(d['next_cursor'], isNull);
      expect(d['unread_count'], 0);
    });

    test('test18 large history pagination', () {
      for (var i = 0; i < 120; i++) {
        final t = addTournament(fx.conn, fx.org, name: 'Cup $i');
        changeTournamentStatus(fx.conn, t, 'published', fx.org);
      }
      fx.work(limit: 500);
      final seen = <int>[];
      Object? cur;
      var pages = 0;
      while (true) {
        final d = listNotifications(fx.conn, fx.a, limit: 50, beforeId: cur);
        pages++;
        seen.addAll(items(d).map((i) => i['id'] as int));
        cur = d['next_cursor'];
        expect(items(d).length, lessThanOrEqualTo(50));
        if (cur == null) break;
      }
      expect(seen.length, 120);
      expect(seen.toSet().length, 120);
      expect(pages, 3);
      expect(seen, [...seen]..sort((x, y) => y.compareTo(x)));
    });

    test('test19 simultaneous processing', () async {
      fx.bulkUsers('x', 3000);
      fx.status('published');
      final path = fx.path;
      final results = await Future.wait(List.generate(4, (_) => Isolate.run<String?>(() {
            final c = connect(path);
            try {
              processPendingEvents(c, batchSize: 200);
              return null;
            } catch (e) {
              return e.toString();
            } finally {
              c.dispose();
            }
          })));
      expect(results, everyElement(isNull));
      final expected = scalarInt(fx.conn, "SELECT COUNT(*) FROM users WHERE area='Rangpur' AND id<>?", [fx.org]);
      expect(count(fx.conn, ntype: 'new_tournament'), expected);
      expect(
          scalarInt(fx.conn,
              'SELECT COUNT(*) FROM (SELECT 1 FROM user_notifications GROUP BY user_id,event_id HAVING COUNT(*)>1)'),
          0);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('test20 database failure then retry', () {
      fx.bulkUsers('y', 600);
      fx.status('published');
      final victim = scalarInt(fx.conn, 'SELECT MAX(id) FROM users');
      fx.conn.execute('CREATE TRIGGER boom BEFORE INSERT ON user_notifications WHEN NEW.user_id=$victim '
          "BEGIN SELECT RAISE(ABORT,'simulated disk failure'); END");
      fx.work(batchSize: 100);
      final ev = fetchOne(fx.conn, 'SELECT processing_status,last_error FROM notification_events')!;
      expect(ev['processing_status'], 'failed');
      expect(ev['last_error'], contains('simulated'));
      final partial = count(fx.conn, ntype: 'new_tournament');
      expect(partial, greaterThan(0));
      expect(count(fx.conn, uid: victim), 0); // failed batch rolled back whole
      fx.conn.execute('DROP TRIGGER boom');
      fx.work(batchSize: 100);
      expect(fetchOne(fx.conn, 'SELECT processing_status FROM notification_events')!['processing_status'], 'done');
      expect(count(fx.conn, uid: victim, ntype: 'new_tournament'), 1);
      expect(
          scalarInt(fx.conn,
              'SELECT COUNT(*) FROM (SELECT 1 FROM user_notifications GROUP BY user_id,event_id HAVING COUNT(*)>1)'),
          0);
    });

    test('preferences persist after restart', () {
      updatePreferences(fx.conn, fx.a, {'registration_closed': false});
      fx.conn.dispose();
      final c2 = connect(fx.path);
      final p = getPreferences(c2, fx.a);
      expect(p['registration_closed'], false);
      expect(p['new_tournaments'], true);
      c2.dispose();
      fx.conn = connect(fx.path);
    });

    test('category groups tabs', () {
      addMatch(fx.conn, fx.t, fx.team1, fx.team2, '2026-11-25T09:00:00Z');
      fx.status('published');
      fx.status('registration_open');
      fx.status('registration_closed');
      fx.work();
      Set<Object?> g(String k) =>
          items(listNotifications(fx.conn, fx.cap1, group: k)).map((i) => i['notification_type']).toSet();
      expect(g('tournaments'), {'new_tournament'});
      expect(g('registration'), {'registration_started', 'registration_closed'});
      expect(g('matches'), <Object?>{});
      expect(() => listNotifications(fx.conn, fx.a, group: 'x'), throwsValidation);
    });

    test('message content fields', () {
      fx.conn.execute("UPDATE tournaments SET registration_deadline='2026-12-01T10:00:00Z' WHERE id=?", [fx.t]);
      fx.status('published');
      fx.status('registration_open');
      fx.status('registration_closed');
      fx.work();
      final by = {for (final i in items(listNotifications(fx.conn, fx.p1))) i['notification_type']: i};
      expect(by['registration_closed']!['title'], 'Registration Closed!');
      expect(by['registration_closed']!['message'], matches(RegExp(r'Closed on: \d+ \w+ 20\d\d')));
      final rs = items(listNotifications(fx.conn, fx.a));
      final started = rs.firstWhere((i) => i['notification_type'] == 'registration_started');
      expect(started['title'], 'Tournament Registration Started!');
      for (final needle in [
        'Registration is now open for Rangpur Champions Cup.',
        'Sport: Football',
        'Location: Rangpur',
        'Registration started:',
        'Deadline:'
      ]) {
        expect(started['message'], contains(needle));
      }
      final nw = rs.firstWhere((i) => i['notification_type'] == 'new_tournament');
      expect(nw['title'], 'New Tournament Published!');
      for (final needle in ['A new football tournament is now available.', 'Starts: 10 December 2026', 'Published:']) {
        expect(nw['message'], contains(needle));
      }
      expect((nw['payload'] as Map)['tournament_name'], 'Rangpur Champions Cup');
    });

    test('match number in schedule and reminder', () {
      final m = addMatch(fx.conn, fx.t, fx.team1, fx.team2, '2026-11-25T09:00:00Z', matchNumber: 7);
      fx.status('published');
      setMatchSchedule(fx.conn, m, '2026-11-26T10:00:00Z', fx.org);
      fx.work();
      final n = items(listNotifications(fx.conn, fx.cap1))
          .firstWhere((i) => i['notification_type'] == 'match_schedule_change');
      expect(n['message'], contains('Match: #7'));
      expect((n['payload'] as Map)['match_number'], 7);
      expect([n['match_id'], n['tournament_id'], n['action_target']], [m, fx.t, '/matches/$m']);
    });

    test('invalid timezone falls back to Dhaka', () {
      fx.conn.execute("UPDATE tournaments SET timezone='Mars/Olympus' WHERE id=?", [fx.t]);
      fx.status('published');
      addMatch(fx.conn, fx.t, fx.team1, fx.team2, DateTime.utc(2026, 11, 25, 19, 0));
      final now = DateTime.utc(2026, 11, 24, 18, 30);
      expect(runTomorrowJob(fx.conn, now, 0), 1);
    });

    test('pipeline stages independently', () {
      fx.status('published');
      final ev = Map<String, Object?>.from(fetchOne(fx.conn, 'SELECT * FROM notification_events')!);
      expect(identifyCategory(ev), 'new_tournaments');
      expect(() => identifyCategory({'event_type': 'bogus'}), throwsValidation);
      final ids = resolveRecipients(fx.conn, ev);
      expect(ids, contains(fx.a));
      expect(ids, isNot(contains(fx.far)));
      expect(ids, isNot(contains(fx.org)));
      updatePreferences(fx.conn, fx.a, {'new_tournaments': false});
      expect(resolveRecipients(fx.conn, ev), isNot(contains(fx.a)));
      expect(scalarInt(fx.conn, 'SELECT COUNT(*) FROM user_notifications'), 0); // nothing stored yet
      expect(ev['source_entity_type'], 'tournament');
      expect(ev['idempotency_key'], 'new_tournament:${fx.t}:1');
    });

    test('duplicate event injection blocked', () {
      final r = tx(fx.conn, () => [
            emitEvent(fx.conn, 'new_tournament', fx.t, 1),
            emitEvent(fx.conn, 'new_tournament', fx.t, 1),
          ]);
      expect(r, [true, false]);
      expect(fx.call('POST', '/api/notifications/events', token: fx.aTok, body: {}).$1, 404); // no public endpoint
    });

    test('worker runs without any app or client', () async {
      fx.status('published');
      final r = await runOnce(fx.conn);
      expect(r['events_processed'], 1);
      expect(count(fx.conn, uid: fx.a, ntype: 'new_tournament'), 1);
      expect((await runOnce(fx.conn))['events_processed'], 0);
    });

    test('api rejects bad group and bad timestamp', () {
      expect(fx.call('GET', '/api/notifications?group=zzz', token: fx.aTok).$1, 422);
      final m = addMatch(fx.conn, fx.t, fx.team1, fx.team2, '2026-11-25T09:00:00Z');
      expect(fx.call('PATCH', '/api/matches/$m/schedule', token: fx.orgTok, body: {'scheduled_at': 'tomorrow'}).$1,
          422);
      expect(count(fx.conn, ntype: 'match_schedule_change'), 0);
    });
  });

  group('TestPrefsInbox', () {
    useFx();

    void seedThree() {
      fx.status('published');
      fx.status('registration_open');
      fx.status('registration_closed');
      fx.work();
    }

    test('test08 preferences', () {
      updatePreferences(fx.conn, fx.a, {'new_tournaments': false});
      final p = getPreferences(fx.conn, fx.a);
      expect(p['new_tournaments'], false);
      expect(p['registration_started'], true); // independent
      fx.status('published');
      fx.status('registration_open');
      fx.work();
      expect(count(fx.conn, uid: fx.a, ntype: 'new_tournament'), 0);
      expect(count(fx.conn, uid: fx.a, ntype: 'registration_started'), 1);
      expect(count(fx.conn, uid: fx.b, ntype: 'new_tournament'), 1);
    });

    test('all disabled, validation and history kept', () {
      fx.status('published');
      fx.work();
      updatePreferences(fx.conn, fx.a, {for (final k in prefColumns.keys) k: false});
      expect(count(fx.conn, uid: fx.a), 1); // history not deleted
      fx.status('registration_open');
      fx.status('registration_closed');
      fx.work();
      expect(count(fx.conn, uid: fx.a), 1);
      for (final bad in [<String, Object?>{}, {'nope': true}, {'new_tournaments': 'yes'}]) {
        expect(() => updatePreferences(fx.conn, fx.a, bad), throwsValidation);
      }
      expect(scalarInt(fx.conn, 'SELECT COUNT(*) FROM notification_preferences WHERE user_id=?', [fx.a]), 1);
    });

    test('test09 mark read and unread', () {
      seedThree();
      expect(unreadCount(fx.conn, fx.a), 2);
      final nid = items(listNotifications(fx.conn, fx.a))[0]['id'] as int;
      expect(markRead(fx.conn, fx.a, nid)['unread_count'], 1);
      expect(markUnread(fx.conn, fx.a, nid)['unread_count'], 2);
    });

    test('test10 mark all read', () {
      seedThree();
      expect(markAllRead(fx.conn, fx.a)['updated'], 2);
      expect(unreadCount(fx.conn, fx.a), 0);
      expect(unreadCount(fx.conn, fx.b), 2); // only own notifications
    });

    test('pagination', () {
      seedThree();
      final p1 = listNotifications(fx.conn, fx.a, limit: 1);
      expect(items(p1).length, 1);
      expect(p1['next_cursor'], isNotNull);
      final p2 = listNotifications(fx.conn, fx.a, limit: 1, beforeId: p1['next_cursor']);
      expect(items(p2).length, 1);
      expect(p2['next_cursor'], isNull);
    });

    test('test12 duplicate processing', () {
      fx.status('published');
      fx.work();
      final ev = Map<String, Object?>.from(fetchOne(fx.conn, 'SELECT * FROM notification_events')!);
      for (var i = 0; i < 3; i++) {
        fanoutEvent(fx.conn, ev); // forced re-processing
      }
      expect(count(fx.conn, uid: fx.a, ntype: 'new_tournament'), 1);
      expect(scalarInt(fx.conn, 'SELECT COUNT(*) FROM notification_events'), 1);
    });

    test('failed event is retried', () {
      fx.status('published');
      fx.conn.execute('CREATE TRIGGER down BEFORE INSERT ON user_notifications '
          "BEGIN SELECT RAISE(ABORT,'db down'); END");
      fx.work();
      expect(fetchOne(fx.conn, 'SELECT processing_status FROM notification_events')!['processing_status'], 'failed');
      fx.conn.execute('DROP TRIGGER down');
      fx.work();
      expect(count(fx.conn, uid: fx.a, ntype: 'new_tournament'), 1);
    });
  });

  group('TestPush', () {
    useFx();

    test('test13/14 multi device and push failure keeps in-app', () async {
      registerDevice(fx.conn, fx.a, 'tokenAAAAAAAA1', 'android');
      registerDevice(fx.conn, fx.a, 'tokenAAAAAAAA2', 'ios');
      expect(scalarInt(fx.conn, 'SELECT COUNT(*) FROM device_tokens WHERE user_id=? AND is_active=1', [fx.a]), 2);
      expect(() => registerDevice(fx.conn, fx.a, 'bad token!', 'android'), throwsValidation);
      fx.status('published');
      fx.work(pushEnabled: true);
      final prov = _FakeProvider()..mode = 'down';
      final now = DateTime.now().toUtc();
      expect((await dispatchPush(fx.conn, prov, now: now))['failed'], 2);
      expect(count(fx.conn, uid: fx.a, ntype: 'new_tournament'), 1); // in-app preserved
      expect((await dispatchPush(fx.conn, prov, now: now))['failed'], 0); // backoff respected
      prov.mode = 'ok';
      expect((await dispatchPush(fx.conn, prov, now: now.add(const Duration(minutes: 5))))['sent'], 2); // retry works
      expect(jsonEncode(prov.sent), isNot(contains('Alice'))); // no personal data in payload
    });

    test('invalid token deactivated', () async {
      registerDevice(fx.conn, fx.a, 'tokenBADxxxxx', 'android');
      fx.status('published');
      fx.work(pushEnabled: true);
      final prov = _FakeProvider()..bad.add('tokenBADxxxxx');
      expect((await dispatchPush(fx.conn, prov))['invalid'], 1);
      expect(scalarInt(fx.conn, 'SELECT is_active FROM device_tokens'), 0);
      expect(count(fx.conn, uid: fx.a), 1);
    });

    test('unconfigured push is a no-op', () async {
      registerDevice(fx.conn, fx.a, 'tokenAAAAAAAA1', 'android');
      fx.status('published');
      fx.work(pushEnabled: false);
      expect(scalarInt(fx.conn, 'SELECT COUNT(*) FROM push_deliveries'), 0);
      expect(await dispatchPush(fx.conn, PushProvider()), {'sent': 0, 'failed': 0, 'invalid': 0});
    });
  });

  group('TestLarge', () {
    useFx();

    test('test16 large audience batching non-blocking', () async {
      const n = 20000;
      fx.bulkUsers('u', n);
      final sw = Stopwatch()..start();
      fx.status('published');
      expect(sw.elapsedMilliseconds, lessThan(500)); // status change only records the event; no fan-out inline
      final path = fx.path;
      final aId = fx.a;
      final stalls = Isolate.run<List<double>>(() {
        final other = connect(path);
        final out = <double>[];
        try {
          for (var i = 0; i < 20; i++) {
            final s = Stopwatch()..start();
            updatePreferences(other, aId, {'tomorrow_matches': false});
            out.add(s.elapsedMicroseconds / 1e6);
          }
        } finally {
          other.dispose();
        }
        return out;
      });
      fx.work(batchSize: 1000);
      final stall = await stalls;
      expect(count(fx.conn, ntype: 'new_tournament'), greaterThanOrEqualTo(n));
      expect(stall.reduce((x, y) => x > y ? x : y), lessThan(5)); // writers were not locked out by the fan-out
      final before = count(fx.conn, ntype: 'new_tournament');
      fx.work();
      expect(count(fx.conn, ntype: 'new_tournament'), before);
      expect(
          scalarInt(fx.conn,
              'SELECT COUNT(*) FROM (SELECT user_id,event_id FROM user_notifications GROUP BY 1,2 HAVING COUNT(*)>1)'),
          0);
    }, timeout: const Timeout(Duration(minutes: 5)));
  });

  group('TestApi', () {
    useFx();

    test('test11 user isolation and auth', () {
      fx.status('published');
      fx.work();
      final nid = items(listNotifications(fx.conn, fx.a))[0]['id'] as int;
      expect(fx.call('GET', '/api/notifications').$1, 401);
      expect(fx.call('GET', '/api/notifications', token: 'wrong').$1, 401);
      for (final (method, path) in [
        ('PATCH', '/api/notifications/$nid/read'),
        ('PATCH', '/api/notifications/$nid/unread'),
        ('DELETE', '/api/notifications/$nid'),
      ]) {
        expect(fx.call(method, path, token: fx.bTok).$1, 404);
      }
      final (_, body) = fx.call('GET', '/api/notifications', token: fx.bTok);
      final list = ((body['data'] as Map)['items'] as List).cast<Map>();
      expect(list.every((i) => i['id'] != nid), true);
      expect(unreadCount(fx.conn, fx.a), 1); // untouched
      expect(fx.call('PATCH', '/api/notifications/$nid/read', token: fx.aTok).$1, 200);
    });

    test('api preferences and spoof rejected', () {
      final (st, b) = fx.call('PUT', '/api/notifications/preferences', token: fx.aTok, body: {'tomorrow_matches': false});
      expect(st, 200);
      expect((b['data'] as Map)['tomorrow_matches'], false);
      expect(fx.call('PUT', '/api/notifications/preferences', token: fx.aTok, body: {'user_id': 5}).$1, 422);
      expect(fx.call('POST', '/api/notifications', token: fx.aTok, body: {'type': 'new_tournament'}).$1,
          400); // no client creation
      expect(fx.call('PATCH', '/api/tournaments/${fx.t}/status', token: fx.aTok, body: {'status': 'published'}).$1,
          403);
      expect(fx.call('PATCH', '/api/tournaments/${fx.t}/status', token: fx.orgTok, body: {'status': 'published'}).$1,
          200);
    });

    test('rate limit', () {
      final app = ApiApp(fx.path, writeLimit: 3);
      final codes = <int>[];
      for (var i = 0; i < 5; i++) {
        codes.add(app
            .handle(
              method: 'PUT',
              path: '/api/notifications/preferences',
              authorization: 'Bearer ${fx.aTok}',
              body: utf8.encode('{"new_tournaments": true}'),
            )
            .status);
      }
      expect(codes, [200, 200, 200, 429, 429]);
    });
  });
}

class _FakeProvider extends PushProvider {
  String mode = 'ok';
  final List<Map<String, Object?>> sent = [];
  final Set<String> bad = {};

  @override
  bool get configured => true;

  @override
  Future<void> send(String token, Map<String, Object?> payload) async {
    if (bad.contains(token)) throw InvalidToken();
    if (mode == 'down') throw ProviderUnavailable();
    sent.add({'token': token, 'payload': payload});
  }
}
