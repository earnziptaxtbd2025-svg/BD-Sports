/// Football points table (Step 1.10): plain data, no Flutter and no database.
library;

/// The tournament formats that have a points table.
enum StandingsFormat {
  /// One common table.
  league,

  /// One table for each group.
  group,

  /// Group tables first, then knockout (only the group tables are shown here).
  groupKnockout;

  bool get isGrouped => this != StandingsFormat.league;
}

/// Why a match was not counted. The table is never changed by these matches.
enum SkipReason {
  duplicateMatch,
  notFootball,
  notCompleted,
  noFinalResult,
  invalidScore,
  sameTeam,
  teamNotInTournament,
  notAGroupMatch,
  groupMismatch;

  /// A match that is simply not played yet is normal, not a problem to report.
  bool get isProblem => this != SkipReason.notCompleted;
}

class StandingsGroup {
  const StandingsGroup({required this.id, required this.name});

  final String id;
  final String name;
}

class StandingsTeam {
  const StandingsTeam({
    required this.teamId,
    required this.name,
    this.logoUrl,
    this.groupId,
    this.isApproved = true,
  });

  final String teamId;
  final String name;
  final String? logoUrl;
  final String? groupId;

  /// Only approved teams are ranked.
  final bool isApproved;
}

class StandingsMatch {
  const StandingsMatch({
    required this.id,
    required this.homeTeamId,
    required this.awayTeamId,
    this.homeGoals,
    this.awayGoals,
    this.groupId,
    this.isFootball = true,
    this.isCompleted = false,
    this.hasFinalResult = false,
  });

  final String id;

  /// Null while the team is not known yet (a placeholder in a bracket).
  final String? homeTeamId;
  final String? awayTeamId;
  final int? homeGoals;
  final int? awayGoals;
  final String? groupId;
  final bool isFootball;
  final bool isCompleted;

  /// True only when a final result has been saved for the match.
  final bool hasFinalResult;
}

class StandingRow {
  const StandingRow({
    required this.position,
    required this.tied,
    required this.teamId,
    required this.teamName,
    required this.logoUrl,
    required this.mp,
    required this.w,
    required this.d,
    required this.l,
    required this.points,
    required this.gf,
    required this.ga,
    required this.gd,
    required this.winPct,
  });

  /// 1, 2, 2, 4: teams equal on points, goal difference and goals scored share a position.
  final int position;
  final bool tied;
  final String teamId;
  final String teamName;
  final String? logoUrl;
  final int mp;
  final int w;
  final int d;
  final int l;
  final int points;
  final int gf;
  final int ga;
  final int gd;

  /// W / MP x 100 with one decimal place; 0 when no match has been played.
  final double winPct;
}

class StandingsTable {
  const StandingsTable({
    required this.groupId,
    required this.groupName,
    required this.rows,
  });

  /// Null for a league table or for teams that have no group.
  final String? groupId;
  final String? groupName;
  final List<StandingRow> rows;

  bool get hasTies => rows.any((row) => row.tied);
}

class SkippedMatch {
  const SkippedMatch({required this.matchId, required this.reason});

  final String matchId;
  final SkipReason reason;
}

class StandingsResult {
  const StandingsResult({
    required this.tables,
    required this.skipped,
    required this.countedMatches,
  });

  final List<StandingsTable> tables;
  final List<SkippedMatch> skipped;
  final int countedMatches;

  /// Completed matches that could not be counted (a missing score or team, for example).
  int get problemCount => skipped.where((s) => s.reason.isProblem).length;

  bool get hasTies => tables.any((table) => table.hasTies);

  bool get hasTeams => tables.any((table) => table.rows.isNotEmpty);
}
