import 'models.dart';

/// In-memory replacement for the SQLite database of the Node version.
/// `tx` gives the same all-or-nothing behaviour as BEGIN IMMEDIATE / COMMIT / ROLLBACK.
class Db {
  final Map<int, UserRecord> users = {};
  final Map<int, TeamRecord> teams = {};
  final Map<int, TournamentRecord> tournaments = {};
  final Map<int, GroupRecord> groups = {};
  final List<TournamentTeamRecord> tournamentTeams = [];
  final Map<int, MatchRecord> matches = {};
  final Map<int, MatchResultRecord> matchResults = {};
  final List<InningsRecord> innings = [];
  final Map<int, StandingRecord> standings = {};

  final Map<String, int> _seq = {};

  int nextId(String table) {
    final n = (_seq[table] ?? 0) + 1;
    _seq[table] = n;
    return n;
  }

  /// Atomic unit of work: all-or-nothing.
  T tx<T>(T Function() fn) {
    final snap = _Snapshot(this);
    try {
      return fn();
    } catch (_) {
      snap.restore(this);
      rethrow;
    }
  }
}

class _Snapshot {
  final Map<int, UserRecord> users;
  final Map<int, TeamRecord> teams;
  final Map<int, TournamentRecord> tournaments;
  final Map<int, GroupRecord> groups;
  final List<TournamentTeamRecord> tournamentTeams;
  final Map<int, MatchRecord> matches;
  final Map<int, MatchResultRecord> matchResults;
  final List<InningsRecord> innings;
  final Map<int, StandingRecord> standings;
  final Map<String, int> seq;

  // Records are immutable and always replaced (never edited in place),
  // so a shallow copy of each table is a complete snapshot.
  _Snapshot(Db db)
      : users = Map.of(db.users),
        teams = Map.of(db.teams),
        tournaments = Map.of(db.tournaments),
        groups = Map.of(db.groups),
        tournamentTeams = List.of(db.tournamentTeams),
        matches = Map.of(db.matches),
        matchResults = Map.of(db.matchResults),
        innings = List.of(db.innings),
        standings = Map.of(db.standings),
        seq = Map.of(db._seq);

  void restore(Db db) {
    db.users
      ..clear()
      ..addAll(users);
    db.teams
      ..clear()
      ..addAll(teams);
    db.tournaments
      ..clear()
      ..addAll(tournaments);
    db.groups
      ..clear()
      ..addAll(groups);
    db.tournamentTeams
      ..clear()
      ..addAll(tournamentTeams);
    db.matches
      ..clear()
      ..addAll(matches);
    db.matchResults
      ..clear()
      ..addAll(matchResults);
    db.innings
      ..clear()
      ..addAll(innings);
    db.standings
      ..clear()
      ..addAll(standings);
    db._seq
      ..clear()
      ..addAll(seq);
  }
}
