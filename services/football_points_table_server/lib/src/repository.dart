/// All SQL for Step 1.10 lives here. Statements are parameterised; no string-built SQL.
/// When integrating with an existing schema, this is the only file whose queries need re-mapping.
library;

import 'package:sqlite3/sqlite3.dart';

import 'engine.dart';

/// A stored standings row together with the group it belongs to.
typedef StoredStanding = ({int? groupId, StandingRow row});

Map<String, Object?>? _first(ResultSet rows) =>
    rows.isEmpty ? null : Map<String, Object?>.from(rows.first);

Map<String, Object?>? getTournament(Database db, int id) =>
    _first(db.select('SELECT * FROM tournaments WHERE id = ?', [id]));

List<GroupInfo> getGroups(Database db, int tournamentId) => [
      for (final r in db.select(
          'SELECT id, name FROM tournament_groups WHERE tournament_id = ? ORDER BY name COLLATE NOCASE, id',
          [tournamentId]))
        GroupInfo(r['id'] as int, r['name'] as String),
    ];

/// All registrations (any status) joined with team info; the engine filters to approved.
List<EngineTeam> getRegisteredTeams(Database db, int tournamentId) => [
      for (final r in db.select(
          '''SELECT t.id AS teamId, t.name AS name, t.logo_url AS logoUrl,
                    tt.group_id AS groupId, tt.status AS status
               FROM tournament_teams tt
               JOIN teams t ON t.id = tt.team_id
              WHERE tt.tournament_id = ?''',
          [tournamentId]))
        EngineTeam(
          teamId: r['teamId'] as int,
          name: r['name'] as String,
          logoUrl: r['logoUrl'] as String?,
          groupId: r['groupId'] as int?,
          status: r['status'] as String,
        ),
    ];

List<EngineMatch> getMatchesWithResults(Database db, int tournamentId) => [
      for (final r in db.select(
          '''SELECT m.id AS id, m.sport AS sport, m.status AS status, m.group_id AS groupId,
                    m.home_team_id AS homeTeamId, m.away_team_id AS awayTeamId,
                    r.home_goals AS homeGoals, r.away_goals AS awayGoals, r.is_final AS isFinal
               FROM matches m
               LEFT JOIN match_results r ON r.match_id = m.id
              WHERE m.tournament_id = ?
              ORDER BY m.id''',
          [tournamentId]))
        EngineMatch(
          id: r['id'] as int,
          sport: r['sport'] as String,
          status: r['status'] as String,
          groupId: r['groupId'] as int?,
          homeTeamId: r['homeTeamId'] as int,
          awayTeamId: r['awayTeamId'] as int,
          homeGoals: r['homeGoals'],
          awayGoals: r['awayGoals'],
          isFinal: r['isFinal'],
        ),
    ];

Map<String, Object?>? getMatch(Database db, int id) =>
    _first(db.select('SELECT * FROM matches WHERE id = ?', [id]));

Map<String, Object?>? getResult(Database db, int matchId) =>
    _first(db.select('SELECT * FROM match_results WHERE match_id = ?', [matchId]));

Map<String, Object?>? getRegistration(Database db, int tournamentId, int teamId) =>
    _first(db.select(
        'SELECT team_id, group_id, status FROM tournament_teams WHERE tournament_id = ? AND team_id = ?',
        [tournamentId, teamId]));

void upsertResult(
  Database db, {
  required int matchId,
  required int homeGoals,
  required int awayGoals,
  required int recordedBy,
  required String now,
}) {
  db.execute(
    '''INSERT INTO match_results (match_id, home_goals, away_goals, is_final, recorded_by, updated_at)
       VALUES (?, ?, ?, 1, ?, ?)
       ON CONFLICT(match_id) DO UPDATE SET
         home_goals = excluded.home_goals, away_goals = excluded.away_goals,
         is_final = 1, recorded_by = excluded.recorded_by, updated_at = excluded.updated_at''',
    [matchId, homeGoals, awayGoals, recordedBy, now],
  );
}

void deleteResult(Database db, int matchId) =>
    db.execute('DELETE FROM match_results WHERE match_id = ?', [matchId]);

void setMatchStatus(Database db, int matchId, String status) =>
    db.execute('UPDATE matches SET status = ? WHERE id = ?', [status, matchId]);

void replaceStandings(
  Database db,
  int tournamentId,
  List<StandingsTable> tables, {
  required String now,
  required int engineVersion,
  required int countedMatches,
}) {
  db.execute('DELETE FROM tournament_standings WHERE tournament_id = ?', [tournamentId]);
  for (final table in tables) {
    for (final r in table.rows) {
      db.execute(
        '''INSERT INTO tournament_standings
             (tournament_id, group_id, team_id, position, is_tied, matches_played, wins, draws, losses,
              points, goals_for, goals_against, goal_difference, win_percentage, updated_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
        [
          tournamentId, table.groupId, r.teamId, r.position, r.tied ? 1 : 0,
          r.mp, r.w, r.d, r.l, r.points, r.gf, r.ga, r.gd, r.winPct, now,
        ],
      );
    }
  }
  db.execute(
    '''INSERT INTO standings_snapshots (tournament_id, computed_at, engine_version, counted_matches)
       VALUES (?, ?, ?, ?)
       ON CONFLICT(tournament_id) DO UPDATE SET
         computed_at = excluded.computed_at, engine_version = excluded.engine_version,
         counted_matches = excluded.counted_matches''',
    [tournamentId, now, engineVersion, countedMatches],
  );
}

Map<String, Object?>? getSnapshot(Database db, int tournamentId) => _first(
    db.select('SELECT * FROM standings_snapshots WHERE tournament_id = ?', [tournamentId]));

List<StoredStanding> readStandingRows(Database db, int tournamentId) => [
      for (final r in db.select(
          '''SELECT s.group_id AS groupId, s.team_id AS teamId, t.name AS teamName, t.logo_url AS logoUrl,
                    s.position, s.is_tied AS tied, s.matches_played AS mp, s.wins AS w, s.draws AS d,
                    s.losses AS l, s.points, s.goals_for AS gf, s.goals_against AS ga,
                    s.goal_difference AS gd, s.win_percentage AS winPct
               FROM tournament_standings s
               JOIN teams t ON t.id = s.team_id
              WHERE s.tournament_id = ?
              ORDER BY s.group_id, s.position, t.name COLLATE NOCASE, t.id''',
          [tournamentId]))
        (
          groupId: r['groupId'] as int?,
          row: StandingRow(
            position: r['position'] as int,
            tied: r['tied'] == 1,
            teamId: r['teamId'] as int,
            teamName: r['teamName'] as String,
            logoUrl: r['logoUrl'] as String?,
            mp: r['mp'] as int,
            w: r['w'] as int,
            d: r['d'] as int,
            l: r['l'] as int,
            points: r['points'] as int,
            gf: r['gf'] as int,
            ga: r['ga'] as int,
            gd: r['gd'] as int,
            winPct: (r['winPct'] as num).toDouble(),
          ),
        ),
    ];
