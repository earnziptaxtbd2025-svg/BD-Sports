import 'package:bsp_knockout_core/bsp_knockout_core.dart';

import 'models.dart';

/// Asia/Dhaka is UTC+6 and has no DST.
const Duration _dhakaOffset = Duration(hours: 6);

String _two(int n) => n.toString().padLeft(2, '0');

/// Date (`yyyy-MM-dd`) and time (`HH:mm`) of [d] in Asia/Dhaka, or `(null, null)`.
({String? date, String? time}) dhaka(DateTime? d) {
  if (d == null) return (date: null, time: null);
  final x = d.toUtc().add(_dhakaOffset);
  return (date: '${x.year.toString().padLeft(4, '0')}-${_two(x.month)}-${_two(x.day)}', time: '${_two(x.hour)}:${_two(x.minute)}');
}

TeamRef? Function(String?) _teamLookup(Map<String, TeamRef> teams) => (String? id) {
      if (id == null) return null;
      final x = teams[id];
      return x != null ? TeamRef(id: x.id, name: x.name, logoUrl: x.logoUrl) : TeamRef(id: id, name: 'Unknown team');
    };

String _labelOf(String? roundType) => roundLabels[roundType] ?? (roundType ?? '');

/// Public-safe projection. Never exposes organizer ids, officials, actors or internal versions.
BracketDto buildBracketDto(BracketRaw raw) {
  final t = raw.tournament;
  final matches = raw.matches;
  final teamOf = _teamLookup(raw.teams);
  final knock = matches.where((m) => m.roundNumber != null).toList();
  final state = matches.isEmpty ? 'empty' : (knock.isEmpty ? 'not_initialized' : 'ready');
  final byId = <String, MatchRow>{for (final m in knock) m.id: m};

  final feeders = <String, Map<String, SourceRef?>>{};
  void addFeeder(String targetId, String? slot, String kind, MatchRow m) {
    if (slot != 'A' && slot != 'B') return;
    final f = feeders.putIfAbsent(targetId, () => <String, SourceRef?>{'A': null, 'B': null});
    f[slot!] = SourceRef(matchId: m.id, matchNumber: m.matchNumber, kind: kind);
  }

  for (final m in knock) {
    if (m.nextMatchId != null) addFeeder(m.nextMatchId!, m.nextMatchSlot, 'winner', m);
    if (m.loserNextMatchId != null) addFeeder(m.loserNextMatchId!, m.loserNextMatchSlot, 'loser', m);
  }

  NextRef? ref(String? id, String? slot) {
    final n = id != null ? byId[id] : null;
    return n == null ? null : NextRef(matchId: n.id, matchNumber: n.matchNumber, label: _labelOf(n.roundType), slot: slot);
  }

  bool isConfirmed(MatchRow m) => m.status == MatchStatus.completed && m.resultStatus == ResultStatus.confirmed;

  MatchDto toMatch(MatchRow m) {
    final confirmed = isConfirmed(m);
    final unplayed = m.status == MatchStatus.upcoming || m.status == MatchStatus.scheduled;
    final when = dhaka(m.scheduledAt);
    final src = feeders[m.id] ?? const <String, SourceRef?>{};
    final srcA = src['A'];
    final srcB = src['B'];
    return MatchDto(
      id: m.id,
      matchNumber: m.matchNumber,
      roundNumber: m.roundNumber,
      roundType: m.roundType,
      bracketPosition: m.bracketPosition,
      status: m.status,
      isBye: m.isBye,
      teamA: teamOf(m.teamAId),
      teamB: teamOf(m.teamBId),
      waitingA: m.teamAId == null && srcA != null,
      waitingB: m.teamBId == null && srcB != null && !m.isBye,
      sourceA: srcA,
      sourceB: srcB,
      scoreA: unplayed ? null : m.scoreA,
      scoreB: unplayed ? null : m.scoreB,
      decidedBy: confirmed ? m.decidedBy : null,
      winnerTeamId: confirmed ? m.winnerTeamId : null,
      advanced: m.advancedTeamId != null,
      needsAdvance: confirmed && m.winnerTeamId != null && !eq(m.advancedTeamId, m.winnerTeamId),
      scheduledAt: m.scheduledAt?.toUtc().toIso8601String(),
      scheduledDate: when.date,
      scheduledTime: when.time,
      venue: m.venue,
      nextMatchId: m.nextMatchId,
      nextSlot: m.nextMatchSlot,
      nextMatch: ref(m.nextMatchId, m.nextMatchSlot),
      loserNextMatch: ref(m.loserNextMatchId, m.loserNextMatchSlot),
    );
  }

  final main = knock.where((m) => m.roundType != 'THIRD_PLACE').toList();
  final byRound = <int, List<MatchRow>>{};
  for (final m in main) {
    byRound.putIfAbsent(m.roundNumber!, () => <MatchRow>[]).add(m);
  }
  final roundNumbers = byRound.keys.toList()..sort();
  final rounds = <RoundDto>[];
  for (final roundNumber in roundNumbers) {
    final list = byRound[roundNumber]!..sort((a, b) => (a.bracketPosition ?? 0).compareTo(b.bracketPosition ?? 0));
    final roundType = list.first.roundType ?? '';
    final played = list.where((m) => !m.isBye).toList();
    rounds.add(RoundDto(
      roundNumber: roundNumber,
      roundType: roundType,
      label: _labelOf(roundType),
      isFinal: roundType == 'FINAL',
      totalMatches: played.length,
      completedMatches: played.where((m) => m.status == MatchStatus.completed).length,
      byes: list.length - played.length,
      matches: list.map(toMatch).toList(),
    ));
  }

  MatchRow? tp;
  for (final m in knock) {
    if (m.roundType == 'THIRD_PLACE') {
      tp = m;
      break;
    }
  }
  final tpDto = tp == null ? null : ThirdPlaceDto(match: toMatch(tp), thirdPlaceTeam: isConfirmed(tp) ? teamOf(tp.advancedTeamId) : null);

  final counted = knock.where((m) => !m.isBye).toList();
  int count(bool Function(MatchRow) fn) => counted.where(fn).length;
  final first = main.where((m) => m.roundNumber == 1).toList();
  final champion = teamOf(t.championTeamId);
  RoundDto? current;
  for (final r in rounds) {
    if (r.roundNumber == t.currentRound) {
      current = r;
      break;
    }
  }
  var totalTeams = 0;
  for (final m in first) {
    if (m.teamAId != null) totalTeams++;
    if (m.teamBId != null) totalTeams++;
  }

  return BracketDto(
    state: state,
    tournament: TournamentDto(
      id: t.id,
      name: t.name,
      logoUrl: t.logoUrl,
      status: t.status,
      progressionStatus: t.progressionStatus,
      currentRound: t.currentRound,
      currentRoundLabel: current?.label,
      totalTeams: totalTeams,
      byes: first.where((m) => m.isBye).length,
      hasThirdPlace: tp != null,
      champion: champion,
      championDeclared: champion != null,
    ),
    stats: StatsDto(
      totalMatches: counted.length,
      completed: count((m) => m.status == MatchStatus.completed),
      ongoing: count((m) => m.status == MatchStatus.ongoing),
      upcoming: count((m) => m.status == MatchStatus.upcoming || m.status == MatchStatus.scheduled),
    ),
    rounds: rounds,
    thirdPlace: tpDto,
  );
}

/// Public-safe history entry (no actor identity).
HistoryEntryDto buildHistoryEntry(ProgressionLogRow row, Map<String, TeamRef> teams) {
  final teamOf = _teamLookup(teams);
  return HistoryEntryDto(
    id: row.id,
    action: row.action,
    createdAt: row.createdAt?.toUtc().toIso8601String(),
    matchId: row.matchId,
    matchNumber: row.matchNumber,
    roundType: row.roundType,
    roundLabel: _labelOf(row.roundType),
    fromTeam: teamOf(row.fromTeamId),
    toTeam: teamOf(row.toTeamId),
    loserTeam: teamOf(row.loserTeamId),
    targetMatchNumber: row.targetMatchNumber,
    targetSlot: row.targetSlot,
    loserTargetMatchNumber: row.loserTargetMatchNumber,
  );
}
