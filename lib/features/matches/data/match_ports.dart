import 'dart:io';
import '../domain/match_models.dart';

class MatchRemoteException implements Exception {
  MatchRemoteException(this.kind, [this.code = '']);
  final MatchFailure kind;
  final String code;
  @override
  String toString() => 'MatchRemoteException($kind, $code)';
}

/// Server access. Implemented by SupabaseMatchRemote.
abstract class MatchRemote {
  Future<TournamentLite> fetchTournament(String id);
  Future<List<MatchEntity>> fetchMatches(String tournamentId);
  Future<MatchEntity?> fetchMatch(String id);
  Future<List<TeamLite>> fetchApprovedTeams(String tournamentId);
  Future<List<MatchHistoryEntry>> fetchHistory(String matchId);
  Future<bool> canManage(String tournamentId);

  /// Applies one outbox operation idempotently. Returns the new `updated_at`
  /// of the match row when it changed. Throws [MatchRemoteException].
  Future<String?> apply(MatchOutboxOp op, {String? baseUpdatedAt});
}

/// Local offline store. Wire this to the app's EXISTING local database
/// (Drift/Isar/sqflite/Hive...) with a thin adapter. See README.
abstract class MatchLocalCache {
  Future<List<MatchEntity>> matches(String tournamentId);
  Future<MatchEntity?> match(String id);
  Future<void> put(MatchEntity m);
  Future<TournamentLite?> tournament(String id);
  Future<void> putTournament(TournamentLite t);
  Future<List<TeamLite>> teams(String tournamentId);
  Future<void> putTeams(String tournamentId, List<TeamLite> teams);
  Future<List<MatchHistoryEntry>> history(String matchId);
  Future<void> putHistory(String matchId, List<MatchHistoryEntry> entries);
  Future<void> addHistory(MatchHistoryEntry e);
}

/// Wire this to the app's EXISTING outbox / SyncHandler registry (Step 0.8).
abstract class MatchOutbox {
  Future<void> enqueue(MatchOutboxOp op);
  Future<List<MatchOutboxOp>> pending(); // retryable, oldest first
  Future<List<MatchOutboxOp>> failed(); // rejected, kept visible for correction
  Future<void> markDone(String opId);
  Future<void> markFailed(String opId, MatchFailure kind, String code);
}

abstract class ConnectivityPort {
  Future<bool> isOnline();
}

/// Dependency-free default. Replace with the existing connectivity service.
class LookupConnectivity implements ConnectivityPort {
  const LookupConnectivity();
  @override
  Future<bool> isOnline() async {
    try {
      final r = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 3));
      return r.isNotEmpty && r.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}

// ---------------- in-memory implementations (tests / fallback) ----------------

class InMemoryMatchCache implements MatchLocalCache {
  final _matches = <String, MatchEntity>{};
  final _tournaments = <String, TournamentLite>{};
  final _teams = <String, List<TeamLite>>{};
  final _history = <String, List<MatchHistoryEntry>>{};

  @override
  Future<List<MatchEntity>> matches(String tid) async =>
      _matches.values.where((m) => m.tournamentId == tid).toList()
        ..sort((a, b) => a.matchNumber.compareTo(b.matchNumber));
  @override
  Future<MatchEntity?> match(String id) async => _matches[id];
  @override
  Future<void> put(MatchEntity m) async => _matches[m.id] = m;
  @override
  Future<TournamentLite?> tournament(String id) async => _tournaments[id];
  @override
  Future<void> putTournament(TournamentLite t) async => _tournaments[t.id] = t;
  @override
  Future<List<TeamLite>> teams(String tid) async => _teams[tid] ?? const [];
  @override
  Future<void> putTeams(String tid, List<TeamLite> t) async => _teams[tid] = t;
  @override
  Future<List<MatchHistoryEntry>> history(String id) async =>
      List.of(_history[id] ?? const []);
  @override
  Future<void> putHistory(String id, List<MatchHistoryEntry> e) async => _history[id] = e;
  @override
  Future<void> addHistory(MatchHistoryEntry e) async =>
      (_history[e.matchId] ??= []).insert(0, e);
}

class InMemoryMatchOutbox implements MatchOutbox {
  final _ops = <MatchOutboxOp>[];

  @override
  Future<void> enqueue(MatchOutboxOp op) async {
    if (_ops.any((o) => o.id == op.id)) return; // idempotent enqueue
    _ops.add(op);
  }

  @override
  Future<List<MatchOutboxOp>> pending() async =>
      (_ops.where((o) => o.failure == null || o.failure == MatchFailure.network).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt)));
  @override
  Future<List<MatchOutboxOp>> failed() async =>
      _ops.where((o) => o.failure != null && o.failure != MatchFailure.network).toList();
  @override
  Future<void> markDone(String opId) async => _ops.removeWhere((o) => o.id == opId);
  @override
  Future<void> markFailed(String opId, MatchFailure kind, String code) async {
    for (final o in _ops) {
      if (o.id == opId) {
        o.failure = kind;
        o.failureCode = code;
      }
    }
  }
}
