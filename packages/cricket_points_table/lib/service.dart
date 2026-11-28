// Port of src/service.js. Same rules, same error codes, same behaviour.
// There is no HTTP layer in a mobile app: the former endpoints are plain functions.
//   GET  /api/tournaments                        -> listTournaments
//   GET  .../standings[?group=ID]                -> getStandings
//   GET  .../teams/:teamId                       -> getTeamDetail
//   PUT  .../matches/:matchId/result             -> submitResult   (organizer of that tournament / admin)
//   DELETE .../matches/:matchId/result           -> revertResult   (organizer / admin)
//   POST .../recalculate                         -> recalculate    (organizer / admin)
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'core/app_error.dart';
import 'data/database.dart';
import 'data/models.dart';
import 'data/setup.dart' show hashToken;
import 'engine/nrr.dart';
import 'engine/overs.dart';
import 'engine/points.dart';
import 'engine/standings.dart';

const _counted = {'completed', 'abandoned', 'no_result'};
String _nowIso() => DateTime.now().toUtc().toIso8601String();

/* ---------- result types (what the JSON API used to return) ---------- */

class SubmitOutcome {
  final bool unchanged;
  final int matchId;
  final String? outcome;
  final int? winnerId;
  final bool corrected;
  const SubmitOutcome({
    required this.unchanged,
    required this.matchId,
    this.outcome,
    this.winnerId,
    this.corrected = false,
  });
}

class RevertOutcome {
  final bool reverted;
  final int matchId;
  const RevertOutcome({required this.reverted, required this.matchId});
}

class TournamentSummary {
  final int id;
  final String name;
  final String format;
  final String status;
  const TournamentSummary(
      {required this.id,
      required this.name,
      required this.format,
      required this.status});
}

class StandingView {
  final int pos;
  final int teamId;
  final String team;
  final String? logoUrl;
  final int mp, w, l, a, t, pts;
  final double nrr;
  final String nrrDisplay;
  final List<String> flags;
  const StandingView({
    required this.pos,
    required this.teamId,
    required this.team,
    required this.logoUrl,
    required this.mp,
    required this.w,
    required this.l,
    required this.a,
    required this.t,
    required this.pts,
    required this.nrr,
    required this.nrrDisplay,
    required this.flags,
  });
}

class GroupStandings {
  final int? id;
  final String? name;
  final List<StandingView> rows;
  const GroupStandings({required this.id, required this.name, required this.rows});
}

class TournamentInfo {
  final int id;
  final String name;
  final String? logoUrl;
  final String? bannerUrl;
  final String status;
  final String category;
  final String format;
  final int oversPerInnings;
  final int totalTeams;
  final int? qualificationSpots;
  const TournamentInfo({
    required this.id,
    required this.name,
    required this.logoUrl,
    required this.bannerUrl,
    required this.status,
    required this.category,
    required this.format,
    required this.oversPerInnings,
    required this.totalTeams,
    required this.qualificationSpots,
  });
}

class StandingsResponse {
  final TournamentInfo tournament;
  final List<GroupStandings> groups;
  final String? message;
  const StandingsResponse(
      {required this.tournament, required this.groups, required this.message});
}

class HistoryEntry {
  final int matchId;
  final String opponent;
  final String result; // W | L | T | A | NR | ?
  final String? own;
  final String? opposition;
  const HistoryEntry({
    required this.matchId,
    required this.opponent,
    required this.result,
    required this.own,
    required this.opposition,
  });
}

class TeamDetail {
  final StandingView team;
  final List<HistoryEntry> history;
  const TeamDetail({required this.team, required this.history});
}

/* ---------- auth ---------- */

/// `header` is an HTTP-style "Bearer <token>" string (kept for parity with the Node version).
Actor? authenticate(Db db, String? header) {
  final m = RegExp(r'^Bearer (.+)$').firstMatch(header ?? '');
  if (m == null) return null;
  return authenticateToken(db, m.group(1)!);
}

Actor? authenticateToken(Db db, String token) {
  final h = hashToken(token);
  for (final u in db.users.values) {
    if (u.tokenHash == h) return Actor(id: u.id, name: u.name, role: u.role);
  }
  return null;
}

void _requireManager(Actor? actor, TournamentRecord tournament) {
  if (actor == null) {
    throw AppError(401, 'UNAUTHENTICATED', 'Sign in to manage results');
  }
  final ok = actor.role == 'admin' ||
      (actor.role == 'organizer' && tournament.organizerId == actor.id);
  if (!ok) {
    throw AppError(403, 'FORBIDDEN',
        'Only this tournament’s organizer or an administrator can change results');
  }
}

/* ---------- loaders ---------- */

TournamentRecord _loadTournament(Db db, int id) {
  final t = db.tournaments[id];
  if (t == null) {
    throw AppError(404, 'TOURNAMENT_NOT_FOUND', 'Tournament not found');
  }
  if (t.sport != 'cricket') {
    throw AppError(422, 'NOT_CRICKET',
        'This is not a cricket tournament; the cricket points table does not apply');
  }
  return t;
}

PointsRules _rulesOf(TournamentRecord t) => resolvePoints(
    win: t.winPoints,
    loss: t.lossPoints,
    noResult: t.noResultPoints,
    tie: t.tiePoints);

List<TeamRef> _groupTeams(Db db, int tid, int? gid) {
  final list = <TeamRef>[];
  for (final tt in db.tournamentTeams) {
    if (tt.tournamentId == tid && tt.groupId == gid) {
      final team = db.teams[tt.teamId]!;
      list.add(TeamRef(id: team.id, name: team.name, logoUrl: team.logoUrl));
    }
  }
  list.sort((a, b) => a.name.compareTo(b.name));
  return list;
}

InningsInput _toInput(InningsRecord i) => InningsInput(
      inningsNo: i.inningsNo,
      battingTeamId: i.battingTeamId,
      runs: i.runs,
      wickets: i.wickets,
      legalBalls: i.legalBalls,
    );

List<MatchEvaluation> _evaluatedMatches(
    Db db, TournamentRecord t, int? gid) {
  final rows = db.matches.values
      .where((m) =>
          m.tournamentId == t.id &&
          m.groupId == gid &&
          _counted.contains(m.status) &&
          db.matchResults.containsKey(m.id))
      .toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  final ids = rows.map((m) => m.id).toSet();
  final byMatch = <int, List<InningsInput>>{};
  for (final i in db.innings) {
    if (ids.contains(i.matchId)) {
      byMatch.putIfAbsent(i.matchId, () => []).add(_toInput(i));
    }
  }
  return rows.map((m) {
    final r = db.matchResults[m.id]!;
    return evaluateMatch(MatchInput(
      id: m.id,
      teamAId: m.teamAId,
      teamBId: m.teamBId,
      resultType: r.resultType,
      dlsApplied: r.dlsApplied,
      officialWinnerTeamId: r.officialWinnerTeamId,
      oversAllotted: m.oversAllotted ?? t.oversPerInnings,
      ballsPerOver: t.ballsPerOver,
      innings: byMatch[m.id] ?? const [],
    ));
  }).toList();
}

/* ---------- recalculation (must run inside a transaction) ---------- */

void _rebuildGroup(Db db, TournamentRecord t, int? gid) {
  final rows = computeStandings(
    teams: _groupTeams(db, t.id, gid),
    matches: _evaluatedMatches(db, t, gid),
    rules: _rulesOf(t),
    tiebreaks: t.tiebreaks,
    ballsPerOver: t.ballsPerOver,
  );
  db.standings.removeWhere((_, s) => s.tournamentId == t.id && s.groupId == gid);
  final ts = _nowIso();
  for (final r in rows) {
    final id = db.nextId('cricket_standings');
    db.standings[id] = StandingRecord(
      id: id,
      tournamentId: t.id,
      groupId: gid,
      teamId: r.teamId,
      position: r.pos,
      matchesPlayed: r.mp,
      matchesWon: r.w,
      matchesLost: r.l,
      matchesAbandoned: r.a,
      matchesTied: r.t,
      totalPoints: r.pts,
      runsScored: r.rs,
      ballsFaced: r.bf,
      runsConceded: r.rc,
      ballsBowled: r.bb,
      netRunRate: r.nrr,
      nrrFlags: List.unmodifiable(r.flags),
      updatedAt: ts,
    );
  }
}

/// Rebuild every group of a tournament (organizer / admin only).
void recalculate(Db db, Actor? actor, int tournamentId) {
  final t = _loadTournament(db, tournamentId);
  _requireManager(actor, t);
  db.tx(() {
    final gids = db.groups.values
        .where((g) => g.tournamentId == t.id)
        .map<int?>((g) => g.id)
        .toList();
    for (final g in (gids.isEmpty ? <int?>[null] : gids)) {
      _rebuildGroup(db, t, g);
    }
  });
}

/// Rebuild a single group (pass null for a tournament without groups).
void recalculateGroup(Db db, Actor? actor, int tournamentId, int? groupId) {
  final t = _loadTournament(db, tournamentId);
  _requireManager(actor, t);
  db.tx(() => _rebuildGroup(db, t, groupId));
}

/* ---------- result submission ---------- */

const _topKeys = {'resultType', 'dlsApplied', 'winnerTeamId', 'innings'};
const _innKeys = {
  'battingTeamId',
  'runs',
  'wickets',
  'overs',
  'legalBalls',
  'allOut'
};

int? _asInt(Object? v) {
  if (v is int) return v;
  if (v is double && v.isFinite && v == v.truncateToDouble()) return v.toInt();
  return null;
}

class _Payload {
  final String? resultType;
  final bool dlsApplied;
  final int? winnerTeamId;
  final List<InningsInput> innings;
  const _Payload(
      {required this.resultType,
      required this.dlsApplied,
      required this.winnerTeamId,
      required this.innings});

  Map<String, Object?> toJson() => {
        'resultType': resultType,
        'dlsApplied': dlsApplied,
        'winnerTeamId': winnerTeamId,
        'innings': [
          for (final i in innings)
            {
              'inningsNo': i.inningsNo,
              'battingTeamId': i.battingTeamId,
              'runs': i.runs,
              'wickets': i.wickets,
              'legalBalls': i.legalBalls,
              'allOutDeclared': i.allOutDeclared,
            }
        ],
      };
}

_Payload _parsePayload(Object? p, int bpo) {
  if (p is! Map) {
    throw AppError(400, 'BAD_PAYLOAD', 'Result body must be an object');
  }
  final bad = p.keys
      .map((k) => k.toString())
      .where((k) => !_topKeys.contains(k))
      .toList();
  final rawInnings = p['innings'] is List ? p['innings'] as List : const [];
  for (final i in rawInnings) {
    if (i is Map) {
      for (final k in i.keys) {
        if (!_innKeys.contains(k.toString())) bad.add('innings.$k');
      }
    }
  }
  if (bad.isNotEmpty) {
    throw AppError(
        400,
        'CLIENT_VALUES_REJECTED',
        'Points, NRR, winners and other computed values cannot be submitted. Unsupported fields: ${bad.join(', ')}');
  }
  final parsed = <InningsInput>[];
  for (var idx = 0; idx < rawInnings.length; idx++) {
    final raw = rawInnings[idx];
    final Map i = raw is Map ? raw : const {};
    var legalBalls = _asInt(i['legalBalls']);
    if (i.containsKey('overs')) {
      int balls;
      try {
        balls = oversToBalls(i['overs'], bpo);
      } on RangeError catch (e) {
        throw AppError(422, 'INVALID_OVERS', 'Innings ${idx + 1}: ${e.message}');
      }
      if (i.containsKey('legalBalls') && _asInt(i['legalBalls']) != balls) {
        throw AppError(422, 'INVALID_OVERS',
            'Innings ${idx + 1}: overs and legalBalls disagree');
      }
      legalBalls = balls;
    }
    parsed.add(InningsInput(
      inningsNo: idx + 1,
      battingTeamId: _asInt(i['battingTeamId']),
      runs: _asInt(i['runs']),
      wickets: _asInt(i['wickets']),
      legalBalls: legalBalls,
      allOutDeclared: i['allOut'] == true,
    ));
  }
  final rt = p['resultType'];
  return _Payload(
    resultType: rt is String ? rt : null,
    dlsApplied: p['dlsApplied'] == true,
    winnerTeamId: _asInt(p['winnerTeamId']),
    innings: parsed,
  );
}

/// Submit or correct an official result. `body` has the same shape as the old PUT body:
/// {resultType:'completed'|'abandoned'|'no_result', innings:[{battingTeamId,runs,wickets,overs:"19.4"}x2],
///  dlsApplied?, winnerTeamId? (DLS only)}.  Points, NRR, winners etc. are rejected with 400.
SubmitOutcome submitResult(
    Db db, Actor? actor, int tournamentId, int matchId, Object? body) {
  final t = _loadTournament(db, tournamentId);
  _requireManager(actor, t);
  return db.tx(() {
    final m = db.matches[matchId];
    if (m == null || m.tournamentId != t.id) {
      throw AppError(404, 'MATCH_NOT_FOUND', 'Match not found in this tournament');
    }
    if (m.status == 'cancelled' || m.status == 'postponed') {
      throw AppError(409, 'MATCH_NOT_PLAYABLE',
          'A ${m.status} match cannot have a result');
    }
    final reg = db.tournamentTeams
        .where((r) =>
            r.tournamentId == t.id &&
            (r.teamId == m.teamAId || r.teamId == m.teamBId))
        .toList();
    if (reg.length != 2) {
      throw AppError(422, 'TEAM_NOT_REGISTERED',
          'Both teams must be registered in this tournament');
    }
    if (reg.any((r) => r.groupId != m.groupId)) {
      throw AppError(422, 'GROUP_MISMATCH',
          'Both teams must belong to the match’s group');
    }

    final p = _parsePayload(body, t.ballsPerOver);
    if (!const ['completed', 'abandoned', 'no_result'].contains(p.resultType)) {
      throw AppError(422, 'INVALID_RESULT_TYPE',
          'resultType must be completed, abandoned or no_result');
    }
    final ev = evaluateMatch(MatchInput(
      id: m.id,
      teamAId: m.teamAId,
      teamBId: m.teamBId,
      resultType: p.resultType,
      dlsApplied: p.dlsApplied,
      officialWinnerTeamId: p.winnerTeamId,
      oversAllotted: m.oversAllotted ?? t.oversPerInnings,
      ballsPerOver: t.ballsPerOver,
      innings: p.innings,
    ));
    if (ev.errors.isNotEmpty) {
      throw AppError(
          422,
          'INVALID_SCORECARD',
          'Match #${m.id}: ${ev.errors.join('; ')}',
          {'matchId': m.id, 'errors': ev.errors});
    }

    final hash =
        sha256.convert(utf8.encode(jsonEncode(p.toJson()))).toString();
    final existing = db.matchResults[m.id];
    if (existing != null &&
        existing.payloadHash == hash &&
        m.status == p.resultType) {
      // duplicate submission: nothing to reprocess
      return SubmitOutcome(unchanged: true, matchId: m.id);
    }
    final keepInnings = p.resultType == 'completed' && !p.dlsApplied;
    db.innings.removeWhere((i) => i.matchId == m.id);
    if (keepInnings) {
      for (final i in p.innings) {
        db.innings.add(InningsRecord(
          matchId: m.id,
          inningsNo: i.inningsNo,
          battingTeamId: i.battingTeamId!,
          runs: i.runs!,
          wickets: i.wickets!,
          legalBalls: i.legalBalls!,
        ));
      }
    }
    db.matchResults[m.id] = MatchResultRecord(
      matchId: m.id,
      resultType: p.resultType!,
      dlsApplied: p.dlsApplied,
      officialWinnerTeamId: p.dlsApplied ? p.winnerTeamId : null,
      payloadHash: hash,
      revision: existing == null ? 1 : existing.revision + 1,
      recordedBy: actor!.id,
      updatedAt: _nowIso(),
    );
    db.matches[m.id] = m.copyWith(status: p.resultType);
    _rebuildGroup(db, t, m.groupId);
    return SubmitOutcome(
      unchanged: false,
      matchId: m.id,
      outcome: ev.outcome,
      winnerId: ev.winnerId,
      corrected: existing != null,
    );
  });
}

RevertOutcome revertResult(
    Db db, Actor? actor, int tournamentId, int matchId) {
  final t = _loadTournament(db, tournamentId);
  _requireManager(actor, t);
  return db.tx(() {
    final m = db.matches[matchId];
    if (m == null || m.tournamentId != t.id) {
      throw AppError(404, 'MATCH_NOT_FOUND', 'Match not found in this tournament');
    }
    final had = db.matchResults.remove(m.id) != null;
    db.innings.removeWhere((i) => i.matchId == m.id);
    if (had) db.matches[m.id] = m.copyWith(status: 'scheduled');
    _rebuildGroup(db, t, m.groupId);
    return RevertOutcome(reverted: had, matchId: m.id);
  });
}

/* ---------- reads (public) ---------- */

List<TournamentSummary> listTournaments(Db db) {
  final list = db.tournaments.values.toList()
    ..sort((a, b) => b.id.compareTo(a.id));
  return [
    for (final t in list)
      TournamentSummary(id: t.id, name: t.name, format: t.format, status: t.status)
  ];
}

void _ensureFresh(Db db, TournamentRecord t) {
  final have = <String>{
    for (final s in db.standings.values)
      if (s.tournamentId == t.id) '${s.teamId}:${s.groupId}',
  };
  final missing = <int?>{};
  for (final tt in db.tournamentTeams) {
    if (tt.tournamentId == t.id && !have.contains('${tt.teamId}:${tt.groupId}')) {
      missing.add(tt.groupId);
    }
  }
  if (missing.isNotEmpty) {
    db.tx(() {
      for (final g in missing) {
        _rebuildGroup(db, t, g);
      }
    });
  }
}

StandingView _shapeRow(StandingRecord s, TeamRecord tm) => StandingView(
      pos: s.position,
      teamId: s.teamId,
      team: tm.name,
      logoUrl: tm.logoUrl,
      mp: s.matchesPlayed,
      w: s.matchesWon,
      l: s.matchesLost,
      a: s.matchesAbandoned,
      t: s.matchesTied,
      pts: s.totalPoints,
      nrr: s.netRunRate,
      nrrDisplay: formatNrr(s.netRunRate),
      flags: s.nrrFlags,
    );

class _GroupKey {
  final int? id;
  final String? name;
  const _GroupKey(this.id, this.name);
}

StandingsResponse getStandings(Db db, int tournamentId, int? groupFilter) {
  final t = _loadTournament(db, tournamentId);
  _ensureFresh(db, t);
  final groups = db.groups.values.where((g) => g.tournamentId == t.id).toList()
    ..sort((a, b) => a.name.compareTo(b.name));
  final List<_GroupKey> wanted = groups.isNotEmpty
      ? [for (final g in groups) _GroupKey(g.id, g.name)]
      : [const _GroupKey(null, null)];
  if (groupFilter != null && !wanted.any((g) => g.id == groupFilter)) {
    throw AppError(404, 'GROUP_NOT_FOUND', 'Group not found');
  }
  final out = <GroupStandings>[];
  for (final g in wanted.where((g) => groupFilter == null || g.id == groupFilter)) {
    final recs = db.standings.values
        .where((s) => s.tournamentId == t.id && s.groupId == g.id)
        .toList()
      ..sort((a, b) {
        final c = a.position.compareTo(b.position);
        if (c != 0) return c;
        return db.teams[a.teamId]!.name.compareTo(db.teams[b.teamId]!.name);
      });
    out.add(GroupStandings(
      id: g.id,
      name: g.name,
      rows: [for (final s in recs) _shapeRow(s, db.teams[s.teamId]!)],
    ));
  }
  final totalTeams =
      db.tournamentTeams.where((r) => r.tournamentId == t.id).length;
  final played = db.matches.values
      .where((m) =>
          m.tournamentId == t.id &&
          _counted.contains(m.status) &&
          db.matchResults.containsKey(m.id))
      .length;
  return StandingsResponse(
    tournament: TournamentInfo(
      id: t.id,
      name: t.name,
      logoUrl: t.logoUrl,
      bannerUrl: t.bannerUrl,
      status: t.status,
      category: 'Cricket',
      format: t.format,
      oversPerInnings: t.oversPerInnings,
      totalTeams: totalTeams,
      qualificationSpots: t.qualificationSpots,
    ),
    groups: out,
    message: totalTeams == 0
        ? 'No teams are registered in this tournament yet.'
        : played == 0
            ? 'No completed matches yet. Standings will update as results are confirmed.'
            : null,
  );
}

TeamDetail getTeamDetail(Db db, int tournamentId, int teamId) {
  final t = _loadTournament(db, tournamentId);
  _ensureFresh(db, t);
  StandingRecord? s;
  for (final r in db.standings.values) {
    if (r.tournamentId == t.id && r.teamId == teamId) {
      s = r;
      break;
    }
  }
  if (s == null) {
    throw AppError(404, 'TEAM_NOT_FOUND', 'Team is not registered in this tournament');
  }
  final ms = db.matches.values
      .where((m) =>
          m.tournamentId == t.id &&
          _counted.contains(m.status) &&
          db.matchResults.containsKey(m.id) &&
          (m.teamAId == teamId || m.teamBId == teamId))
      .toList()
    ..sort((a, b) => a.id.compareTo(b.id));

  String score(InningsRecord i) =>
      '${i.runs}/${i.wickets} (${ballsToOvers(i.legalBalls, t.ballsPerOver)})';

  final history = <HistoryEntry>[];
  for (final m in ms) {
    final r = db.matchResults[m.id]!;
    final innings = db.innings.where((i) => i.matchId == m.id).toList()
      ..sort((a, b) => a.inningsNo.compareTo(b.inningsNo));
    InningsRecord? mine, theirs;
    for (final i in innings) {
      if (i.battingTeamId == teamId) {
        mine ??= i;
      } else {
        theirs ??= i;
      }
    }
    final opponentId = m.teamAId == teamId ? m.teamBId : m.teamAId;
    final ev = evaluateMatch(MatchInput(
      id: m.id,
      teamAId: m.teamAId,
      teamBId: m.teamBId,
      resultType: r.resultType,
      dlsApplied: r.dlsApplied,
      officialWinnerTeamId: r.officialWinnerTeamId,
      oversAllotted: m.oversAllotted ?? t.oversPerInnings,
      ballsPerOver: t.ballsPerOver,
      innings: innings.map(_toInput).toList(),
    ));
    final result = ev.outcome == 'win'
        ? (ev.winnerId == teamId ? 'W' : 'L')
        : ev.outcome == 'tie'
            ? 'T'
            : ev.outcome == 'abandoned'
                ? 'A'
                : ev.outcome == 'no_result'
                    ? 'NR'
                    : '?';
    history.add(HistoryEntry(
      matchId: m.id,
      opponent: db.teams[opponentId]!.name,
      result: result,
      own: mine != null ? score(mine) : null,
      opposition: theirs != null ? score(theirs) : null,
    ));
  }
  return TeamDetail(team: _shapeRow(s, db.teams[s.teamId]!), history: history);
}
