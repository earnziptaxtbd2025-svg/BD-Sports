import 'util.dart';

// Public-safe projections. They never expose organizer ids, officials, actors or internal versions.
// Every class can be serialised (server) and parsed back (Flutter client); the JSON keys are identical to the
// original Node.js API.

T? _obj<T>(Object? j, T Function(Json) f) => j == null ? null : f(Map<String, dynamic>.from(j as Map));
List<T> _list<T>(Object? j, T Function(Json) f) =>
    j == null ? <T>[] : (j as List).map((e) => f(Map<String, dynamic>.from(e as Map))).toList();

/// Team reference (id, name, logo).
class TeamRef {
  const TeamRef({required this.id, required this.name, this.logoUrl});

  final String id;
  final String name;
  final String? logoUrl;

  factory TeamRef.fromJson(Json j) => TeamRef(id: j['id'].toString(), name: (j['name'] ?? '').toString(), logoUrl: j['logoUrl'] as String?);

  Json toJson() => {'id': idOut(id), 'name': name, 'logoUrl': logoUrl};
}

/// "Winner/Loser of Match N" - the feeder of a waiting slot.
class SourceRef {
  const SourceRef({required this.matchId, required this.matchNumber, required this.kind});

  final String matchId;
  final int? matchNumber;
  final String kind; // 'winner' | 'loser'

  factory SourceRef.fromJson(Json j) => SourceRef(matchId: j['matchId'].toString(), matchNumber: j['matchNumber'] as int?, kind: j['kind'] as String);

  Json toJson() => {'matchId': idOut(matchId), 'matchNumber': matchNumber, 'kind': kind};
}

/// Next-round reference shown on a match card ("Winner -> Match 17 - Round of 16 (slot A)").
class NextRef {
  const NextRef({required this.matchId, required this.matchNumber, required this.label, required this.slot});

  final String matchId;
  final int? matchNumber;
  final String label;
  final String? slot;

  factory NextRef.fromJson(Json j) =>
      NextRef(matchId: j['matchId'].toString(), matchNumber: j['matchNumber'] as int?, label: (j['label'] ?? '').toString(), slot: j['slot'] as String?);

  Json toJson() => {'matchId': idOut(matchId), 'matchNumber': matchNumber, 'label': label, 'slot': slot};
}

/// A bracket match as shown to the public.
class MatchDto {
  const MatchDto({
    required this.id,
    this.matchNumber,
    this.roundNumber,
    this.roundType,
    this.bracketPosition,
    required this.status,
    required this.isBye,
    this.teamA,
    this.teamB,
    required this.waitingA,
    required this.waitingB,
    this.sourceA,
    this.sourceB,
    this.scoreA,
    this.scoreB,
    this.decidedBy,
    this.winnerTeamId,
    required this.advanced,
    required this.needsAdvance,
    this.scheduledAt,
    this.scheduledDate,
    this.scheduledTime,
    this.venue,
    this.nextMatchId,
    this.nextSlot,
    this.nextMatch,
    this.loserNextMatch,
  });

  final String id;
  final int? matchNumber;
  final int? roundNumber;
  final String? roundType;
  final int? bracketPosition;
  final String status;
  final bool isBye;
  final TeamRef? teamA;
  final TeamRef? teamB;
  final bool waitingA;
  final bool waitingB;
  final SourceRef? sourceA;
  final SourceRef? sourceB;
  final int? scoreA;
  final int? scoreB;
  final String? decidedBy;
  final String? winnerTeamId;
  final bool advanced;
  final bool needsAdvance;
  final String? scheduledAt;
  final String? scheduledDate;
  final String? scheduledTime;
  final String? venue;
  final String? nextMatchId;
  final String? nextSlot;
  final NextRef? nextMatch;
  final NextRef? loserNextMatch;

  factory MatchDto.fromJson(Json j) => MatchDto(
        id: j['id'].toString(),
        matchNumber: j['matchNumber'] as int?,
        roundNumber: j['roundNumber'] as int?,
        roundType: j['roundType'] as String?,
        bracketPosition: j['bracketPosition'] as int?,
        status: (j['status'] ?? 'upcoming').toString(),
        isBye: j['isBye'] == true,
        teamA: _obj(j['teamA'], TeamRef.fromJson),
        teamB: _obj(j['teamB'], TeamRef.fromJson),
        waitingA: j['waitingA'] == true,
        waitingB: j['waitingB'] == true,
        sourceA: _obj(j['sourceA'], SourceRef.fromJson),
        sourceB: _obj(j['sourceB'], SourceRef.fromJson),
        scoreA: j['scoreA'] as int?,
        scoreB: j['scoreB'] as int?,
        decidedBy: j['decidedBy'] as String?,
        winnerTeamId: idIn(j['winnerTeamId']),
        advanced: j['advanced'] == true,
        needsAdvance: j['needsAdvance'] == true,
        scheduledAt: j['scheduledAt'] as String?,
        scheduledDate: j['scheduledDate'] as String?,
        scheduledTime: j['scheduledTime'] as String?,
        venue: j['venue'] as String?,
        nextMatchId: idIn(j['nextMatchId']),
        nextSlot: j['nextSlot'] as String?,
        nextMatch: _obj(j['nextMatch'], NextRef.fromJson),
        loserNextMatch: _obj(j['loserNextMatch'], NextRef.fromJson),
      );

  Json toJson() => {
        'id': idOut(id),
        'matchNumber': matchNumber,
        'roundNumber': roundNumber,
        'roundType': roundType,
        'bracketPosition': bracketPosition,
        'status': status,
        'isBye': isBye,
        'teamA': teamA?.toJson(),
        'teamB': teamB?.toJson(),
        'waitingA': waitingA,
        'waitingB': waitingB,
        'sourceA': sourceA?.toJson(),
        'sourceB': sourceB?.toJson(),
        'scoreA': scoreA,
        'scoreB': scoreB,
        'decidedBy': decidedBy,
        'winnerTeamId': idOut(winnerTeamId),
        'advanced': advanced,
        'needsAdvance': needsAdvance,
        'scheduledAt': scheduledAt,
        'scheduledDate': scheduledDate,
        'scheduledTime': scheduledTime,
        'venue': venue,
        'nextMatchId': idOut(nextMatchId),
        'nextSlot': nextSlot,
        'nextMatch': nextMatch?.toJson(),
        'loserNextMatch': loserNextMatch?.toJson(),
      };
}

/// The optional third-place play-off: a normal match plus the team that finished third.
class ThirdPlaceDto {
  const ThirdPlaceDto({required this.match, this.thirdPlaceTeam});

  final MatchDto match;
  final TeamRef? thirdPlaceTeam;

  factory ThirdPlaceDto.fromJson(Json j) => ThirdPlaceDto(match: MatchDto.fromJson(j), thirdPlaceTeam: _obj(j['thirdPlaceTeam'], TeamRef.fromJson));

  Json toJson() => {...match.toJson(), 'thirdPlaceTeam': thirdPlaceTeam?.toJson()};
}

/// One round (column) of the bracket.
class RoundDto {
  const RoundDto({
    required this.roundNumber,
    required this.roundType,
    required this.label,
    required this.isFinal,
    required this.totalMatches,
    required this.completedMatches,
    required this.byes,
    required this.matches,
  });

  final int roundNumber;
  final String roundType;
  final String label;
  final bool isFinal;
  final int totalMatches;
  final int completedMatches;
  final int byes;
  final List<MatchDto> matches;

  factory RoundDto.fromJson(Json j) => RoundDto(
        roundNumber: j['roundNumber'] as int,
        roundType: j['roundType'] as String,
        label: (j['label'] ?? '').toString(),
        isFinal: j['isFinal'] == true,
        totalMatches: (j['totalMatches'] ?? 0) as int,
        completedMatches: (j['completedMatches'] ?? 0) as int,
        byes: (j['byes'] ?? 0) as int,
        matches: _list(j['matches'], MatchDto.fromJson),
      );

  Json toJson() => {
        'roundNumber': roundNumber,
        'roundType': roundType,
        'label': label,
        'isFinal': isFinal,
        'totalMatches': totalMatches,
        'completedMatches': completedMatches,
        'byes': byes,
        'matches': matches.map((m) => m.toJson()).toList(),
      };
}

/// Tournament header information.
class TournamentDto {
  const TournamentDto({
    required this.id,
    required this.name,
    this.logoUrl,
    required this.status,
    required this.progressionStatus,
    this.currentRound,
    this.currentRoundLabel,
    required this.totalTeams,
    required this.byes,
    required this.hasThirdPlace,
    this.champion,
    required this.championDeclared,
  });

  final String id;
  final String name;
  final String? logoUrl;
  final String status;
  final String progressionStatus;
  final int? currentRound;
  final String? currentRoundLabel;
  final int totalTeams;
  final int byes;
  final bool hasThirdPlace;
  final TeamRef? champion;
  final bool championDeclared;

  factory TournamentDto.fromJson(Json j) => TournamentDto(
        id: j['id'].toString(),
        name: (j['name'] ?? '').toString(),
        logoUrl: j['logoUrl'] as String?,
        status: (j['status'] ?? '').toString(),
        progressionStatus: (j['progressionStatus'] ?? 'not_started').toString(),
        currentRound: j['currentRound'] as int?,
        currentRoundLabel: j['currentRoundLabel'] as String?,
        totalTeams: (j['totalTeams'] ?? 0) as int,
        byes: (j['byes'] ?? 0) as int,
        hasThirdPlace: j['hasThirdPlace'] == true,
        champion: _obj(j['champion'], TeamRef.fromJson),
        championDeclared: j['championDeclared'] == true,
      );

  Json toJson() => {
        'id': idOut(id),
        'name': name,
        'logoUrl': logoUrl,
        'status': status,
        'progressionStatus': progressionStatus,
        'currentRound': currentRound,
        'currentRoundLabel': currentRoundLabel,
        'totalTeams': totalTeams,
        'byes': byes,
        'hasThirdPlace': hasThirdPlace,
        'champion': champion?.toJson(),
        'championDeclared': championDeclared,
      };
}

/// Match counters (byes are not counted as played matches).
class StatsDto {
  const StatsDto({required this.totalMatches, required this.completed, required this.ongoing, required this.upcoming});

  final int totalMatches;
  final int completed;
  final int ongoing;
  final int upcoming;

  factory StatsDto.fromJson(Json j) => StatsDto(
        totalMatches: (j['totalMatches'] ?? 0) as int,
        completed: (j['completed'] ?? 0) as int,
        ongoing: (j['ongoing'] ?? 0) as int,
        upcoming: (j['upcoming'] ?? 0) as int,
      );

  Json toJson() => {'totalMatches': totalMatches, 'completed': completed, 'ongoing': ongoing, 'upcoming': upcoming};
}

/// Bracket state: `empty` (no fixtures), `not_initialized` (fixtures but no bracket links), `ready`.
class BracketDto {
  const BracketDto({required this.state, required this.tournament, required this.stats, required this.rounds, this.thirdPlace});

  final String state;
  final TournamentDto tournament;
  final StatsDto stats;
  final List<RoundDto> rounds;
  final ThirdPlaceDto? thirdPlace;

  factory BracketDto.fromJson(Json j) => BracketDto(
        state: j['state'] as String,
        tournament: TournamentDto.fromJson(Map<String, dynamic>.from(j['tournament'] as Map)),
        stats: StatsDto.fromJson(Map<String, dynamic>.from(j['stats'] as Map)),
        rounds: _list(j['rounds'], RoundDto.fromJson),
        thirdPlace: _obj(j['thirdPlace'], ThirdPlaceDto.fromJson),
      );

  Json toJson() => {
        'state': state,
        'tournament': tournament.toJson(),
        'stats': stats.toJson(),
        'rounds': rounds.map((r) => r.toJson()).toList(),
        'thirdPlace': thirdPlace?.toJson(),
      };
}

/// One round in the progress read model.
class RoundProgressDto {
  const RoundProgressDto({required this.roundNumber, required this.label, required this.totalMatches, required this.completedMatches});

  final int roundNumber;
  final String label;
  final int totalMatches;
  final int completedMatches;

  factory RoundProgressDto.fromJson(Json j) => RoundProgressDto(
        roundNumber: j['roundNumber'] as int,
        label: (j['label'] ?? '').toString(),
        totalMatches: (j['totalMatches'] ?? 0) as int,
        completedMatches: (j['completedMatches'] ?? 0) as int,
      );

  Json toJson() => {'roundNumber': roundNumber, 'label': label, 'totalMatches': totalMatches, 'completedMatches': completedMatches};
}

/// `GET /progress`.
class ProgressDto {
  const ProgressDto({
    required this.state,
    required this.progressionStatus,
    this.currentRound,
    this.currentRoundLabel,
    required this.totalTeams,
    required this.byes,
    required this.stats,
    required this.rounds,
  });

  final String state;
  final String progressionStatus;
  final int? currentRound;
  final String? currentRoundLabel;
  final int totalTeams;
  final int byes;
  final StatsDto stats;
  final List<RoundProgressDto> rounds;

  factory ProgressDto.fromJson(Json j) => ProgressDto(
        state: j['state'] as String,
        progressionStatus: (j['progressionStatus'] ?? 'not_started').toString(),
        currentRound: j['currentRound'] as int?,
        currentRoundLabel: j['currentRoundLabel'] as String?,
        totalTeams: (j['totalTeams'] ?? 0) as int,
        byes: (j['byes'] ?? 0) as int,
        stats: StatsDto.fromJson(Map<String, dynamic>.from(j['stats'] as Map)),
        rounds: _list(j['rounds'], RoundProgressDto.fromJson),
      );

  Json toJson() => {
        'state': state,
        'progressionStatus': progressionStatus,
        'currentRound': currentRound,
        'currentRoundLabel': currentRoundLabel,
        'totalTeams': totalTeams,
        'byes': byes,
        'stats': stats.toJson(),
        'rounds': rounds.map((r) => r.toJson()).toList(),
      };
}

/// Summary of the Final inside [ChampionDto].
class FinalSummaryDto {
  const FinalSummaryDto({required this.id, this.scoreA, this.scoreB, this.teamA, this.teamB, this.decidedBy});

  final String id;
  final int? scoreA;
  final int? scoreB;
  final TeamRef? teamA;
  final TeamRef? teamB;
  final String? decidedBy;

  factory FinalSummaryDto.fromJson(Json j) => FinalSummaryDto(
        id: j['id'].toString(),
        scoreA: j['scoreA'] as int?,
        scoreB: j['scoreB'] as int?,
        teamA: _obj(j['teamA'], TeamRef.fromJson),
        teamB: _obj(j['teamB'], TeamRef.fromJson),
        decidedBy: j['decidedBy'] as String?,
      );

  Json toJson() => {
        'id': idOut(id),
        'scoreA': scoreA,
        'scoreB': scoreB,
        'teamA': teamA?.toJson(),
        'teamB': teamB?.toJson(),
        'decidedBy': decidedBy,
      };
}

/// `GET /champion`.
class ChampionDto {
  const ChampionDto({required this.declared, this.champion, this.thirdPlace, this.finalMatch});

  final bool declared;
  final TeamRef? champion;
  final TeamRef? thirdPlace;
  final FinalSummaryDto? finalMatch;

  factory ChampionDto.fromJson(Json j) => ChampionDto(
        declared: j['declared'] == true,
        champion: _obj(j['champion'], TeamRef.fromJson),
        thirdPlace: _obj(j['thirdPlace'], TeamRef.fromJson),
        finalMatch: _obj(j['final'], FinalSummaryDto.fromJson),
      );

  Json toJson() => {'declared': declared, 'champion': champion?.toJson(), 'thirdPlace': thirdPlace?.toJson(), 'final': finalMatch?.toJson()};
}

/// A public-safe progression history entry (no actor identity).
class HistoryEntryDto {
  const HistoryEntryDto({
    required this.id,
    required this.action,
    this.createdAt,
    required this.matchId,
    this.matchNumber,
    this.roundType,
    required this.roundLabel,
    this.fromTeam,
    this.toTeam,
    this.loserTeam,
    this.targetMatchNumber,
    this.targetSlot,
    this.loserTargetMatchNumber,
  });

  final int id;
  final String action;
  final String? createdAt;
  final String matchId;
  final int? matchNumber;
  final String? roundType;
  final String roundLabel;
  final TeamRef? fromTeam;
  final TeamRef? toTeam;
  final TeamRef? loserTeam;
  final int? targetMatchNumber;
  final String? targetSlot;
  final int? loserTargetMatchNumber;

  factory HistoryEntryDto.fromJson(Json j) => HistoryEntryDto(
        id: j['id'] as int,
        action: j['action'] as String,
        createdAt: j['createdAt'] as String?,
        matchId: j['matchId'].toString(),
        matchNumber: j['matchNumber'] as int?,
        roundType: j['roundType'] as String?,
        roundLabel: (j['roundLabel'] ?? '').toString(),
        fromTeam: _obj(j['fromTeam'], TeamRef.fromJson),
        toTeam: _obj(j['toTeam'], TeamRef.fromJson),
        loserTeam: _obj(j['loserTeam'], TeamRef.fromJson),
        targetMatchNumber: j['targetMatchNumber'] as int?,
        targetSlot: j['targetSlot'] as String?,
        loserTargetMatchNumber: j['loserTargetMatchNumber'] as int?,
      );

  Json toJson() => {
        'id': id,
        'action': action,
        'createdAt': createdAt,
        'matchId': idOut(matchId),
        'matchNumber': matchNumber,
        'roundType': roundType,
        'roundLabel': roundLabel,
        'fromTeam': fromTeam?.toJson(),
        'toTeam': toTeam?.toJson(),
        'loserTeam': loserTeam?.toJson(),
        'targetMatchNumber': targetMatchNumber,
        'targetSlot': targetSlot,
        'loserTargetMatchNumber': loserTargetMatchNumber,
      };
}

/// One page of history, newest first. [nextBefore] is the cursor for the next (older) page.
class HistoryPageDto {
  const HistoryPageDto({required this.entries, this.nextBefore, this.failed = false});

  final List<HistoryEntryDto> entries;
  final int? nextBefore;

  /// Client-side only: the history could not be loaded.
  final bool failed;

  factory HistoryPageDto.fromJson(Json j) => HistoryPageDto(entries: _list(j['entries'], HistoryEntryDto.fromJson), nextBefore: j['nextBefore'] as int?);

  Json toJson() => {'entries': entries.map((e) => e.toJson()).toList(), 'nextBefore': nextBefore};
}

/// A match affected by a blocked correction.
class AffectedMatch {
  const AffectedMatch({
    required this.matchId,
    this.matchNumber,
    this.roundType,
    this.bracketPosition,
    required this.status,
    this.teamAId,
    this.teamBId,
    required this.direct,
  });

  final String matchId;
  final int? matchNumber;
  final String? roundType;
  final int? bracketPosition;
  final String status;
  final String? teamAId;
  final String? teamBId;

  /// `true` for the match that holds the team directly, `false` for later matches the team also reached.
  final bool direct;

  factory AffectedMatch.fromJson(Json j) => AffectedMatch(
        matchId: j['matchId'].toString(),
        matchNumber: j['matchNumber'] as int?,
        roundType: j['roundType'] as String?,
        bracketPosition: j['bracketPosition'] as int?,
        status: (j['status'] ?? '').toString(),
        teamAId: idIn(j['teamAId']),
        teamBId: idIn(j['teamBId']),
        direct: j['direct'] == true,
      );

  Json toJson() => {
        'matchId': idOut(matchId),
        'matchNumber': matchNumber,
        'roundType': roundType,
        'bracketPosition': bracketPosition,
        'status': status,
        'teamAId': idOut(teamAId),
        'teamBId': idOut(teamBId),
        'direct': direct,
      };
}

/// A correction that could not be applied automatically (organizer/admin only).
class ConflictDto {
  const ConflictDto({
    required this.id,
    required this.sourceMatchId,
    this.resultVersion = 0,
    this.previousTeamId,
    this.expectedTeamId,
    required this.affected,
    required this.reason,
    required this.status,
    this.resolution,
    this.createdAt,
    this.resolvedAt,
  });

  final String id;
  final String sourceMatchId;
  final int resultVersion;
  final String? previousTeamId;
  final String? expectedTeamId;
  final List<AffectedMatch> affected;
  final String reason;
  final String status; // 'open' | 'resolved'
  final String? resolution; // auto | retry | reset_downstream
  final String? createdAt;
  final String? resolvedAt;

  bool get isOpen => status == 'open';

  factory ConflictDto.fromJson(Json j) => ConflictDto(
        id: j['id'].toString(),
        sourceMatchId: j['sourceMatchId'].toString(),
        resultVersion: (j['resultVersion'] ?? 0) as int,
        previousTeamId: idIn(j['previousTeamId']),
        expectedTeamId: idIn(j['expectedTeamId']),
        affected: _list(j['affected'], AffectedMatch.fromJson),
        reason: (j['reason'] ?? '').toString(),
        status: (j['status'] ?? 'open').toString(),
        resolution: j['resolution'] as String?,
        createdAt: j['createdAt'] as String?,
        resolvedAt: j['resolvedAt'] as String?,
      );

  Json toJson() => {
        'id': idOut(id),
        'sourceMatchId': idOut(sourceMatchId),
        'resultVersion': resultVersion,
        'previousTeamId': idOut(previousTeamId),
        'expectedTeamId': idOut(expectedTeamId),
        'affected': affected.map((a) => a.toJson()).toList(),
        'reason': reason,
        'status': status,
        'resolution': resolution,
        'createdAt': createdAt,
        'resolvedAt': resolvedAt,
      };
}
