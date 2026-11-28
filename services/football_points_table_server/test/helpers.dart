import 'package:bd_sports_platform/bd_sports_platform.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

class Ctx {
  Ctx(this.db, this.admin, this.organizer, this.otherOrganizer, this.user);

  final Database db;
  final NewUser admin;
  final NewUser organizer;
  final NewUser otherOrganizer;
  final NewUser user;

  Actor actor(NewUser u) => Actor(id: u.id, name: u.name, role: u.role);
  Actor get adminActor => actor(admin);
  Actor get organizerActor => actor(organizer);
  Actor get otherOrganizerActor => actor(otherOrganizer);
  Actor get userActor => actor(user);
}

/// Fresh in-memory database with an admin, an organizer, a second organizer and an ordinary user.
Ctx setup() {
  final db = openDatabase(':memory:');
  return Ctx(
    db,
    createUser(db, name: 'Admin', role: 'admin'),
    createUser(db, name: 'Organizer', role: 'organizer'),
    createUser(db, name: 'Other Organizer', role: 'organizer'),
    createUser(db, name: 'Fan', role: 'user'),
  );
}

int addTournament(
  Database db, {
  String name = 'Test Cup',
  String format = 'league',
  String sport = 'football',
  String status = 'ongoing',
  int? organizerId,
}) {
  db.execute(
      'INSERT INTO tournaments (name, sport, format, status, organizer_id) VALUES (?, ?, ?, ?, ?)',
      [name, sport, format, status, organizerId]);
  return db.lastInsertRowId;
}

int addGroup(Database db, int tournamentId, String name) {
  db.execute('INSERT INTO tournament_groups (tournament_id, name) VALUES (?, ?)',
      [tournamentId, name]);
  return db.lastInsertRowId;
}

/// Creates a team and registers it. Returns the team id.
int addTeam(Database db, int tournamentId, String name,
    {int? groupId, String status = 'approved'}) {
  db.execute('INSERT INTO teams (name) VALUES (?)', [name]);
  final teamId = db.lastInsertRowId;
  db.execute(
      'INSERT INTO tournament_teams (tournament_id, team_id, group_id, status) VALUES (?, ?, ?, ?)',
      [tournamentId, teamId, groupId, status]);
  return teamId;
}

void registerExisting(Database db, int tournamentId, int teamId,
    {int? groupId, String status = 'approved'}) {
  db.execute(
      'INSERT INTO tournament_teams (tournament_id, team_id, group_id, status) VALUES (?, ?, ?, ?)',
      [tournamentId, teamId, groupId, status]);
}

int addMatch(Database db, int tournamentId, int homeTeamId, int awayTeamId,
    {int? groupId, String status = 'scheduled', String sport = 'football'}) {
  db.execute(
      'INSERT INTO matches (tournament_id, group_id, sport, home_team_id, away_team_id, status) VALUES (?, ?, ?, ?, ?, ?)',
      [tournamentId, groupId, sport, homeTeamId, awayTeamId, status]);
  return db.lastInsertRowId;
}

/// Direct DB write of a final result (bypasses the service) — used to build fixtures.
void setFinalResult(Database db, int matchId, int homeGoals, int awayGoals) {
  db.execute(
      "INSERT INTO match_results (match_id, home_goals, away_goals, is_final, updated_at) VALUES (?, ?, ?, 1, '2026-01-01T00:00:00Z')",
      [matchId, homeGoals, awayGoals]);
  db.execute("UPDATE matches SET status = 'completed' WHERE id = ?", [matchId]);
}

/// Find a team's row by name across all tables of a payload.
StandingRow? rowFor(StandingsPayload payload, String teamName) {
  for (final t in payload.tables) {
    for (final r in t.rows) {
      if (r.teamName == teamName) return r;
    }
  }
  return null;
}

Map<String, Object?> stats(StandingRow r) => {
      'mp': r.mp, 'w': r.w, 'd': r.d, 'l': r.l,
      'points': r.points, 'gf': r.gf, 'ga': r.ga, 'gd': r.gd, 'winPct': r.winPct,
    };

/// `SELECT COUNT(*) AS n ...` helper.
int count(Database db, String sql, [List<Object?> params = const []]) =>
    db.select(sql, params).first['n'] as int;

/// Expects [fn] to throw an [AppError] with the given [code].
void rejectsWith(void Function() fn, String code) {
  expect(fn, throwsA(isA<AppError>().having((e) => e.code, 'code', code)),
      reason: 'expected $code');
}
