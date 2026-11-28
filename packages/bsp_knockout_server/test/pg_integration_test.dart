@Tags(['pg'])
library;

import 'dart:io';

import 'package:bsp_knockout_server/bsp_knockout_server.dart';
import 'package:postgres/postgres.dart';
import 'package:test/test.dart';

/// Real PostgreSQL integration test. Runs only when DATABASE_URL is set and points to a DISPOSABLE database:
/// it drops and recreates the Step 1.3/1.7/1.9 stand-in tables and applies migration 012.
///   DATABASE_URL=postgres://postgres:postgres@localhost:5432/kb_test dart test test/pg_integration_test.dart
Future<void> runSql(Pool<void> pool, String file) async {
  final text = await File(file).readAsString();
  for (final raw in text.split(';')) {
    final stmt = raw.split('\n').where((l) => !l.trimLeft().startsWith('--')).join('\n').trim();
    if (stmt.isEmpty || stmt == 'BEGIN' || stmt == 'COMMIT') continue;
    await pool.execute(stmt);
  }
}

void main() {
  final url = Platform.environment['DATABASE_URL'];
  if (url == null || url.isEmpty) {
    test('PostgreSQL integration (skipped: DATABASE_URL not set)', () {}, skip: 'DATABASE_URL not set');
    return;
  }

  late PgKnockoutRepo repo;
  late KnockoutService svc;
  const org = Actor(id: '10', role: 'organizer');

  setUpAll(() async {
    repo = PgKnockoutRepo.connect(url);
    final pool = repo.pool;
    await pool.execute('DROP TABLE IF EXISTS knockout_conflicts, knockout_progression_log, tournament_teams, tournament_officials, matches, tournaments, teams CASCADE');
    await runSql(pool, 'test/pg_base.sql');
    await runSql(pool, 'db/migrations/012_knockout_progression.sql');
    await pool.execute("INSERT INTO tournaments (id, name, organizer_id) VALUES (1, 'Cup', 10)");
    for (var i = 1; i <= 4; i++) {
      await pool.execute("INSERT INTO teams (id, name) VALUES ($i, 'Team $i')");
      await pool.execute('INSERT INTO tournament_teams (tournament_id, team_id, seed) VALUES (1, $i, $i)');
    }
    await pool.execute('INSERT INTO matches (id, tournament_id, match_number, team_a_id, team_b_id) VALUES (1, 1, 1, 1, 2), (2, 1, 2, 3, 4)');
    svc = KnockoutService(repo: repo);
  });

  tearDownAll(() async => repo.pool.close());

  test('initialize, advance, concurrent reconcile (exactly one log row), champion', () async {
    final r = await svc.initializeBracket(tournamentId: '1', actor: org);
    expect([r.bracketSize, r.created, r.linked], [4, 1, 3]);
    expect((await svc.initializeBracket(tournamentId: '1', actor: org)).linked, 0); // idempotent

    await repo.pool.execute("UPDATE matches SET status = 'completed', result_confirmation_status = 'confirmed', winner_team_id = 1, score_a = 2, score_b = 0, result_version = 1 WHERE id = 1");
    final results = await Future.wait([
      for (var i = 0; i < 4; i++) svc.reconcileMatch(tournamentId: '1', matchId: '1', actor: org),
    ]);
    expect(results.where((x) => x.outcome == 'applied').length, 1);
    expect(results.where((x) => x.outcome == 'unchanged').length, 3);
    final logs = await repo.pool.execute("SELECT count(*) FROM knockout_progression_log WHERE match_id = 1 AND action = 'ADVANCED'");
    expect(logs.first.first, 1);

    final bracket = await svc.getBracket('1');
    expect(bracket.rounds.last.matches.first.teamA!.name, 'Team 1');

    await repo.pool.execute("UPDATE matches SET status = 'completed', result_confirmation_status = 'confirmed', winner_team_id = 4, score_a = 0, score_b = 1, result_version = 1 WHERE id = 2");
    await svc.reconcileMatch(tournamentId: '1', matchId: '2', actor: org);
    final fin = await repo.pool.execute("SELECT id::text AS id FROM matches WHERE round_type = 'FINAL'");
    await repo.pool.execute("UPDATE matches SET status = 'completed', result_confirmation_status = 'confirmed', winner_team_id = 4, score_a = 0, score_b = 1, result_version = 1 WHERE id = ${fin.first.first}");
    final champ = await svc.reconcileMatch(tournamentId: '1', matchId: '${fin.first.first}', actor: org);
    expect(champ.action, 'CHAMPION_DECLARED');
    expect((await svc.getChampion('1')).champion!.name, 'Team 4');
  });

  test('rolls back a failed transaction', () async {
    await expectLater(
      repo.withTransaction<void>((tx) async {
        await tx.setChampion('1', '1');
        throw StateError('boom');
      }),
      throwsStateError,
    );
    expect((await repo.readTournament('1'))!.championTeamId, '4'); // unchanged by the failed transaction
  });
}
