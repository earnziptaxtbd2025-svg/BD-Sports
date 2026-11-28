import 'package:bsp_knockout_core/bsp_knockout_core.dart';

/// The signed-in user performing an action. [role] is `admin`, `organizer`, `official`, `user`, ...
class Actor {
  const Actor({required this.id, required this.role});

  final String id;
  final String role;
}

String? _iso(DateTime? d) => d?.toUtc().toIso8601String();

/// Tournament row (mutable so the in-memory repository can update it inside a transaction).
class TournamentRow {
  TournamentRow({
    required this.id,
    required this.name,
    this.logoUrl,
    this.status = 'ongoing',
    this.tournamentType = knockoutType,
    this.organizerId,
    List<String>? officialIds,
    this.championTeamId,
    this.currentRound,
    this.progressionStatus = ProgressionStatus.notStarted,
  }) : officialIds = officialIds ?? <String>[];

  String id;
  String name;
  String? logoUrl;
  String status;
  String tournamentType;
  String? organizerId;
  List<String> officialIds;
  String? championTeamId;
  int? currentRound;
  String progressionStatus;

  TournamentRow clone() => TournamentRow(
        id: id,
        name: name,
        logoUrl: logoUrl,
        status: status,
        tournamentType: tournamentType,
        organizerId: organizerId,
        officialIds: List<String>.of(officialIds),
        championTeamId: championTeamId,
        currentRound: currentRound,
        progressionStatus: progressionStatus,
      );

  Json toJson() => {
        'id': id,
        'name': name,
        'logoUrl': logoUrl,
        'status': status,
        'tournamentType': tournamentType,
        'organizerId': organizerId,
        'officialIds': List<String>.of(officialIds),
        'championTeamId': championTeamId,
        'currentRound': currentRound,
        'progressionStatus': progressionStatus,
      };
}

/// Match row (mutable for the same reason as [TournamentRow]).
class MatchRow {
  MatchRow({
    required this.id,
    required this.tournamentId,
    this.matchNumber,
    this.teamAId,
    this.teamBId,
    this.status = MatchStatus.upcoming,
    this.scoreA,
    this.scoreB,
    this.decidedBy,
    this.scheduledAt,
    this.venue,
    this.roundType,
    this.roundNumber,
    this.bracketPosition,
    this.nextMatchId,
    this.nextMatchSlot,
    this.loserNextMatchId,
    this.loserNextMatchSlot,
    this.winnerTeamId,
    this.resultStatus = ResultStatus.none,
    this.winnerConfirmedAt,
    this.resultVersion = 0,
    this.advancedTeamId,
    this.loserAdvancedTeamId,
    this.isBye = false,
  });

  String id;
  String tournamentId;
  int? matchNumber;
  String? teamAId;
  String? teamBId;
  String status;
  int? scoreA;
  int? scoreB;
  String? decidedBy;
  DateTime? scheduledAt;
  String? venue;
  String? roundType;
  int? roundNumber;
  int? bracketPosition;
  String? nextMatchId;
  String? nextMatchSlot;
  String? loserNextMatchId;
  String? loserNextMatchSlot;
  String? winnerTeamId;
  String resultStatus;
  DateTime? winnerConfirmedAt;
  int resultVersion;
  String? advancedTeamId;
  String? loserAdvancedTeamId;
  bool isBye;

  /// Team currently sitting in slot `A` or `B`.
  String? teamAt(String slot) => slot == 'A' ? teamAId : teamBId;

  void setTeamAt(String slot, String? teamId) {
    if (slot == 'A') {
      teamAId = teamId;
    } else {
      teamBId = teamId;
    }
  }

  MatchRow clone() => MatchRow(
        id: id,
        tournamentId: tournamentId,
        matchNumber: matchNumber,
        teamAId: teamAId,
        teamBId: teamBId,
        status: status,
        scoreA: scoreA,
        scoreB: scoreB,
        decidedBy: decidedBy,
        scheduledAt: scheduledAt,
        venue: venue,
        roundType: roundType,
        roundNumber: roundNumber,
        bracketPosition: bracketPosition,
        nextMatchId: nextMatchId,
        nextMatchSlot: nextMatchSlot,
        loserNextMatchId: loserNextMatchId,
        loserNextMatchSlot: loserNextMatchSlot,
        winnerTeamId: winnerTeamId,
        resultStatus: resultStatus,
        winnerConfirmedAt: winnerConfirmedAt,
        resultVersion: resultVersion,
        advancedTeamId: advancedTeamId,
        loserAdvancedTeamId: loserAdvancedTeamId,
        isBye: isBye,
      );

  Json toJson() => {
        'id': id,
        'tournamentId': tournamentId,
        'matchNumber': matchNumber,
        'teamAId': teamAId,
        'teamBId': teamBId,
        'status': status,
        'scoreA': scoreA,
        'scoreB': scoreB,
        'decidedBy': decidedBy,
        'scheduledAt': _iso(scheduledAt),
        'venue': venue,
        'roundType': roundType,
        'roundNumber': roundNumber,
        'bracketPosition': bracketPosition,
        'nextMatchId': nextMatchId,
        'nextMatchSlot': nextMatchSlot,
        'loserNextMatchId': loserNextMatchId,
        'loserNextMatchSlot': loserNextMatchSlot,
        'winnerTeamId': winnerTeamId,
        'resultStatus': resultStatus,
        'winnerConfirmedAt': _iso(winnerConfirmedAt),
        'resultVersion': resultVersion,
        'advancedTeamId': advancedTeamId,
        'loserAdvancedTeamId': loserAdvancedTeamId,
        'isBye': isBye,
      };
}

/// New row of the append-only progression log.
class LogInput {
  const LogInput({
    required this.tournamentId,
    required this.matchId,
    required this.resultVersion,
    required this.action,
    this.fromTeamId,
    this.toTeamId,
    this.targetMatchId,
    this.targetSlot,
    this.loserTeamId,
    this.loserTargetMatchId,
    this.actorId,
    this.details,
  });

  final String tournamentId;
  final String matchId;
  final int resultVersion;
  final String action;
  final String? fromTeamId;
  final String? toTeamId;
  final String? targetMatchId;
  final String? targetSlot;
  final String? loserTeamId;
  final String? loserTargetMatchId;
  final String? actorId;

  /// Archived result when an organizer-authorised reset clears a match.
  final Json? details;
}

/// Stored progression log row (in-memory repository).
class LogRow {
  const LogRow({required this.id, required this.createdAt, required this.entry});

  final int id;
  final DateTime createdAt;
  final LogInput entry;

  Json toJson() => {
        'id': id,
        'createdAt': _iso(createdAt),
        'tournamentId': entry.tournamentId,
        'matchId': entry.matchId,
        'resultVersion': entry.resultVersion,
        'action': entry.action,
        'fromTeamId': entry.fromTeamId,
        'toTeamId': entry.toTeamId,
        'targetMatchId': entry.targetMatchId,
        'targetSlot': entry.targetSlot,
        'loserTeamId': entry.loserTeamId,
        'loserTargetMatchId': entry.loserTargetMatchId,
        'actorId': entry.actorId,
        'details': entry.details,
      };
}

/// Read model of one history row (already joined with the match numbers).
class ProgressionLogRow {
  const ProgressionLogRow({
    required this.id,
    required this.action,
    this.createdAt,
    required this.resultVersion,
    required this.matchId,
    this.matchNumber,
    this.roundType,
    this.fromTeamId,
    this.toTeamId,
    this.targetMatchNumber,
    this.targetSlot,
    this.loserTeamId,
    this.loserTargetMatchNumber,
  });

  final int id;
  final String action;
  final DateTime? createdAt;
  final int resultVersion;
  final String matchId;
  final int? matchNumber;
  final String? roundType;
  final String? fromTeamId;
  final String? toTeamId;
  final int? targetMatchNumber;
  final String? targetSlot;
  final String? loserTeamId;
  final int? loserTargetMatchNumber;
}

/// A page of history rows plus the teams they mention.
class HistoryPageRaw {
  const HistoryPageRaw({required this.rows, required this.teams});

  final List<ProgressionLogRow> rows;
  final Map<String, TeamRef> teams;
}

/// Everything needed to build the public bracket read model.
class BracketRaw {
  const BracketRaw({required this.tournament, required this.teams, required this.matches});

  final TournamentRow tournament;
  final Map<String, TeamRef> teams;
  final List<MatchRow> matches;
}

/// Stored conflict row. [lockConflict] fills only id, tournament, source match, affected and status.
class ConflictRow {
  ConflictRow({
    required this.id,
    required this.tournamentId,
    required this.sourceMatchId,
    required this.affected,
    this.status = 'open',
    this.resultVersion = 0,
    this.previousTeamId,
    this.expectedTeamId,
    this.reason = '',
    this.resolution,
    this.resolvedBy,
    this.createdAt,
    this.resolvedAt,
  });

  String id;
  String tournamentId;
  String sourceMatchId;
  List<AffectedMatch> affected;
  String status;
  int resultVersion;
  String? previousTeamId;
  String? expectedTeamId;
  String reason;
  String? resolution;
  String? resolvedBy;
  DateTime? createdAt;
  DateTime? resolvedAt;

  ConflictRow clone() => ConflictRow(
        id: id,
        tournamentId: tournamentId,
        sourceMatchId: sourceMatchId,
        affected: List<AffectedMatch>.of(affected),
        status: status,
        resultVersion: resultVersion,
        previousTeamId: previousTeamId,
        expectedTeamId: expectedTeamId,
        reason: reason,
        resolution: resolution,
        resolvedBy: resolvedBy,
        createdAt: createdAt,
        resolvedAt: resolvedAt,
      );

  ConflictDto toDto() => ConflictDto(
        id: id,
        sourceMatchId: sourceMatchId,
        resultVersion: resultVersion,
        previousTeamId: previousTeamId,
        expectedTeamId: expectedTeamId,
        affected: List<AffectedMatch>.of(affected),
        reason: reason,
        status: status,
        resolution: resolution,
        createdAt: _iso(createdAt),
        resolvedAt: _iso(resolvedAt),
      );

  Json toJson() => toDto().toJson()..['tournamentId'] = tournamentId..['resolvedBy'] = resolvedBy;
}

/// New conflict (or an update of the open conflict of the same source match).
class ConflictInput {
  const ConflictInput({
    required this.tournamentId,
    required this.sourceMatchId,
    required this.resultVersion,
    this.previousTeamId,
    this.expectedTeamId,
    required this.affected,
    required this.reason,
  });

  final String tournamentId;
  final String sourceMatchId;
  final int resultVersion;
  final String? previousTeamId;
  final String? expectedTeamId;
  final List<AffectedMatch> affected;
  final String reason;
}

/// Bracket metadata written by [KnockoutTx.setBracketMeta].
class BracketMeta {
  const BracketMeta({
    required this.roundNumber,
    required this.roundType,
    required this.bracketPosition,
    this.nextMatchId,
    this.nextMatchSlot,
    this.loserNextMatchId,
    this.loserNextMatchSlot,
  });

  final int roundNumber;
  final String roundType;
  final int bracketPosition;
  final String? nextMatchId;
  final String? nextMatchSlot;
  final String? loserNextMatchId;
  final String? loserNextMatchSlot;
}

/// New empty (placeholder) bracket match, or a bye fixture when [teamAId] is set.
class PlaceholderMatch {
  const PlaceholderMatch({
    required this.tournamentId,
    required this.roundNumber,
    required this.roundType,
    required this.bracketPosition,
    required this.matchNumber,
    this.teamAId,
  });

  final String tournamentId;
  final int roundNumber;
  final String roundType;
  final int bracketPosition;
  final int matchNumber;
  final String? teamAId;
}
