import 'dart:async';

import '../domain/fixture.dart';
import '../domain/fixture_enums.dart';
import '../engine/fixture_generator.dart';
import '../engine/fixture_rules.dart';
import '../engine/fixture_validator.dart';
import 'fixture_data_models.dart';
import 'fixture_outbox.dart';
import 'fixture_ports.dart';
import 'fixture_sync_handler.dart';
import 'local_fixture_repository.dart';

/// Thrown when a business rule blocks an action (e.g. replacing an existing
/// fixture without confirmation).
class FixtureRuleException implements Exception {
  const FixtureRuleException(this.issues);

  final List<FixtureIssue> issues;

  @override
  String toString() => 'FixtureRuleException($issues)';
}

abstract interface class FixtureRepository {
  Future<List<ManagedTournament>> tournaments();
  Future<ManagedTournament?> tournament(String tournamentId);
  Future<List<ApprovedTeam>> approvedTeams(String tournamentId);

  /// Pure local generation (no I/O).
  FixturePlan generateLocal(GenerationInput input);

  Future<FixtureDraft?> loadDraft(String tournamentId);
  Future<void> saveDraft(FixtureDraft draft);
  Future<void> clearDraft(String tournamentId);

  /// The active confirmed fixture (local state first).
  Future<FixturePlan?> currentFixture(String tournamentId);
  Future<List<FixturePlan>> versions(String tournamentId);
  Future<FixturePlan?> version(String tournamentId, int version);

  /// Confirms locally at once, queues the server write, and tries to sync.
  /// Throws [FixtureRuleException] if rules forbid it.
  Future<FixturePlan> confirm(FixturePlan plan, {required bool replace});

  Future<FixtureSyncInfo> syncInfo(String tournamentId);

  /// Pulls the server state when online and nothing is waiting to be sent.
  Future<void> refresh(String tournamentId);
  Future<void> syncPending();
  Future<void> retryFailed(String tournamentId);
}

/// Offline-first repository: local storage is the source of truth for the UI,
/// the outbox + [FixtureSyncHandler] deliver writes to the server.
class OfflineFirstFixtureRepository implements FixtureRepository {
  OfflineFirstFixtureRepository({
    required LocalFixtureRepository local,
    required FixtureRemote remote,
    required FixtureOutbox outbox,
    DateTime Function()? clock,
  })  : _local = local,
        _remote = remote,
        _outbox = outbox,
        _clock = clock ?? DateTime.now,
        _sync = FixtureSyncHandler(local: local, outbox: outbox, remote: remote);

  final LocalFixtureRepository _local;
  final FixtureRemote _remote;
  final FixtureOutbox _outbox;
  final DateTime Function() _clock;
  final FixtureSyncHandler _sync;

  @override
  Future<List<ManagedTournament>> tournaments() async {
    try {
      final fresh = await _remote.loadManagedTournaments();
      await _local.cacheTournaments(fresh);
      return fresh;
    } on FixtureRemoteException {
      final cached = await _local.cachedTournaments();
      if (cached.isNotEmpty) return cached;
      rethrow;
    }
  }

  @override
  Future<ManagedTournament?> tournament(String tournamentId) async {
    final list = await tournaments();
    for (final t in list) {
      if (t.id == tournamentId) return t;
    }
    return null;
  }

  @override
  Future<List<ApprovedTeam>> approvedTeams(String tournamentId) async {
    try {
      final fresh = await _remote.loadApprovedTeams(tournamentId);
      await _local.cacheTeams(tournamentId, fresh);
      return fresh;
    } on FixtureRemoteException {
      final cached = await _local.cachedTeams(tournamentId);
      if (cached.isNotEmpty) return cached;
      rethrow;
    }
  }

  @override
  FixturePlan generateLocal(GenerationInput input) =>
      FixtureGenerator.generate(input);

  @override
  Future<FixtureDraft?> loadDraft(String tournamentId) =>
      _local.loadDraft(tournamentId);

  @override
  Future<void> saveDraft(FixtureDraft draft) => _local.saveDraft(draft);

  @override
  Future<void> clearDraft(String tournamentId) => _local.clearDraft(tournamentId);

  @override
  Future<FixturePlan?> currentFixture(String tournamentId) =>
      _local.currentConfirmed(tournamentId);

  @override
  Future<List<FixturePlan>> versions(String tournamentId) =>
      _local.plans(tournamentId);

  @override
  Future<FixturePlan?> version(String tournamentId, int version) async {
    for (final plan in await _local.plans(tournamentId)) {
      if (plan.fixture.version == version) return plan;
    }
    return null;
  }

  @override
  Future<FixturePlan> confirm(FixturePlan plan, {required bool replace}) async {
    final tournamentId = plan.fixture.tournamentId;
    final existing = await _local.currentConfirmed(tournamentId);
    final issues = <FixtureIssue>[
      ...FixtureRules.checkSave(
        organizerConfirmed: true,
        hasConfirmedFixture: existing != null,
        replaceConfirmed: replace,
      ),
      ...FixtureValidator.validate(plan),
    ];
    if (issues.isNotEmpty) throw FixtureRuleException(issues);

    final version = await _local.latestVersion(tournamentId) + 1;
    final confirmed = plan.copyWithFixture(plan.fixture.copyWith(
      status: FixtureStatus.confirmed,
      version: version,
      updatedAt: _clock().toUtc(),
    ));

    // 1-5: update local state immediately, then queue the server write.
    await _local.storeConfirmed(confirmed);
    await _outbox.enqueue(OutboxOperation(
      id: confirmed.fixture.id,
      tournamentId: tournamentId,
      kind: existing != null ? OutboxKind.replace : OutboxKind.confirm,
      payload: confirmed.toJson(),
      createdAt: _clock().toUtc(),
    ));
    await _local.clearDraft(tournamentId);
    unawaited(_sync.processPending());
    return confirmed;
  }

  @override
  Future<FixtureSyncInfo> syncInfo(String tournamentId) =>
      _sync.infoFor(tournamentId);

  @override
  Future<void> refresh(String tournamentId) async {
    await _sync.processPending();
    final info = await _sync.infoFor(tournamentId);
    if (info.state != FixtureSyncState.synced) return; // local changes first
    try {
      final server = await _remote.loadFixture(tournamentId);
      if (server != null) await _local.applyServerPlan(server);
    } on FixtureRemoteException {
      // Offline: keep showing local data.
    }
  }

  @override
  Future<void> syncPending() => _sync.processPending();

  @override
  Future<void> retryFailed(String tournamentId) => _sync.retryFailed(tournamentId);
}
