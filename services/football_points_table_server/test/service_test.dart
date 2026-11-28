import 'dart:convert';

import 'package:bd_sports_platform/bd_sports_platform.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'helpers.dart';

class Fixture {
  Fixture(this.ctx, this.t, this.rangpur, this.dhaka, this.bogra, this.m1, this.m2);

  final Ctx ctx;
  final int t, rangpur, dhaka, bogra, m1, m2;
  Database get db => ctx.db;
}

Fixture leagueFixture() {
  final ctx = setup();
  final t = addTournament(ctx.db, organizerId: ctx.organizer.id);
  final rangpur = addTeam(ctx.db, t, 'Rangpur FC');
  final dhaka = addTeam(ctx.db, t, 'Dhaka FC');
  final bogra = addTeam(ctx.db, t, 'Bogra FC');
  final m1 = addMatch(ctx.db, t, rangpur, dhaka);
  final m2 = addMatch(ctx.db, t, rangpur, bogra);
  return Fixture(ctx, t, rangpur, dhaka, bogra, m1, m2);
}

const zero = {'mp': 0, 'w': 0, 'd': 0, 'l': 0, 'points': 0, 'gf': 0, 'ga': 0, 'gd': 0, 'winPct': 0};

Matcher throwsSqlite(String text) => throwsA(isA<SqliteException>()
    .having((e) => e.toString(), 'toString', contains(text)));

void main() {
  test('submitting a result updates standings automatically (TC1 end to end)', () {
    final f = leagueFixture();
    final out = submitResult(f.db, f.ctx.organizerActor, f.m1, {'homeGoals': 3, 'awayGoals': 1});
    expect(out.unchanged, isFalse);
    final standings = getStandings(f.db, f.t);
    expect(stats(rowFor(standings, 'Rangpur FC')!),
        {'mp': 1, 'w': 1, 'd': 0, 'l': 0, 'points': 3, 'gf': 3, 'ga': 1, 'gd': 2, 'winPct': 100});
    expect(stats(rowFor(standings, 'Dhaka FC')!),
        {'mp': 1, 'w': 0, 'd': 0, 'l': 1, 'points': 0, 'gf': 1, 'ga': 3, 'gd': -2, 'winPct': 0});
    expect(stats(rowFor(standings, 'Bogra FC')!), zero);
    expect(standings.summary.completedMatches, 1);
    expect(standings.tables[0].rows[0].teamName, 'Rangpur FC');
  });

  test('TC5 editing a result replaces (not adds to) the previous contribution', () {
    final f = leagueFixture();
    final org = f.ctx.organizerActor;
    submitResult(f.db, org, f.m1, {'homeGoals': 3, 'awayGoals': 1});
    submitResult(f.db, org, f.m2, {'homeGoals': 2, 'awayGoals': 2});
    // correct m1: Dhaka actually won 2-0
    submitResult(f.db, org, f.m1, {'homeGoals': 0, 'awayGoals': 2});
    final s = getStandings(f.db, f.t);
    expect(stats(rowFor(s, 'Rangpur FC')!),
        {'mp': 2, 'w': 0, 'd': 1, 'l': 1, 'points': 1, 'gf': 2, 'ga': 4, 'gd': -2, 'winPct': 0});
    expect(stats(rowFor(s, 'Dhaka FC')!),
        {'mp': 1, 'w': 1, 'd': 0, 'l': 0, 'points': 3, 'gf': 2, 'ga': 0, 'gd': 2, 'winPct': 100});
    expect(stats(rowFor(s, 'Bogra FC')!),
        {'mp': 1, 'w': 0, 'd': 1, 'l': 0, 'points': 1, 'gf': 2, 'ga': 2, 'gd': 0, 'winPct': 0});
    expect(s.summary.completedMatches, 2);
    expect(count(f.db, 'SELECT COUNT(*) AS n FROM match_results'), 2,
        reason: 'still one result row per match');
    expect(auditTournament(f.db, f.t).consistent, isTrue);
  });

  test('TC10 processing the same result repeatedly never duplicates statistics', () {
    final f = leagueFixture();
    final org = f.ctx.organizerActor;
    final first = submitResult(f.db, org, f.m1, {'homeGoals': 3, 'awayGoals': 1});
    final before = jsonEncode(rowFor(first.standings, 'Rangpur FC')!.toJson());
    for (var i = 0; i < 5; i++) {
      final again = submitResult(f.db, org, f.m1, {'homeGoals': 3, 'awayGoals': 1});
      expect(again.unchanged, isTrue);
    }
    for (var i = 0; i < 5; i++) {
      recalculateTournament(f.db, f.t);
    }
    final s = getStandings(f.db, f.t);
    expect(jsonEncode(rowFor(s, 'Rangpur FC')!.toJson()), before);
    expect(rowFor(s, 'Rangpur FC')!.mp, 1);
    expect(count(f.db, 'SELECT COUNT(*) AS n FROM tournament_standings WHERE tournament_id = ?', [f.t]), 3);
  });

  test('reverting a result removes its contribution; match returns to scheduled', () {
    final f = leagueFixture();
    final org = f.ctx.organizerActor;
    submitResult(f.db, org, f.m1, {'homeGoals': 3, 'awayGoals': 1});
    final out = revertResult(f.db, org, f.m1);
    expect(out.status, 'scheduled');
    final s = getStandings(f.db, f.t);
    expect(stats(rowFor(s, 'Rangpur FC')!), zero);
    expect(f.db.select('SELECT status FROM matches WHERE id = ?', [f.m1]).first['status'], 'scheduled');
    expect(s.summary.hasCompletedMatches, isFalse);
    rejectsWith(() => revertResult(f.db, org, f.m1), 'INVALID_MATCH'); // nothing left to revert
  });

  test('reverting to cancelled keeps the match out of the table', () {
    final f = leagueFixture();
    final org = f.ctx.organizerActor;
    submitResult(f.db, org, f.m1, {'homeGoals': 1, 'awayGoals': 0});
    revertResult(f.db, org, f.m1, {'status': 'cancelled'});
    expect(rowFor(getStandings(f.db, f.t), 'Rangpur FC')!.mp, 0);
    rejectsWith(() => submitResult(f.db, org, f.m1, {'homeGoals': 1, 'awayGoals': 0}), 'INVALID_MATCH');
    rejectsWith(() => revertResult(f.db, org, f.m2, {'status': 'completed'}), 'VALIDATION_ERROR');
  });

  test('TC7 scheduled and in-progress matches do not affect standings', () {
    final f = leagueFixture();
    final live = addMatch(f.db, f.t, f.dhaka, f.bogra, status: 'in_progress');
    expect(live, greaterThan(0));
    final s = getStandings(f.db, f.t);
    expect(s.summary.completedMatches, 0);
    expect(s.summary.hasCompletedMatches, isFalse);
    expect(s.summary.teamCount, 3, reason: 'teams still listed with zero stats');
    expect(s.tables[0].rows.every((r) => r.mp == 0), isTrue);
  });

  test('TC9 unauthorized users cannot modify results or recalc', () {
    final f = leagueFixture();
    const body = {'homeGoals': 1, 'awayGoals': 0};
    rejectsWith(() => submitResult(f.db, null, f.m1, body), 'UNAUTHENTICATED');
    rejectsWith(() => submitResult(f.db, f.ctx.userActor, f.m1, body), 'FORBIDDEN');
    rejectsWith(() => submitResult(f.db, f.ctx.otherOrganizerActor, f.m1, body), 'FORBIDDEN');
    rejectsWith(() => revertResult(f.db, f.ctx.userActor, f.m1), 'FORBIDDEN');
    expect(count(f.db, 'SELECT COUNT(*) AS n FROM match_results'), 0);
    expect(rowFor(getStandings(f.db, f.t), 'Rangpur FC')!.points, 0);
    // admin may manage any tournament
    expect(submitResult(f.db, f.ctx.adminActor, f.m1, body).unchanged, isFalse);
  });

  test('client-supplied statistics are rejected, never trusted', () {
    final f = leagueFixture();
    final org = f.ctx.organizerActor;
    rejectsWith(() => submitResult(f.db, org, f.m1, {'homeGoals': 1, 'awayGoals': 0, 'points': 99}),
        'VALIDATION_ERROR');
    rejectsWith(() => submitResult(f.db, org, f.m1, null), 'VALIDATION_ERROR');
    expect(count(f.db, 'SELECT COUNT(*) AS n FROM match_results'), 0);
  });

  test('invalid scores are rejected without changing anything', () {
    final f = leagueFixture();
    final bodies = <Map<String, Object?>>[
      {'homeGoals': -1, 'awayGoals': 0},
      {'homeGoals': 1.5, 'awayGoals': 0},
      {'homeGoals': '2', 'awayGoals': 0},
      {'homeGoals': 100, 'awayGoals': 0},
      {'homeGoals': 1},
      {'homeGoals': double.nan, 'awayGoals': 1},
      {'homeGoals': null, 'awayGoals': 1},
    ];
    for (final body in bodies) {
      rejectsWith(() => submitResult(f.db, f.ctx.organizerActor, f.m1, body), 'INVALID_RESULT');
    }
    expect(f.db.select('SELECT status FROM matches WHERE id = ?', [f.m1]).first['status'], 'scheduled');
  });

  test('result for a non-football match or unknown match is rejected', () {
    final f = leagueFixture();
    final org = f.ctx.organizerActor;
    final cricket = addMatch(f.db, f.t, f.dhaka, f.bogra, sport: 'cricket');
    rejectsWith(() => submitResult(f.db, org, cricket, {'homeGoals': 1, 'awayGoals': 0}), 'INVALID_MATCH');
    rejectsWith(() => submitResult(f.db, org, 99999, {'homeGoals': 1, 'awayGoals': 0}), 'MATCH_NOT_FOUND');
  });

  test('result is rejected when a team is not an approved participant', () {
    final f = leagueFixture();
    final pending = addTeam(f.db, f.t, 'Pending FC', status: 'pending');
    final m = addMatch(f.db, f.t, f.rangpur, pending);
    rejectsWith(() => submitResult(f.db, f.ctx.organizerActor, m, {'homeGoals': 1, 'awayGoals': 0}),
        'INVALID_MATCH');
    expect(rowFor(getStandings(f.db, f.t), 'Rangpur FC')!.mp, 0);
  });

  test('failed submission rolls back completely (atomicity)', () {
    final f = leagueFixture();
    // Sabotage: the result and status writes succeed, THEN the standings write fails.
    // Everything already written in the transaction must be rolled back.
    f.db.execute('DROP TABLE tournament_standings');
    expect(() => submitResult(f.db, f.ctx.organizerActor, f.m1, {'homeGoals': 2, 'awayGoals': 0}),
        throwsA(anything));
    expect(count(f.db, 'SELECT COUNT(*) AS n FROM match_results'), 0, reason: 'result row rolled back');
    expect(f.db.select('SELECT status FROM matches WHERE id = ?', [f.m1]).first['status'], 'scheduled',
        reason: 'status rolled back');
  });

  test('unrelated tournaments never leak into each other', () {
    final f = leagueFixture();
    final org = f.ctx.organizerActor;
    final other = addTournament(f.db, name: 'Other Cup', organizerId: f.ctx.organizer.id);
    final x = addTeam(f.db, other, 'X FC');
    final y = addTeam(f.db, other, 'Y FC');
    registerExisting(f.db, other, f.rangpur); // same team plays in both tournaments
    final mo = addMatch(f.db, other, x, f.rangpur);
    submitResult(f.db, org, mo, {'homeGoals': 0, 'awayGoals': 4});
    submitResult(f.db, org, f.m1, {'homeGoals': 1, 'awayGoals': 0});
    expect(y, greaterThan(0));
    final a = getStandings(f.db, f.t);
    final b = getStandings(f.db, other);
    expect(stats(rowFor(a, 'Rangpur FC')!),
        {'mp': 1, 'w': 1, 'd': 0, 'l': 0, 'points': 3, 'gf': 1, 'ga': 0, 'gd': 1, 'winPct': 100});
    expect(stats(rowFor(b, 'Rangpur FC')!),
        {'mp': 1, 'w': 1, 'd': 0, 'l': 0, 'points': 3, 'gf': 4, 'ga': 0, 'gd': 4, 'winPct': 100});
    expect(rowFor(a, 'X FC'), isNull);
  });

  test('TC6 group tournament: independent tables, results land in the right group', () {
    final ctx = setup();
    final t = addTournament(ctx.db, format: 'group', organizerId: ctx.organizer.id);
    final ga = addGroup(ctx.db, t, 'Group A');
    final gb = addGroup(ctx.db, t, 'Group B');
    final a1 = addTeam(ctx.db, t, 'A1', groupId: ga);
    final a2 = addTeam(ctx.db, t, 'A2', groupId: ga);
    final b1 = addTeam(ctx.db, t, 'B1', groupId: gb);
    final b2 = addTeam(ctx.db, t, 'B2', groupId: gb);
    final ma = addMatch(ctx.db, t, a1, a2, groupId: ga);
    final mb = addMatch(ctx.db, t, b1, b2, groupId: gb);
    submitResult(ctx.db, ctx.organizerActor, ma, {'homeGoals': 2, 'awayGoals': 0});
    submitResult(ctx.db, ctx.organizerActor, mb, {'homeGoals': 1, 'awayGoals': 1});

    final all = getStandings(ctx.db, t);
    expect(all.tournament.usesGroups, isTrue);
    expect(all.tables.map((x) => x.groupName).toList(), ['Group A', 'Group B']);
    expect(all.tables[0].rows.map((r) => r.teamName).toList(), ['A1', 'A2']);
    expect(all.tables[1].rows.map((r) => r.teamName).toList()..sort(), ['B1', 'B2']);
    expect(rowFor(all, 'A1')!.points, 3);
    expect(rowFor(all, 'B1')!.points, 1);

    final onlyB = getStandings(ctx.db, t, groupId: gb);
    expect(onlyB.tables.length, 1);
    expect(onlyB.tables[0].rows.any((r) => r.teamName.startsWith('A')), isFalse);
    rejectsWith(() => getStandings(ctx.db, t, groupId: 99999), 'VALIDATION_ERROR');
  });

  test('group filter on a league tournament is rejected (no groups to filter)', () {
    final f = leagueFixture();
    rejectsWith(() => getStandings(f.db, f.t, groupId: 1), 'VALIDATION_ERROR');
    expect(getStandings(f.db, f.t).tournament.usesGroups, isFalse);
  });

  test('database enforces group integrity: cross-tournament group and unregistered teams are rejected', () {
    final ctx = setup();
    final t1 = addTournament(ctx.db, format: 'group');
    final t2 = addTournament(ctx.db, format: 'group', name: 'T2');
    final g1 = addGroup(ctx.db, t1, 'Group A');
    expect(() => addTeam(ctx.db, t2, 'Bad', groupId: g1), throwsSqlite('FOREIGN KEY'));
    final a = addTeam(ctx.db, t1, 'A', groupId: g1);
    ctx.db.execute("INSERT INTO teams (name) VALUES ('Stray')");
    final stray = ctx.db.lastInsertRowId;
    expect(() => addMatch(ctx.db, t1, a, stray, groupId: g1), throwsSqlite('FOREIGN KEY'));
  });

  test('database CHECK constraints reject inconsistent standings rows', () {
    final f = leagueFixture();
    recalculateTournament(f.db, f.t);
    expect(() => f.db.execute('UPDATE tournament_standings SET points = 50 WHERE team_id = ?', [f.rangpur]),
        throwsSqlite('CHECK'));
  });

  test('snapshot invalidation: registering a team or editing matches directly still yields a correct table', () {
    final f = leagueFixture();
    getStandings(f.db, f.t);
    final lateTeam = addTeam(f.db, f.t, 'Late FC'); // registration module writes directly
    expect(rowFor(getStandings(f.db, f.t), 'Late FC'), isNotNull,
        reason: 'new approved team appears without manual recalculation');
    final m = addMatch(f.db, f.t, f.rangpur, lateTeam);
    setFinalResult(f.db, m, 5, 0); // some other module writes a result directly
    final s = getStandings(f.db, f.t);
    expect(rowFor(s, 'Rangpur FC')!.gf, 5);
    f.db.execute("UPDATE teams SET name = 'Renamed FC' WHERE id = ?", [lateTeam]);
    expect(rowFor(getStandings(f.db, f.t), 'Renamed FC'), isNotNull);
  });

  test('audit detects tampered standings and recalculation heals them', () {
    final f = leagueFixture();
    submitResult(f.db, f.ctx.organizerActor, f.m1, {'homeGoals': 3, 'awayGoals': 1});
    f.db.execute('PRAGMA ignore_check_constraints = ON');
    f.db.execute('UPDATE tournament_standings SET points = 40, wins = 9 WHERE team_id = ?', [f.rangpur]);
    f.db.execute('PRAGMA ignore_check_constraints = OFF');
    final report = auditTournament(f.db, f.t);
    expect(report.consistent, isFalse);
    expect(report.differences.any((d) => d['field'] == 'points'), isTrue);
    recalculateTournament(f.db, f.t);
    expect(auditTournament(f.db, f.t).consistent, isTrue);
  });

  test('missing tournament and non-football tournament', () {
    final ctx = setup();
    rejectsWith(() => getStandings(ctx.db, 424242), 'TOURNAMENT_NOT_FOUND');
    final cricket = addTournament(ctx.db, sport: 'cricket');
    rejectsWith(() => getStandings(ctx.db, cricket), 'UNSUPPORTED_SPORT');
  });

  test('empty tournament: no teams -> empty table; teams but no matches -> zero rows', () {
    final ctx = setup();
    final t = addTournament(ctx.db);
    final none = getStandings(ctx.db, t);
    expect(none.summary.hasTeams, isFalse);
    expect(none.tables[0].rows, isEmpty);
    addTeam(ctx.db, t, 'Solo FC');
    final one = getStandings(ctx.db, t);
    expect(one.summary.hasTeams, isTrue);
    expect(one.summary.hasCompletedMatches, isFalse);
  });

  test('performance: 128-team tournament, recalculation + read is fast', () {
    final ctx = setup();
    final t = addTournament(ctx.db, organizerId: ctx.organizer.id);
    final ids = [for (var i = 0; i < 128; i++) addTeam(ctx.db, t, 'Team ${i + 1}')];
    var n = 0;
    ctx.db.execute('BEGIN');
    for (var i = 0; i < ids.length - 1; i++) {
      final m = addMatch(ctx.db, t, ids[i], ids[i + 1]);
      setFinalResult(ctx.db, m, i % 5, (i * 7) % 4);
      n++;
    }
    ctx.db.execute('COMMIT');
    final sw = Stopwatch()..start();
    final s = recalculateTournament(ctx.db, t);
    final recalcMs = sw.elapsedMilliseconds;
    sw.reset();
    getStandings(ctx.db, t);
    final readMs = sw.elapsedMilliseconds;
    expect(s.tables[0].rows.length, 128);
    expect(s.summary.completedMatches, n);
    expect(recalcMs, lessThan(500), reason: 'recalc ${recalcMs}ms');
    expect(readMs, lessThan(100), reason: 'read ${readMs}ms');
  });
}
