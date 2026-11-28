import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/match_ports.dart';
import '../../data/match_repository.dart';
import '../../data/supabase_match_remote.dart';
import '../../domain/match_models.dart';

// ---- Infrastructure providers. OVERRIDE cache/outbox/connectivity in main.dart
// ---- with adapters over the app's existing local DB, outbox and connectivity.
final matchRemoteProvider = Provider<MatchRemote>(
    (ref) => SupabaseMatchRemote(Supabase.instance.client));
final matchCacheProvider = Provider<MatchLocalCache>((ref) => InMemoryMatchCache());
final matchOutboxProvider = Provider<MatchOutbox>((ref) => InMemoryMatchOutbox());
final matchConnectivityProvider =
    Provider<ConnectivityPort>((ref) => const LookupConnectivity());

final matchRepositoryProvider = Provider<MatchRepository>((ref) => MatchRepository(
      remote: ref.watch(matchRemoteProvider),
      cache: ref.watch(matchCacheProvider),
      outbox: ref.watch(matchOutboxProvider),
      connectivity: ref.watch(matchConnectivityProvider),
      currentUserId: () => Supabase.instance.client.auth.currentUser?.id,
    ));

// ---- Read providers ----
final matchesForTournamentProvider =
    FutureProvider.autoDispose.family<MatchListData, String>(
        (ref, tid) => ref.watch(matchRepositoryProvider).loadList(tid));

final matchDetailsProvider = FutureProvider.autoDispose.family<MatchEntity?, String>(
    (ref, id) => ref.watch(matchRepositoryProvider).getMatch(id));

final matchHistoryProvider =
    FutureProvider.autoDispose.family<List<MatchHistoryEntry>, String>(
        (ref, id) => ref.watch(matchRepositoryProvider).history(id));

final tournamentLiteProvider = FutureProvider.autoDispose.family<TournamentLite?, String>(
    (ref, tid) => ref.watch(matchRepositoryProvider).getTournament(tid));

final approvedTeamsProvider = FutureProvider.autoDispose.family<List<TeamLite>, String>(
    (ref, tid) => ref.watch(matchRepositoryProvider).approvedTeams(tid));

final canManageMatchesProvider = FutureProvider.autoDispose.family<bool, String>(
    (ref, tid) => ref.watch(matchRepositoryProvider).canManage(tid));

final rejectedMatchOpsProvider = FutureProvider.autoDispose<List<MatchOutboxOp>>(
    (ref) => ref.watch(matchRepositoryProvider).rejectedOperations());

/// Counts for the list header (derived, no extra query).
final matchStatsProvider =
    Provider.autoDispose.family<Map<MatchStatus, int>?, String>((ref, tid) {
  final data = ref.watch(matchesForTournamentProvider(tid)).valueOrNull;
  if (data == null) return null;
  return {for (final s in MatchStatus.values) s: data.countOf(s)};
});

// ---- Write actions (create / update / status / result / report) ----
class MatchActions {
  MatchActions(this._ref);
  final Ref _ref;
  MatchRepository get _repo => _ref.read(matchRepositoryProvider);

  void _refresh(String tid, String? matchId) {
    _ref.invalidate(matchesForTournamentProvider(tid));
    if (matchId != null) {
      _ref.invalidate(matchDetailsProvider(matchId));
      _ref.invalidate(matchHistoryProvider(matchId));
    }
  }

  Future<WriteOutcome> create(String tid, MatchEdit edit) async {
    final r = await _repo.createManual(tid, edit);
    if (r.ok) _refresh(tid, r.match?.id);
    return r;
  }

  Future<WriteOutcome> update(MatchEntity m, MatchEdit edit) async {
    final r = await _repo.updateMatch(m, edit);
    if (r.ok) _refresh(m.tournamentId, m.id);
    return r;
  }

  Future<WriteOutcome> changeStatus(MatchEntity m, MatchStatus to) async {
    final r = await _repo.changeStatus(m, to);
    if (r.ok) _refresh(m.tournamentId, m.id);
    return r;
  }

  Future<WriteOutcome> saveResult(MatchEntity m, MatchResult result) async {
    final r = await _repo.saveResult(m, result);
    if (r.ok) _refresh(m.tournamentId, m.id);
    return r;
  }

  Future<WriteOutcome> saveReport(MatchEntity m,
      {required String title,
      required String summary,
      String? notes,
      required bool publish}) async {
    final r = await _repo.saveReport(m,
        title: title, summary: summary, notes: notes, publish: publish);
    if (r.ok) _refresh(m.tournamentId, m.id);
    return r;
  }

  Future<void> syncNow(String tid) async {
    await _repo.flush();
    _refresh(tid, null);
  }
}

final matchActionsProvider = Provider<MatchActions>((ref) => MatchActions(ref));
