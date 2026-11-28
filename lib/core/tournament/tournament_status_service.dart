import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/current_user_provider.dart';
import '../auth/profile_sync_handler.dart';
import '../providers/backend_provider.dart';
import '../sync/outbox.dart';
import '../sync/sync_handler.dart';
import 'status_change.dart';
import 'status_rules.dart';
import 'tournament_status.dart';
import '../team/approved_teams_start_check.dart';
import 'tournament_repository.dart';
import 'tournament_status_store.dart';
import '../sync/pending_operation.dart';

/// Extra check before a tournament starts. Null means it passes.
typedef StartCheck = Future<String?> Function(String tournamentId);

/// Checks that must pass before a tournament can start. Step 1.7: at least the
/// minimum number of approved teams. Step 1.8 adds its fixture check here.
final startChecksProvider = Provider<List<StartCheck>>(
  (ref) => <StartCheck>[ref.read(approvedTeamsStartCheckProvider)],
);

enum StatusChangeDeniedKind {
  notAllowed,
  illegalTransition,
  reasonRequired,
  checkFailed,
}

/// Thrown when a change is refused on the phone.
class StatusChangeDenied implements Exception {
  const StatusChangeDenied.notAllowed()
      : kind = StatusChangeDeniedKind.notAllowed,
        reason = null;

  const StatusChangeDenied.illegalTransition()
      : kind = StatusChangeDeniedKind.illegalTransition,
        reason = null;

  const StatusChangeDenied.reasonRequired()
      : kind = StatusChangeDeniedKind.reasonRequired,
        reason = null;

  const StatusChangeDenied.checkFailed(String this.reason)
      : kind = StatusChangeDeniedKind.checkFailed;

  final StatusChangeDeniedKind kind;

  /// Short English reason, only for checkFailed.
  final String? reason;

  @override
  String toString() => 'StatusChangeDenied(${kind.name}, $reason)';
}

class StatusChangeResult {
  const StatusChangeResult({required this.status, required this.queued});

  final TournamentStatus status;

  /// True when the change was put in the outbox.
  final bool queued;
}

abstract interface class TournamentStatusService {
  Future<StatusChangeResult> change(
    String tournamentId,
    TournamentStatus to, {
    String? reason,
  });
}

class LocalFirstTournamentStatusService implements TournamentStatusService {
  LocalFirstTournamentStatusService(this._ref);

  final Ref _ref;

  @override
  Future<StatusChangeResult> change(
    String tournamentId,
    TournamentStatus to, {
    String? reason,
  }) async {
    final store = _ref.read(tournamentStatusStoreProvider);
    final user = _ref.read(currentUserProvider);
    final from = store.status(tournamentId) ??
        _ref.read(tournamentRepositoryProvider).byId(tournamentId)?.status;
    if (from == null) throw const StatusChangeDenied.illegalTransition();

    final actors = StatusRules.actorsFor(
      user,
      tournamentId,
      organizerId:
          _ref.read(tournamentRepositoryProvider).byId(tournamentId)?.organizerId,
    );
    if (user == null || actors.isEmpty) {
      throw const StatusChangeDenied.notAllowed();
    }
    if (!StatusRules.isLegalPair(from, to)) {
      throw const StatusChangeDenied.illegalTransition();
    }
    if (!StatusRules.canTransition(from, to, actors)) {
      throw const StatusChangeDenied.notAllowed();
    }

    final valid = StatusRules.isValidReason(reason);
    if (StatusRules.reasonRequiredFor(from, to, actors) && !valid) {
      throw const StatusChangeDenied.reasonRequired();
    }

    if (to == TournamentStatus.ongoing) {
      for (final check in _ref.read(startChecksProvider)) {
        final problem = await check(tournamentId);
        if (problem != null) throw StatusChangeDenied.checkFailed(problem);
      }
    }

    // The status may have changed while the checks ran.
    if ((store.status(tournamentId) ?? from) != from) {
      throw const StatusChangeDenied.illegalTransition();
    }

    final savedReason = valid ? StatusRules.cleanReason(reason) : null;
    final at = DateTime.now().toUtc();
    await store.setStatus(tournamentId, to);
    await store.addChange(
      StatusChange(
        id: 'local_${at.microsecondsSinceEpoch}',
        tournamentId: tournamentId,
        from: from,
        to: to,
        byUserId: user.id,
        byName: user.displayName,
        reason: savedReason,
        at: at,
      ),
    );

    var queued = false;
    if (_ref.read(backendConfiguredProvider)) {
      try {
        await _ref.read(outboxProvider.notifier).enqueue(
          TournamentStatusSyncHandler.type,
          <String, dynamic>{
            'tournament_id': tournamentId,
            'from': from.code,
            'to': to.code,
            'reason': savedReason,
          },
        );
        queued = true;
      } catch (_) {
        // Nothing was queued: go back so phone and server agree.
        if (store.status(tournamentId) == to) {
          await store.setStatus(tournamentId, from);
        }
        rethrow;
      }
    }
    return StatusChangeResult(status: to, queued: queued);
  }
}

/// Current status of one tournament. Null means "not known yet".
class TournamentStatusNotifier
    extends FamilyNotifier<TournamentStatus?, String> {
  @override
  TournamentStatus? build(String arg) {
    final store = ref.watch(tournamentStatusStoreProvider);
    final sub = store.changes
        .where((id) => id == arg)
        .listen((_) => state = _current(store, arg));
    ref.onDispose(sub.cancel);
    return _current(store, arg);
  }

  /// The status kept by the store, or the one saved with the tournament.
  TournamentStatus? _current(TournamentStatusStore store, String id) =>
      store.status(id) ?? ref.read(tournamentRepositoryProvider).byId(id)?.status;
}

final tournamentStatusProvider = NotifierProvider.family<
    TournamentStatusNotifier, TournamentStatus?, String>(
  TournamentStatusNotifier.new,
);

/// History of one tournament, newest first.
final statusHistoryProvider =
    Provider.family<List<StatusChange>, String>((ref, id) {
  ref.watch(tournamentStatusProvider(id));
  final store = ref.watch(tournamentStatusStoreProvider);
  final sub = store.changes
      .where((changed) => changed == id)
      .listen((_) => ref.invalidateSelf());
  ref.onDispose(sub.cancel);
  return store.history(id);
});

final tournamentStatusServiceProvider = Provider<TournamentStatusService>(
  LocalFirstTournamentStatusService.new,
);

/// Sends a queued status change to the server.
class TournamentStatusSyncHandler implements SyncHandler {
  TournamentStatusSyncHandler(this._client, this._store);

  static const String type = 'tournament.status';

  final SupabaseClient _client;
  final TournamentStatusStore _store;

  @override
  Future<SyncResult> handle(PendingOperation operation) async {
    final payload = operation.payload;
    final id = payload['tournament_id'];
    final to = TournamentStatus.tryFromCode(_text(payload['to']));
    final from = TournamentStatus.tryFromCode(_text(payload['from']));
    if (id is! String || id.isEmpty || to == null) {
      return const SyncRejected('Damaged status change');
    }
    if (_client.auth.currentSession == null) {
      return const SyncRetry('Not signed in');
    }
    try {
      await _client.rpc(
        'change_tournament_status',
        params: <String, dynamic>{
          'p_tournament_id': id,
          'p_to': to.code,
          'p_reason': payload['reason'],
          'p_change_id': operation.id,
        },
      );
      return const SyncSuccess();
    } on PostgrestException catch (e) {
      final result = classifyDatabaseError(e.code, e.message);
      if (result is SyncRejected) await _rollBack(id, from, to);
      return result;
    } catch (e) {
      return SyncRetry(e.toString());
    }
  }

  static String? _text(Object? value) => value is String ? value : null;

  /// Go back to the old status only if nothing else changed it.
  Future<void> _rollBack(
    String id,
    TournamentStatus? from,
    TournamentStatus to,
  ) async {
    if (from != null && _store.status(id) == to) {
      await _store.setStatus(id, from);
    }
    final at = DateTime.now().toUtc();
    await _store.addChange(
      StatusChange(
        id: 'refused_${at.microsecondsSinceEpoch}',
        tournamentId: id,
        from: to,
        to: _store.status(id) ?? from ?? to,
        reason: StatusChange.serverRefusedReason,
        at: at,
      ),
    );
  }
}
