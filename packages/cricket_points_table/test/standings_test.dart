import 'package:bd_sports_cricket_points_table/core/app_error.dart';
import 'package:bd_sports_cricket_points_table/service.dart' as svc;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void near(double a, double b) =>
    expect((a - b).abs() < 1e-9, isTrue, reason: '$a !~ $b');

Matcher appError(int status, [String? code]) => throwsA(isA<AppError>()
    .having((e) => e.status, 'status', status)
    .having((e) => e.code, 'code', code ?? isA<String>()));

void main() {
  test('TEST 1 — basic win', () {
    final w = world();
    final m = w.match('Alpha', 'Bravo');
    w.completed(m, w.inn('Alpha', 160, 8, '20.0'), w.inn('Bravo', 150, 9, '20.0'));
    final a = w.row('Alpha'), b = w.row('Bravo');
    expect([a.mp, a.w, a.l, a.pts], [1, 1, 0, 2]);
    expect([b.mp, b.w, b.l, b.pts], [1, 0, 1, 0]);
    expect(a.nrrDisplay, '+0.500');
    expect(b.nrrDisplay, '-0.500');
  });

  test('TEST 2 — abandoned match: A count, points, no NRR contribution', () {
    final w = world();
    final m = w.match('Alpha', 'Bravo');
    w.submit(m, {'resultType': 'abandoned'});
    for (final n in ['Alpha', 'Bravo']) {
      final r = w.row(n);
      expect([r.mp, r.w, r.l, r.a, r.pts, r.nrrDisplay], [1, 0, 0, 1, 1, '0.000']);
    }
    final x = w.db.standings.values.fold<int>(0,
        (p, s) => p + s.ballsFaced + s.runsScored + s.ballsBowled + s.runsConceded);
    expect(x, 0);
  });

  test('TEST 3 — no result is classified separately from a completed match', () {
    final w = world();
    final m = w.match('Alpha', 'Bravo');
    w.submit(m, {'resultType': 'no_result'});
    expect(w.db.matches[m]!.status, 'no_result');
    expect(w.row('Alpha').a, 1);
    expect(w.row('Alpha').w + w.row('Alpha').l, 0);
  });

  test('TEST 4 — NRR with known dataset', () {
    final w = world();
    w.completed(w.match('Alpha', 'Bravo'), w.inn('Alpha', 180, 5, '20.0'),
        w.inn('Bravo', 171, 8, '20.0'));
    w.completed(w.match('Alpha', 'Charlie'), w.inn('Charlie', 140, 7, '20.0'),
        w.inn('Alpha', 141, 4, '18.2'));
    near(w.row('Alpha').nrr, 321 * 6 / 230 - 311 * 6 / 240);
  });

  test('TEST 6 — all out uses the full quota; TEST 7 — successful chase uses actual balls',
      () {
    final w = world();
    w.completed(w.match('Alpha', 'Bravo'), w.inn('Alpha', 120, 10, '15.3'),
        w.inn('Bravo', 121, 3, '14.2'));
    final a = w.db.standings.values.firstWhere((s) => s.teamId == w.team['Alpha']);
    expect(a.ballsFaced, 120); // all out in 15.3 -> full 20 overs
    expect(a.ballsBowled, 86); // opponent chased in 14.2 -> actual balls
    near(w.row('Alpha').nrr, 120 / 20 - 121 * 6 / 86);
    near(w.row('Bravo').nrr, 121 * 6 / 86 - 120 / 20);
    expect(w.row('Bravo').nrrDisplay, '+2.442');
  });

  test('TEST 8 — multiple matches: stats and ranking', () {
    final w = world();
    w.completed(w.match('Alpha', 'Bravo'), w.inn('Alpha', 160, 8, '20.0'),
        w.inn('Bravo', 150, 9, '20.0'));
    w.submit(w.match('Charlie', 'Delta'), {'resultType': 'abandoned'});
    w.completed(w.match('Alpha', 'Charlie'), w.inn('Charlie', 100, 10, '15.0'),
        w.inn('Alpha', 101, 2, '10.0'));
    final t = w.table();
    expect(
      t.map((r) => [r.team, r.pos, r.mp, r.w, r.l, r.a, r.pts]).toList(),
      [
        ['Alpha', 1, 2, 2, 0, 0, 4],
        ['Delta', 2, 1, 0, 0, 1, 1],
        ['Charlie', 3, 2, 0, 1, 1, 1],
        ['Bravo', 4, 1, 0, 1, 0, 0],
      ],
    );
    near(t[0].nrr, 261 / 30 - 250 / 40);
    near(w.row('Charlie').nrr, 100 / 20 - 101 / 10);
  });

  test('ranking ties keep the tied position; unplayed teams share POS 1', () {
    final w = world();
    expect(w.table().map((r) => r.pos).toList(), [1, 1, 1, 1]);
  });

  test('TEST 9 — groups are independent', () {
    final w = world(
        teamNames: ['A1', 'B1', 'A2', 'B2'], groups: ['Group A', 'Group B']);
    w.completed(w.match('A1', 'A2', g: 'Group A'), w.inn('A1', 150, 5, '20.0'),
        w.inn('A2', 140, 9, '20.0'));
    expect(w.table(g: 'Group A').map((r) => r.team).toList()..sort(), ['A1', 'A2']);
    expect(
        w.table(g: 'Group B').map((r) => [r.team, r.mp, r.pts]).toList()
          ..sort((a, b) => (a[0] as String).compareTo(b[0] as String)),
        [
          ['B1', 0, 0],
          ['B2', 0, 0]
        ]);
    expect(w.row('A1', g: 'Group A').pts, 2);
    // cross-group match is refused
    final bad = w.match('A1', 'B1', g: 'Group A');
    expect(() => w.submit(bad, {'resultType': 'abandoned'}),
        appError(422, 'GROUP_MISMATCH'));
  });

  test('TEST 10 — corrected result replaces the previous contribution', () {
    final w = world();
    final m = w.match('Alpha', 'Bravo');
    w.completed(m, w.inn('Alpha', 160, 8, '20.0'), w.inn('Bravo', 150, 9, '20.0'));
    final r = w.completed(
        m, w.inn('Alpha', 150, 8, '20.0'), w.inn('Bravo', 151, 5, '19.0'));
    expect(r.corrected, isTrue);
    final a = w.row('Alpha');
    expect([a.w, a.l, a.pts, a.mp], [0, 1, 0, 1]);
    expect([w.row('Bravo').w, w.row('Bravo').pts], [1, 2]);
    near(w.row('Bravo').nrr, 151 * 6 / 114 - 150 / 20);
    expect(w.db.innings.length, 2);
  });

  test('TEST 11 — reverting a result removes its contribution', () {
    final w = world();
    final m = w.match('Alpha', 'Bravo');
    w.completed(m, w.inn('Alpha', 160, 8, '20.0'), w.inn('Bravo', 150, 9, '20.0'));
    final out = svc.revertResult(w.db, w.organizer, w.tid, m);
    expect(out.reverted, isTrue);
    for (final n in ['Alpha', 'Bravo']) {
      expect([w.row(n).mp, w.row(n).pts, w.row(n).nrrDisplay], [0, 0, '0.000']);
    }
    expect(w.db.matches[m]!.status, 'scheduled');
  });

  test('TEST 12 — duplicate processing is idempotent', () {
    final w = world();
    final m = w.match('Alpha', 'Bravo');
    svc.SubmitOutcome go() => w.completed(
        m, w.inn('Alpha', 160, 8, '20.0'), w.inn('Bravo', 150, 9, '20.0'));
    expect(go().unchanged, isFalse);
    for (var i = 0; i < 4; i++) {
      expect(go().unchanged, isTrue);
    }
    expect([w.row('Alpha').mp, w.row('Alpha').w, w.row('Alpha').pts], [1, 1, 2]);
    svc.recalculate(w.db, w.admin, w.tid);
    svc.recalculate(w.db, w.admin, w.tid);
    expect([w.row('Alpha').mp, w.row('Alpha').pts], [1, 2]);
  });

  test('TEST 13 — invalid scorecards never produce fabricated NRR', () {
    final w = world();
    final m = w.match('Alpha', 'Bravo');
    final before = w.table().map((r) => [r.team, r.pos, r.mp, r.pts, r.nrrDisplay]).toString();
    final bad = <List<Map<String, Object?>>>[
      [w.inn('Alpha', 160, 8, '17.0'), w.inn('Bravo', 150, 9, '20.0')], // innings 1 ended early, not all out
      [w.inn('Alpha', 160, 8, '20.0'), w.inn('Bravo', 150, 9, '19.0')], // innings 2 ended early, no target
      [w.inn('Alpha', 160, 8, '20.7'), w.inn('Bravo', 150, 9, '20.0')], // impossible overs notation
      [w.inn('Alpha', 160, 8, '20.0'), w.inn('Alpha', 150, 9, '20.0')], // same team twice
      [w.inn('Alpha', -5, 8, '20.0'), w.inn('Bravo', 150, 9, '20.0')], // negative runs
      [w.inn('Alpha', 160, 11, '20.0'), w.inn('Bravo', 150, 9, '20.0')], // 11 wickets
      [w.inn('Alpha', 160, 8, '21.0'), w.inn('Bravo', 150, 9, '20.0')], // more than quota
      [
        {...w.inn('Alpha', 160, 8, '20.0'), 'allOut': true},
        w.inn('Bravo', 150, 9, '20.0')
      ], // all out with 8 wickets
    ];
    for (final innings in bad) {
      expect(
          () => w.submit(m, {'resultType': 'completed', 'innings': innings}),
          appError(422),
          reason: innings.toString());
    }
    expect(
        () => w.submit(m, {
              'resultType': 'completed',
              'innings': [w.inn('Alpha', 1, 1, '20.0')]
            }),
        appError(422, 'INVALID_SCORECARD'));
    expect(
        w.table().map((r) => [r.team, r.pos, r.mp, r.pts, r.nrrDisplay]).toString(),
        before);
    expect(w.db.matchResults.length, 0);
  });

  test('client-supplied points/NRR/winner fields are rejected', () {
    final w = world();
    final m = w.match('Alpha', 'Bravo');
    for (final extra in <Map<String, Object?>>[
      {'nrr': 9},
      {'points': 99},
      {'total_points': 5},
      {'winner': 'Alpha'},
    ]) {
      expect(() => w.submit(m, {'resultType': 'abandoned', ...extra}),
          appError(400, 'CLIENT_VALUES_REJECTED'));
    }
  });

  test('TEST 15 — empty tournament lists teams with zero stats and a message', () {
    final w = world(teamNames: ['Alpha', 'Bravo', 'Charlie']);
    final r = svc.getStandings(w.db, w.tid, null);
    expect(r.groups[0].rows.length, 3);
    expect(
        r.groups[0].rows
            .every((x) => x.mp == 0 && x.pts == 0 && x.nrrDisplay == '0.000'),
        isTrue);
    expect(r.message, contains('No completed matches'));
    expect(() => svc.getStandings(w.db, 999, null),
        appError(404, 'TOURNAMENT_NOT_FOUND'));
  });

  test('tournament points config wins over defaults; ties award tie points', () {
    final w = world(winPoints: 4, noResultPoints: 2, tiePoints: 3);
    w.completed(w.match('Alpha', 'Bravo'), w.inn('Alpha', 150, 8, '20.0'),
        w.inn('Bravo', 150, 9, '20.0'));
    w.submit(w.match('Alpha', 'Charlie'), {'resultType': 'no_result'});
    expect(w.row('Alpha').pts, 3 + 2);
    w.completed(w.match('Alpha', 'Delta'), w.inn('Alpha', 99, 8, '20.0'),
        w.inn('Delta', 100, 2, '10.0'));
    expect(w.row('Delta').pts, 4);
  });

  test('match states: cancelled/postponed rejected; scheduled/in-progress never counted',
      () {
    final w = world();
    expect(
        () => w.submit(w.match('Alpha', 'Bravo', status: 'cancelled'),
            {'resultType': 'abandoned'}),
        appError(409, 'MATCH_NOT_PLAYABLE'));
    expect(
        () => w.submit(w.match('Alpha', 'Bravo', status: 'postponed'),
            {'resultType': 'abandoned'}),
        appError(409, 'MATCH_NOT_PLAYABLE'));
    w.match('Alpha', 'Charlie', status: 'in_progress');
    expect(w.table().every((r) => r.mp == 0), isTrue);
  });

  test('different formats: T10 and ODI quotas come from tournament / match config',
      () {
    final t10 = world(overs: 10);
    t10.completed(t10.match('Alpha', 'Bravo'), t10.inn('Alpha', 100, 10, '8.0'),
        t10.inn('Bravo', 90, 4, '10.0'));
    near(t10.row('Alpha').nrr, 100 / 10 - 90 / 10);
    final odi = world(overs: 50);
    odi.completed(odi.match('Alpha', 'Bravo', oversAllotted: 50),
        odi.inn('Alpha', 300, 6, '50.0'), odi.inn('Bravo', 250, 10, '44.2'));
    near(odi.row('Alpha').nrr, 300 / 50 - 250 / 50);
  });

  test('DLS-affected result is counted but flagged and excluded from NRR', () {
    final w = world();
    w.submit(w.match('Alpha', 'Bravo'), {
      'resultType': 'completed',
      'dlsApplied': true,
      'winnerTeamId': w.team['Bravo'],
    });
    expect(w.row('Bravo').w, 1);
    expect(w.row('Bravo').nrrDisplay, '0.000');
    expect(w.row('Bravo').flags[0], contains('DLS'));
  });

  test('NRR failure on stored bad data is flagged, not fabricated', () {
    final w = world();
    final m = w.match('Alpha', 'Bravo');
    w.completed(m, w.inn('Alpha', 160, 8, '20.0'), w.inn('Bravo', 150, 9, '20.0'));
    // corrupt source data
    final idx = w.db.innings.indexWhere((i) => i.matchId == m && i.inningsNo == 1);
    w.db.innings[idx] = w.db.innings[idx].copyWith(legalBalls: 90);
    svc.recalculate(w.db, w.admin, w.tid);
    expect(w.row('Alpha').mp, 0);
    expect(w.row('Alpha').flags[0], matches(RegExp('Match #$m excluded')));
  });

  test('performance: 128 teams, 400 results recalculates quickly', () {
    final names = List.generate(128, (i) => 'T$i');
    final w = world(teamNames: names);
    final sw = Stopwatch()..start();
    var n = 0;
    for (var i = 0; i < 128 && n < 400; i++) {
      for (var j = i + 1; j < 128 && n < 400; j += 17) {
        final m = w.match(names[i], names[j]);
        w.completed(m, w.inn(names[i], 150 + (n % 20), 7, '20.0'),
            w.inn(names[j], 140 + (n % 7), 9, '20.0'));
        n++;
      }
    }
    expect(sw.elapsedMilliseconds < 20000, isTrue, reason: '${sw.elapsedMilliseconds}ms');
    expect(w.table().length, 128);
    final t1 = Stopwatch()..start();
    svc.recalculate(w.db, w.admin, w.tid);
    expect(t1.elapsedMilliseconds < 1000, isTrue,
        reason: 'single full recalculation should be well under a second');
  });

  test('non-cricket tournament is rejected (match type validation)', () {
    final w = world(sport: 'football');
    final m = w.match('Alpha', 'Bravo');
    expect(() => w.submit(m, {'resultType': 'abandoned'}),
        appError(422, 'NOT_CRICKET'));
    expect(() => svc.getStandings(w.db, w.tid, null), appError(422, 'NOT_CRICKET'));
  });

  test('tied matches are exposed per team (T) and count in MP', () {
    final w = world();
    w.completed(w.match('Alpha', 'Bravo'), w.inn('Alpha', 150, 8, '20.0'),
        w.inn('Bravo', 150, 9, '20.0'));
    final d = svc.getTeamDetail(w.db, w.tid, w.team['Alpha']!);
    expect([d.team.mp, d.team.t, d.team.pts, d.history[0].result], [1, 1, 1, 'T']);
  });
}
