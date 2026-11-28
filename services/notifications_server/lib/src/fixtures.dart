/// Row-creation helpers used by tests and the dev seed only - never by production code paths.
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';

import 'timeutil.dart';

String hashToken(String t) => sha256.convert(utf8.encode(t)).toString();

String _newToken() {
  final rnd = Random.secure();
  final bytes = List<int>.generate(24, (_) => rnd.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// Returns (userId, plainToken).
(int, String) addUser(Database conn, String name, [String? area, bool admin = false]) {
  final token = _newToken();
  conn.execute('INSERT INTO users(name,area,is_admin,token_hash) VALUES(?,?,?,?)',
      [name, area, admin ? 1 : 0, hashToken(token)]);
  return (conn.lastInsertRowId, token);
}

int addTournament(Database conn, int organizerId,
    {String name = 'Rangpur Champions Cup',
    String sport = 'football',
    String? location = 'Rangpur',
    String? area = 'Rangpur',
    String status = 'draft',
    String? startDate,
    String? registrationDeadline,
    String? logoUrl,
    String timezone = 'Asia/Dhaka'}) {
  conn.execute(
      'INSERT INTO tournaments(organizer_id,name,sport,location,area,status,start_date,registration_deadline,'
      'logo_url,timezone) VALUES(?,?,?,?,?,?,?,?,?,?)',
      [organizerId, name, sport, location, area, status, startDate, registrationDeadline, logoUrl, timezone]);
  return conn.lastInsertRowId;
}

int addTeam(Database conn, String name,
    {int? captainId, List<int> members = const [], int? tournamentId}) {
  conn.execute('INSERT INTO teams(name,captain_id) VALUES(?,?)', [name, captainId]);
  final tid = conn.lastInsertRowId;
  for (final u in {...members, if (captainId != null) captainId}) {
    conn.execute('INSERT OR IGNORE INTO team_members VALUES(?,?)', [tid, u]);
  }
  if (tournamentId != null) {
    conn.execute('INSERT OR IGNORE INTO tournament_teams VALUES(?,?)', [tournamentId, tid]);
  }
  return tid;
}

/// [scheduledAt] may be a String (stored as given, even if invalid), a DateTime, or null.
int addMatch(Database conn, int tournamentId, int? home, int? away, Object? scheduledAt,
    {String? venue = 'Rangpur Stadium', String status = 'scheduled', int? matchNumber}) {
  final sched = scheduledAt is DateTime ? iso(scheduledAt) : scheduledAt as String?;
  conn.execute(
      'INSERT INTO matches(tournament_id,home_team_id,away_team_id,scheduled_at,venue,status,match_number)'
      ' VALUES(?,?,?,?,?,?,?)',
      [tournamentId, home, away, sched, venue, status, matchNumber]);
  return conn.lastInsertRowId;
}
