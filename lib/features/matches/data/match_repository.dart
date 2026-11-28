import '../domain/match_models.dart';
import '../domain/match_validators.dart';
import 'match_ports.dart';

class MatchListData {
  const MatchListData({
    required this.matches,
    required this.tournament,
    required this.fromCache,
  });
  final List<MatchEntity> matches;
  final TournamentLite? tournament;
  final bool fromCache;

  int get pendingCount => matches.where((m) => m.syncState != SyncState.synced).length;
  int countOf(MatchStatus s) => matches.where((m) => m.status == s).length;
}

class WriteOutcome {
  const WriteOutcome.ok(this.match) : errors = const [];
  const WriteOutcome.fail(this.errors) : match = null;
  final MatchEntity? match;
  final List<MatchError> errors;
  bool get ok => errors.isEmpty;
}

class MatchRepository {
  MatchRepository({
    required this.remote,
    required this.cache,
    required this.outbox,
    required this.connectivity,
    required this.currentUserId,
    DateTime Function()? clock,
    String Function()? idGenerator,
  })  : _clock = clock ?? DateTime.now,
        _newId = idGenerator ?? newMatchId;

  final MatchRemote remote;
  final MatchLocalCache cache;
  final MatchOutbox outbox;
  final ConnectivityPort connectivity;
  final String? Function() currentUserId;
  final DateTime Function() _clock;
  final String Function() _newId;

  final _manageCache = <String, bool>{};
  bool _flushing = false;

  // ------------------------------------------------------------ reads

  Future<MatchListData> loadList(String tournamentId) async {
    var fromCache = true;
    if (await connectivity.isOnline()) {
      await flush();
      try {
        final t = await remote.fetchTournament(tournamentId);
        await cache.putTournament(t);
        final rows = await remote.fetchMatches(tournamentId);
        for (final m in rows) {
          final local = await cache.match(m.id);
          if (local == null || local.syncState == SyncState.synced) await cache.put(m);
        }
        fromCache = false;
      } on MatchRemoteException {
        fromCache = true;
      }
    }
    return MatchListData(
      matches: await cache.matches(tournamentId),
      tournament: await cache.tournament(tournamentId),
      fromCache: fromCache,
    );
  }

  Future<MatchEntity?> getMatch(String id) async {
    if (await connectivity.isOnline()) {
      try {
        final local = await cache.match(id);
        if (local == null || local.syncState == SyncState.synced) {
          final m = await remote.fetchMatch(id);
          if (m != null) await cache.put(m);
        }
      } on MatchRemoteException {
        // fall back to cache
      }
    }
    return cache.match(id);
  }

  Future<TournamentLite?> getTournament(String id) async {
    if (await connectivity.isOnline()) {
      try {
        await cache.putTournament(await remote.fetchTournament(id));
      } on MatchRemoteException {
        // cached copy
      }
    }
    return cache.tournament(id);
  }

  Future<List<TeamLite>> approvedTeams(String tournamentId) async {
    if (await connectivity.isOnline()) {
      try {
        await cache.putTeams(tournamentId, await remote.fetchApprovedTeams(tournamentId));
      } on MatchRemoteException {
        // cached copy
      }
    }
    return cache.teams(tournamentId);
  }

  Future<List<MatchHistoryEntry>> history(String matchId) async {
    final local = await cache.match(matchId);
    final keepLocal = local != null && local.syncState != SyncState.synced;
    if (await connectivity.isOnline()) {
      try {
        final remoteRows = await remote.fetchHistory(matchId);
        final localOnly = keepLocal
            ? (await cache.history(matchId)).where((e) => e.isLocal).toList()
            : <MatchHistoryEntry>[];
        await cache.putHistory(matchId, [...localOnly, ...remoteRows]);
      } on MatchRemoteException {
        // cached copy
      }
    }
    final all = await cache.history(matchId)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return all;
  }

  /// UI convenience only; the backend (RLS) is the real authority.
  Future<bool> canManage(String tournamentId) async {
    if (await connectivity.isOnline()) {
      try {
        _manageCache[tournamentId] = await remote.canManage(tournamentId);
      } on MatchRemoteException {
        // keep last known
      }
    }
    return _manageCache[tournamentId] ?? false;
  }

  Future<List<MatchOutboxOp>> rejectedOperations() => outbox.failed();

  // ------------------------------------------------------------ writes

  Future<WriteOutcome> createManual(String tournamentId, MatchEdit edit) async {
    if (!await canManage(tournamentId)) {
      return const WriteOutcome.fail([MatchError.notAuthorized]);
    }
    final teams = await approvedTeams(tournamentId);
    if (teams.length < 2) return const WriteOutcome.fail([MatchError.noApprovedTeams]);
    final tournament = await cache.tournament(tournamentId);
    final errors = <MatchError>[
      ...MatchValidators.teams(
          homeId: edit.homeTeamId,
          awayId: edit.awayTeamId,
          approvedIds: teams.map((t) => t.id).toSet()),
      if ((edit.roundName ?? '').trim().isEmpty) MatchError.roundRequired,
      ...MatchValidators.schedule(
              date: edit.date, start: edit.start, end: edit.end, required: true)
          .errors,
      ...MatchValidators.venue(
          latitude: edit.latitude, longitude: edit.longitude, mapUrl: edit.mapUrl),
    ];
    if (errors.isNotEmpty) return WriteOutcome.fail(errors);

    final existing = await cache.matches(tournamentId);
    final number = MatchValidators.nextMatchNumber(existing.map((m) => m.matchNumber));
    final now = _clock();
    final id = _newId();
    final home = _team(teams, edit.homeTeamId);
    final away = _team(teams, edit.awayTeamId);
    var m = MatchEntity(
      id: id,
      tournamentId: tournamentId,
      matchNumber: number,
      isManual: true,
      createdBy: currentUserId(),
      createdAt: now,
      updatedAt: now,
      home: home,
      away: away,
      syncState: SyncState.pending,
    ).withPatch(edit.toPatch(), home: home, away: away, sync: SyncState.pending);
    m = m.withState(sync: SyncState.pending);
    await cache.put(m);
    await outbox.enqueue(MatchOutboxOp(
      id: _newId(),
      type: MatchOpType.create,
      matchId: id,
      tournamentId: tournamentId,
      payload: m.toCreatePayload(),
      createdAt: now,
    ));
    await _log(m.id, 'created', 'manual');
    await _tryFlush();
    return WriteOutcome.ok(await cache.match(id) ?? m);
  }

  Future<WriteOutcome> updateMatch(MatchEntity current, MatchEdit edit) async {
    if (!await canManage(current.tournamentId)) {
      return const WriteOutcome.fail([MatchError.notAuthorized]);
    }
    final teams = await approvedTeams(current.tournamentId);
    final errors = <MatchError>[
      ...MatchValidators.teams(
          homeId: edit.homeTeamId,
          awayId: edit.awayTeamId,
          approvedIds: teams.map((t) => t.id).toSet(),
          allowPlaceholders: current.isFixtureMatch),
      ...MatchValidators.schedule(date: edit.date, start: edit.start, end: edit.end).errors,
      ...MatchValidators.venue(
          latitude: edit.latitude, longitude: edit.longitude, mapUrl: edit.mapUrl),
    ];
    if (errors.isNotEmpty) return WriteOutcome.fail(errors);

    final patch = current.changedKeys(edit.toPatch());
    if (patch.isEmpty) return WriteOutcome.ok(current);

    final updated = current.withPatch(
      patch,
      home: _team(teams, edit.homeTeamId),
      away: _team(teams, edit.awayTeamId),
      sync: SyncState.pending,
    );
    await cache.put(updated);
    await outbox.enqueue(MatchOutboxOp(
      id: _newId(),
      type: MatchOpType.update,
      matchId: current.id,
      tournamentId: current.tournamentId,
      payload: patch,
      baseUpdatedAt: tsToDb(current.updatedAt),
      createdAt: _clock(),
    ));
    await _log(current.id, _historyAction(patch), null);
    await _tryFlush();
    return WriteOutcome.ok(await cache.match(current.id) ?? updated);
  }

  Future<WriteOutcome> changeStatus(MatchEntity m, MatchStatus to) async {
    if (!await canManage(m.tournamentId)) {
      return const WriteOutcome.fail([MatchError.notAuthorized]);
    }
    final errors =
        MatchValidators.statusChange(m.status, to, hasResult: m.result != null);
    if (errors.isNotEmpty) return WriteOutcome.fail(errors);
    final now = _clock();
    final updated = m.withState(
      status: to,
      sync: SyncState.pending,
      completedAt: to == MatchStatus.completed ? now : null,
      clearCompletedAt: to != MatchStatus.completed,
    );
    await cache.put(updated);
    await outbox.enqueue(MatchOutboxOp(
      id: _newId(),
      type: MatchOpType.status,
      matchId: m.id,
      tournamentId: m.tournamentId,
      payload: {'match_status': to.name},
      baseUpdatedAt: tsToDb(m.updatedAt),
      createdAt: now,
    ));
    await _log(m.id, 'status', '${m.status.name} -> ${to.name}');
    await _tryFlush();
    return WriteOutcome.ok(await cache.match(m.id) ?? updated);
  }

  /// Saves the final result and marks the match completed (result op first).
  Future<WriteOutcome> saveResult(MatchEntity m, MatchResult input) async {
    if (!await canManage(m.tournamentId)) {
      return const WriteOutcome.fail([MatchError.notAuthorized]);
    }
    if (m.status == MatchStatus.cancelled) {
      return const WriteOutcome.fail([MatchError.statusTransition]);
    }
    final errors = MatchValidators.result(input, homeId: m.homeTeamId, awayId: m.awayTeamId);
    if (m.homeTeamId == null || m.awayTeamId == null) errors.add(MatchError.teamRequired);
    if (errors.isNotEmpty) return WriteOutcome.fail(errors);

    final now = _clock();
    final result = input.stamped(currentUserId(), now);
    var updated = m.withState(result: result, sync: SyncState.pending);
    await outbox.enqueue(MatchOutboxOp(
      id: _newId(),
      type: MatchOpType.result,
      matchId: m.id,
      tournamentId: m.tournamentId,
      payload: result.toJson(),
      baseUpdatedAt: tsToDb(m.result?.updatedAt),
      createdAt: now,
    ));
    await _log(m.id, 'result', m.result == null ? 'created' : 'updated');
    if (m.status != MatchStatus.completed) {
      updated = updated.withState(status: MatchStatus.completed, completedAt: now);
      await outbox.enqueue(MatchOutboxOp(
        id: _newId(),
        type: MatchOpType.status,
        matchId: m.id,
        tournamentId: m.tournamentId,
        payload: {'match_status': MatchStatus.completed.name},
        baseUpdatedAt: tsToDb(m.updatedAt),
        createdAt: now.add(const Duration(milliseconds: 1)),
      ));
      await _log(m.id, 'status', '${m.status.name} -> completed');
    }
    await cache.put(updated);
    await _tryFlush();
    return WriteOutcome.ok(await cache.match(m.id) ?? updated);
  }

  Future<WriteOutcome> saveReport(
    MatchEntity m, {
    required String title,
    required String summary,
    String? notes,
    required bool publish,
  }) async {
    if (!await canManage(m.tournamentId)) {
      return const WriteOutcome.fail([MatchError.notAuthorized]);
    }
    final errors = MatchValidators.report(title, summary, notes);
    if (errors.isNotEmpty) return WriteOutcome.fail(errors);
    final now = _clock();
    final report = MatchReport(
      matchId: m.id,
      title: title.trim(),
      summary: summary.trim(),
      notes: (notes ?? '').trim().isEmpty ? null : notes!.trim(),
      isPublished: publish,
      createdBy: m.report?.createdBy ?? currentUserId(),
      createdAt: m.report?.createdAt ?? now,
      updatedAt: now,
    );
    final updated = m.withState(report: report, sync: SyncState.pending);
    await cache.put(updated);
    await outbox.enqueue(MatchOutboxOp(
      id: _newId(),
      type: MatchOpType.report,
      matchId: m.id,
      tournamentId: m.tournamentId,
      payload: report.toJson(),
      baseUpdatedAt: tsToDb(m.report?.updatedAt),
      createdAt: now,
    ));
    await _log(m.id, 'report', m.report == null ? 'created' : 'updated');
    await _tryFlush();
    return WriteOutcome.ok(await cache.match(m.id) ?? updated);
  }

  // ------------------------------------------------------------ sync

  Future<void> _tryFlush() async {
    try {
      if (await connectivity.isOnline()) await flush();
    } catch (_) {
      // offline-first: local change is already safe in cache + outbox
    }
  }

  /// Replays pending operations in order. Idempotent: op ids are stable and the
  /// server ignores duplicate creates. Rejected ops stay in the outbox (failed()).
  Future<void> flush() async {
    if (_flushing) return;
    _flushing = true;
    try {
      final ops = await outbox.pending();
      final blocked = <String>{};
      final chain = <String, String>{}; // matchId -> latest server updated_at
      final touched = <String>{};
      for (final op in ops) {
        if (blocked.contains(op.matchId)) continue;
        final chained = (op.type == MatchOpType.update || op.type == MatchOpType.status)
            ? chain[op.matchId]
            : null;
        try {
          final updatedAt =
              await remote.apply(op, baseUpdatedAt: chained ?? op.baseUpdatedAt);
          await outbox.markDone(op.id);
          if (updatedAt != null) chain[op.matchId] = updatedAt;
          touched.add(op.matchId);
        } on MatchRemoteException catch (e) {
          if (e.kind == MatchFailure.network) return; // retry later, keep order
          await outbox.markFailed(op.id, e.kind, e.code);
          blocked.add(op.matchId);
          final local = await cache.match(op.matchId);
          if (local != null) {
            await cache.put(local.withState(
                sync: e.kind == MatchFailure.conflict
                    ? SyncState.conflict
                    : SyncState.failed));
          }
        }
      }
      final stillPending = (await outbox.pending()).map((o) => o.matchId).toSet();
      for (final id in touched.difference(blocked)) {
        if (stillPending.contains(id)) continue;
        try {
          final fresh = await remote.fetchMatch(id);
          if (fresh != null) await cache.put(fresh);
        } on MatchRemoteException {
          final local = await cache.match(id);
          if (local != null) await cache.put(local.withState(sync: SyncState.synced));
        }
      }
    } finally {
      _flushing = false;
    }
  }

  // ------------------------------------------------------------ helpers

  TeamLite? _team(List<TeamLite> teams, String? id) {
    if (id == null) return null;
    for (final t in teams) {
      if (t.id == id) return t;
    }
    return null;
  }

  String _historyAction(Map<String, dynamic> patch) {
    final k = patch.keys;
    if (k.any((e) => e == 'home_team_id' || e == 'away_team_id')) return 'teams';
    if (k.any((e) => e.startsWith('scheduled_'))) return 'schedule';
    if (k.any((e) => e.startsWith('referee'))) return 'referee';
    if (k.any((e) => e.startsWith('venue') || e == 'map_url' || e == 'latitude' ||
        e == 'longitude' || e == 'area' || e == 'district')) {
      return 'venue';
    }
    return 'details';
  }

  Future<void> _log(String matchId, String action, String? detail) =>
      cache.addHistory(MatchHistoryEntry(
        id: 'local-${_newId()}',
        matchId: matchId,
        action: action,
        detail: detail,
        actorId: currentUserId(),
        createdAt: _clock(),
      ));
}
