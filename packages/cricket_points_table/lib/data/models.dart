/// Row types that mirror the tables of src/schema.sql.

class Actor {
  final int id;
  final String name;
  final String role; // admin | organizer | user
  const Actor({required this.id, required this.name, required this.role});
}

class UserRecord {
  final int id;
  final String name;
  final String role;
  final String tokenHash;
  const UserRecord(
      {required this.id,
      required this.name,
      required this.role,
      required this.tokenHash});
}

class TeamRecord {
  final int id;
  final String name;
  final String? logoUrl;
  const TeamRecord({required this.id, required this.name, this.logoUrl});
}

class TournamentRecord {
  final int id;
  final String name;
  final String? logoUrl;
  final String? bannerUrl;
  final String status;
  final String sport;
  final String format;
  final int oversPerInnings;
  final int ballsPerOver;
  final int? winPoints;
  final int? lossPoints;
  final int? noResultPoints;
  final int? tiePoints;
  final List<String> tiebreaks;
  final int? qualificationSpots;
  final int? organizerId;

  const TournamentRecord({
    required this.id,
    required this.name,
    this.logoUrl,
    this.bannerUrl,
    this.status = 'upcoming',
    this.sport = 'cricket',
    required this.format,
    required this.oversPerInnings,
    this.ballsPerOver = 6,
    this.winPoints,
    this.lossPoints,
    this.noResultPoints,
    this.tiePoints,
    this.tiebreaks = const [],
    this.qualificationSpots,
    this.organizerId,
  });
}

class GroupRecord {
  final int id;
  final int tournamentId;
  final String name;
  const GroupRecord(
      {required this.id, required this.tournamentId, required this.name});
}

class TournamentTeamRecord {
  final int tournamentId;
  final int teamId;
  final int? groupId;
  const TournamentTeamRecord(
      {required this.tournamentId, required this.teamId, this.groupId});
}

const matchStatuses = {
  'scheduled',
  'upcoming',
  'in_progress',
  'completed',
  'abandoned',
  'no_result',
  'cancelled',
  'postponed',
};

class MatchRecord {
  final int id;
  final int tournamentId;
  final int? groupId;
  final int teamAId;
  final int teamBId;
  final int? oversAllotted;
  final String status;

  const MatchRecord({
    required this.id,
    required this.tournamentId,
    this.groupId,
    required this.teamAId,
    required this.teamBId,
    this.oversAllotted,
    this.status = 'scheduled',
  });

  MatchRecord copyWith({String? status}) => MatchRecord(
        id: id,
        tournamentId: tournamentId,
        groupId: groupId,
        teamAId: teamAId,
        teamBId: teamBId,
        oversAllotted: oversAllotted,
        status: status ?? this.status,
      );
}

class MatchResultRecord {
  final int matchId;
  final String resultType; // completed | abandoned | no_result
  final bool dlsApplied;
  final int? officialWinnerTeamId;
  final String payloadHash;
  final int revision;
  final int? recordedBy;
  final String updatedAt;

  const MatchResultRecord({
    required this.matchId,
    required this.resultType,
    required this.dlsApplied,
    this.officialWinnerTeamId,
    required this.payloadHash,
    required this.revision,
    this.recordedBy,
    required this.updatedAt,
  });
}

class InningsRecord {
  final int matchId;
  final int inningsNo;
  final int battingTeamId;
  final int runs;
  final int wickets;
  final int legalBalls;

  const InningsRecord({
    required this.matchId,
    required this.inningsNo,
    required this.battingTeamId,
    required this.runs,
    required this.wickets,
    required this.legalBalls,
  });

  InningsRecord copyWith({int? legalBalls}) => InningsRecord(
        matchId: matchId,
        inningsNo: inningsNo,
        battingTeamId: battingTeamId,
        runs: runs,
        wickets: wickets,
        legalBalls: legalBalls ?? this.legalBalls,
      );
}

/// Derived read model (table cricket_standings): always rebuilt from official match records.
class StandingRecord {
  final int id;
  final int tournamentId;
  final int? groupId;
  final int teamId;
  final int position;
  final int matchesPlayed;
  final int matchesWon;
  final int matchesLost;
  final int matchesAbandoned;
  final int matchesTied;
  final int totalPoints;
  final int runsScored;
  final int ballsFaced;
  final int runsConceded;
  final int ballsBowled;
  final double netRunRate;
  final List<String> nrrFlags;
  final String updatedAt;

  const StandingRecord({
    required this.id,
    required this.tournamentId,
    this.groupId,
    required this.teamId,
    required this.position,
    required this.matchesPlayed,
    required this.matchesWon,
    required this.matchesLost,
    required this.matchesAbandoned,
    required this.matchesTied,
    required this.totalPoints,
    required this.runsScored,
    required this.ballsFaced,
    required this.runsConceded,
    required this.ballsBowled,
    required this.netRunRate,
    required this.nrrFlags,
    required this.updatedAt,
  });
}
