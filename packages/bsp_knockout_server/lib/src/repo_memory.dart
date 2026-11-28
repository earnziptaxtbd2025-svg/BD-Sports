import 'dart:async';

import 'package:bsp_knockout_core/bsp_knockout_core.dart';

import 'events.dart';
import 'models.dart';
import 'repository.dart';

/// Complete state of the in-memory repository (also used to seed it and to take snapshots).
class MemoryState {
  MemoryState({
    Map<String, TournamentRow>? tournaments,
    Map<String, TeamRef>? teams,
    Map<String, MatchRow>? matches,
    List<LogRow>? log,
    List<ConflictRow>? conflicts,
    Map<String, List<String>>? registrations,
    this.seq = 100000,
  })  : tournaments = tournaments ?? <String, TournamentRow>{},
        teams = teams ?? <String, TeamRef>{},
        matches = matches ?? <String, MatchRow>{},
        log = log ?? <LogRow>[],
        conflicts = conflicts ?? <ConflictRow>[],
        registrations = registrations ?? <String, List<String>>{};

  final Map<String, TournamentRow> tournaments;
  final Map<String, TeamRef> teams;
  final Map<String, MatchRow> matches;
  final List<LogRow> log;
  final List<ConflictRow> conflicts;
  final Map<String, List<String>> registrations;
  int seq;

  MemoryState clone() => MemoryState(
        tournaments: {for (final e in tournaments.entries) e.key: e.value.clone()},
        teams: Map<String, TeamRef>.of(teams),
        matches: {for (final e in matches.entries) e.key: e.value.clone()},
        log: List<LogRow>.of(log),
        conflicts: [for (final c in conflicts) c.clone()],
        registrations: {for (final e in registrations.entries) e.key: List<String>.of(e.value)},
        seq: seq,
      );

  /// Deep, comparable representation (used by tests to prove "nothing changed").
  Json toJson() => {
        'tournaments': {for (final e in tournaments.entries) e.key: e.value.toJson()},
        'teams': {for (final e in teams.entries) e.key: e.value.toJson()},
        'matches': {for (final e in matches.entries) e.key: e.value.toJson()},
        'log': log.map((l) => l.toJson()).toList(),
        'conflicts': conflicts.map((c) => c.toJson()).toList(),
        'registrations': registrations,
        'seq': seq,
      };
}

class _Failure {
  _Failure(this.after);

  final int after;
  int n = 0;
}

/// In-memory repository with real transaction semantics (serialized, copy-on-write, rollback on error).
/// Used by the test-suite; implements exactly the same contract as [PgKnockoutRepo].
class MemoryKnockoutRepo implements KnockoutRepository {
  MemoryKnockoutRepo([MemoryState? seed]) : _state = (seed ?? MemoryState()).clone();

  MemoryState _state;
  Future<void> _queue = Future<void>.value();
  _Failure? _fail;

  @override
  final KnockoutBus bus = KnockoutBus();

  @override
  Future<T> withTransaction<T>(Future<T> Function(KnockoutTx tx) fn) {
    final completer = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        final draft = _state.clone();
        final pending = <String>[];
        final result = await fn(_MemoryTx(draft, pending, () => _fail));
        _state = draft; // commit
        for (final tid in pending.toSet()) {
          bus.publish(tid);
        }
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  @override
  Future<TournamentRow?> readTournament(String id) async => _state.tournaments[id]?.clone();

  @override
  Future<BracketRaw?> readBracket(String id) async {
    final t = _state.tournaments[id];
    if (t == null) return null;
    return BracketRaw(
      tournament: t.clone(),
      teams: Map<String, TeamRef>.of(_state.teams),
      matches: _state.matches.values.where((m) => eq(m.tournamentId, id)).map((m) => m.clone()).toList(),
    );
  }

  @override
  Future<List<ConflictDto>> listConflicts(String tournamentId) async =>
      _state.conflicts.where((c) => eq(c.tournamentId, tournamentId)).map((c) => c.toDto()).toList().reversed.toList();

  @override
  Future<HistoryPageRaw> listProgressionLog(String tournamentId, {int limit = 100, int? before}) async {
    final rows = _state.log.where((l) => eq(l.entry.tournamentId, tournamentId) && (before == null || l.id < before)).toList()
      ..sort((a, b) => b.id.compareTo(a.id));
    final page = rows.take(limit).map((l) {
      final e = l.entry;
      final m = _state.matches[e.matchId];
      return ProgressionLogRow(
        id: l.id,
        action: e.action,
        createdAt: l.createdAt,
        resultVersion: e.resultVersion,
        matchId: e.matchId,
        matchNumber: m?.matchNumber,
        roundType: m?.roundType,
        fromTeamId: e.fromTeamId,
        toTeamId: e.toTeamId,
        targetMatchNumber: e.targetMatchId != null ? _state.matches[e.targetMatchId]?.matchNumber : null,
        targetSlot: e.targetSlot,
        loserTeamId: e.loserTeamId,
        loserTargetMatchNumber: e.loserTargetMatchId != null ? _state.matches[e.loserTargetMatchId]?.matchNumber : null,
      );
    }).toList();
    return HistoryPageRaw(rows: page, teams: Map<String, TeamRef>.of(_state.teams));
  }

  // ---- test helpers (simulate Step 1.9 Match Management writes) ----

  /// Deep copy of the whole state.
  MemoryState snapshot() => _state.clone();

  /// Applies [patch] to a stored match without going through the engine (like Match Management would).
  void patchMatch(String id, void Function(MatchRow m) patch) => patch(_state.matches[id]!);

  /// Makes every write after the first [n] writes (across transactions) throw, to test rollback.
  void failAfterWrites(int n) => _fail = _Failure(n);

  void stopFailing() => _fail = null;
}

class _MemoryTx implements KnockoutTx {
  _MemoryTx(this.s, this.pending, this.failure);

  final MemoryState s;
  final List<String> pending;
  final _Failure? Function() failure;

  void _write() {
    final f = failure();
    if (f != null && ++f.n > f.after) throw StateError('simulated network failure');
  }

  MatchRow? _get(String id) => s.matches[id]?.clone();

  @override
  Future<TournamentRow?> lockTournament(String id) async => s.tournaments[id]?.clone();

  @override
  Future<MatchRow?> lockMatch(String id) async => _get(id);

  @override
  Future<MatchRow?> getMatch(String id) async => _get(id);

  @override
  Future<ConflictRow?> lockConflict(String id) async {
    for (final c in s.conflicts) {
      if (eq(c.id, id)) return c.clone();
    }
    return null;
  }

  @override
  Future<List<MatchRow>> listMatches(String tournamentId) async =>
      s.matches.values.where((m) => eq(m.tournamentId, tournamentId)).map((m) => m.clone()).toList();

  @override
  Future<List<String>> listRegisteredTeams(String tournamentId) async => List<String>.of(s.registrations[tournamentId] ?? const <String>[]);

  @override
  Future<void> setSlot(String matchId, String slot, String? teamId) async {
    _write();
    s.matches[matchId]!.setTeamAt(slot, teamId);
  }

  @override
  Future<void> setMatchAdvanced(String matchId, String? winnerId, String? loserId) async {
    _write();
    final m = s.matches[matchId]!;
    m.advancedTeamId = winnerId;
    m.loserAdvancedTeamId = loserId;
  }

  @override
  Future<void> setChampion(String tournamentId, String? teamId) async {
    _write();
    s.tournaments[tournamentId]!.championTeamId = teamId;
  }

  @override
  Future<void> setTournamentProgress(String tournamentId, {required int currentRound, required String progressionStatus}) async {
    _write();
    final t = s.tournaments[tournamentId]!;
    t.currentRound = currentRound;
    t.progressionStatus = progressionStatus;
  }

  @override
  Future<void> setBracketMeta(String id, BracketMeta meta) async {
    _write();
    final m = s.matches[id]!;
    m.roundNumber = meta.roundNumber;
    m.roundType = meta.roundType;
    m.bracketPosition = meta.bracketPosition;
    m.nextMatchId = meta.nextMatchId;
    m.nextMatchSlot = meta.nextMatchSlot;
    m.loserNextMatchId = meta.loserNextMatchId;
    m.loserNextMatchSlot = meta.loserNextMatchSlot;
  }

  @override
  Future<void> markBye(String id, String teamId) async {
    _write();
    final m = s.matches[id]!;
    m.isBye = true;
    m.teamAId = teamId;
    m.teamBId = null;
    m.status = MatchStatus.completed;
    m.winnerTeamId = teamId;
    m.scoreA = null;
    m.scoreB = null;
    m.resultStatus = ResultStatus.confirmed;
    m.winnerConfirmedAt = DateTime.now().toUtc();
    m.resultVersion = m.resultVersion < 1 ? 1 : m.resultVersion;
  }

  @override
  Future<void> resetMatch(String id) async {
    _write();
    final m = s.matches[id]!;
    m.status = MatchStatus.upcoming;
    m.scoreA = null;
    m.scoreB = null;
    m.decidedBy = null;
    m.winnerTeamId = null;
    m.resultStatus = ResultStatus.none;
    m.winnerConfirmedAt = null;
    m.advancedTeamId = null;
    m.loserAdvancedTeamId = null;
    m.resultVersion = m.resultVersion + 1;
  }

  @override
  Future<MatchRow> insertPlaceholderMatch(PlaceholderMatch p) async {
    _write();
    final id = (++s.seq).toString();
    final m = MatchRow(
      id: id,
      tournamentId: p.tournamentId,
      matchNumber: p.matchNumber,
      teamAId: p.teamAId,
      roundType: p.roundType,
      roundNumber: p.roundNumber,
      bracketPosition: p.bracketPosition,
    );
    s.matches[id] = m;
    return m.clone();
  }

  @override
  Future<bool> insertLog(LogInput e) async {
    _write();
    if (s.log.any((l) => eq(l.entry.matchId, e.matchId) && l.entry.resultVersion == e.resultVersion && l.entry.action == e.action)) return false;
    s.log.add(LogRow(id: s.log.length + 1, createdAt: DateTime.now().toUtc(), entry: e));
    return true;
  }

  @override
  Future<String> recordConflict(ConflictInput c) async {
    _write();
    for (final open in s.conflicts) {
      if (eq(open.sourceMatchId, c.sourceMatchId) && open.status == 'open') {
        open
          ..tournamentId = c.tournamentId
          ..resultVersion = c.resultVersion
          ..previousTeamId = c.previousTeamId
          ..expectedTeamId = c.expectedTeamId
          ..affected = List<AffectedMatch>.of(c.affected)
          ..reason = c.reason;
        return open.id;
      }
    }
    final row = ConflictRow(
      id: (s.conflicts.length + 1).toString(),
      tournamentId: c.tournamentId,
      sourceMatchId: c.sourceMatchId,
      affected: List<AffectedMatch>.of(c.affected),
      resultVersion: c.resultVersion,
      previousTeamId: c.previousTeamId,
      expectedTeamId: c.expectedTeamId,
      reason: c.reason,
      createdAt: DateTime.now().toUtc(),
    );
    s.conflicts.add(row);
    return row.id;
  }

  @override
  Future<void> resolveConflicts(String matchId, {String resolution = 'auto', String? actorId}) async {
    _write();
    for (final c in s.conflicts) {
      if (eq(c.sourceMatchId, matchId) && c.status == 'open') {
        c
          ..status = 'resolved'
          ..resolution = resolution
          ..resolvedBy = actorId
          ..resolvedAt = DateTime.now().toUtc();
      }
    }
  }

  @override
  Future<void> notifyChanged(String tournamentId) async {
    pending.add(tournamentId); // delivered only after commit
  }
}
