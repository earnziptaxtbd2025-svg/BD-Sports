import '../domain/fixture.dart';
import 'fixture_data_models.dart';
import 'fixture_outbox.dart';
import 'fixture_ports.dart';
import 'local_fixture_repository.dart';

/// Sends queued fixture writes to the server.
///
/// * One run at a time (`_running`), so a fast double trigger can never send
///   the same operation twice from this device.
/// * The operation id is the server idempotency key, so a retry after a lost
///   response cannot create a second fixture.
/// * Offline / unknown errors keep the operation queued; a server rejection
///   marks it `failed` with a stable code and stops retrying it.
class FixtureSyncHandler {
  FixtureSyncHandler({
    required LocalFixtureRepository local,
    required FixtureOutbox outbox,
    required FixtureRemote remote,
  })  : _local = local,
        _outbox = outbox,
        _remote = remote;

  final LocalFixtureRepository _local;
  final FixtureOutbox _outbox;
  final FixtureRemote _remote;

  bool _running = false;
  final Set<String> _syncing = <String>{};

  bool get isRunning => _running;

  Future<void> processPending() async {
    if (_running) return;
    _running = true;
    try {
      final operations = await _outbox.all();
      for (final op in operations) {
        if (op.state != OutboxState.pending) continue;
        final keepGoing = await _send(op);
        if (!keepGoing) break; // offline: later operations must stay ordered
      }
    } finally {
      _running = false;
    }
  }

  /// Returns false when processing should stop (connection problem).
  Future<bool> _send(OutboxOperation op) async {
    _syncing.add(op.tournamentId);
    try {
      final plan = FixturePlan.fromJson(op.payload);
      final result = op.kind == OutboxKind.replace
          ? await _remote.replace(op.id, plan)
          : await _remote.confirm(op.id, plan);
      await _local.applyServerPlan(result);
      await _outbox.remove(op.id);
      return true;
    } on FixtureRemoteException catch (e) {
      if (e.isTransient) {
        await _outbox.update(op.copyWith(attempts: op.attempts + 1));
        return false;
      }
      await _outbox.update(op.copyWith(
        state: OutboxState.failed,
        errorCode: e.code.isEmpty ? e.failure.name : e.code,
        attempts: op.attempts + 1,
      ));
      return true;
    } on Object {
      // Damaged payload or an unexpected error: never crash, never loop.
      await _outbox.update(op.copyWith(
        state: OutboxState.failed,
        errorCode: 'invalid_fixture',
        attempts: op.attempts + 1,
      ));
      return true;
    } finally {
      _syncing.remove(op.tournamentId);
    }
  }

  /// Puts a failed operation back in the queue (user pressed "Retry").
  Future<void> retryFailed(String tournamentId) async {
    for (final op in await _outbox.all()) {
      if (op.tournamentId == tournamentId && op.state == OutboxState.failed) {
        await _outbox.update(op.copyWith(state: OutboxState.pending, clearError: true));
      }
    }
    await processPending();
  }

  Future<FixtureSyncInfo> infoFor(String tournamentId) async {
    final ops = (await _outbox.all())
        .where((o) => o.tournamentId == tournamentId)
        .toList();
    if (ops.isEmpty) return FixtureSyncInfo.idle;
    final failed = ops.where((o) => o.state == OutboxState.failed);
    if (failed.isNotEmpty) {
      return FixtureSyncInfo(
        FixtureSyncState.failed,
        errorCode: failed.first.errorCode,
        pendingCount: ops.length,
      );
    }
    return FixtureSyncInfo(
      _syncing.contains(tournamentId) ? FixtureSyncState.syncing : FixtureSyncState.pending,
      pendingCount: ops.length,
    );
  }
}
