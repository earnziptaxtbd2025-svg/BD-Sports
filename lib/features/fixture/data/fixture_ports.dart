import '../domain/fixture.dart';
import 'fixture_data_models.dart';

/// Tiny key/value port. The default app adapter wraps SharedPreferences
/// (`SharedPrefsKeyValueStore`); tests and demo mode use [MemoryKeyValueStore].
abstract interface class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
}

class MemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> remove(String key) async => _values.remove(key);
}

enum FixtureRemoteFailure {
  /// No connection / timeout: keep the operation queued and retry later.
  offline,

  /// The server understood and refused (permission, validation, conflict).
  rejected,
  unauthorized,
  notFound,

  /// Anything unexpected; treated like offline (retry), never shown raw.
  unknown,
}

class FixtureRemoteException implements Exception {
  const FixtureRemoteException(this.failure, [this.code = '']);

  final FixtureRemoteFailure failure;

  /// Stable server code such as `existing_fixture`. Never a raw message.
  final String code;

  bool get isTransient =>
      failure == FixtureRemoteFailure.offline ||
      failure == FixtureRemoteFailure.unknown;

  @override
  String toString() => 'FixtureRemoteException(${failure.name}, $code)';
}

/// Everything the feature needs from the backend. Implemented by
/// `SupabaseFixtureRepository` (production) and `DemoFixtureRemote` (demo).
abstract interface class FixtureRemote {
  Future<List<ManagedTournament>> loadManagedTournaments();
  Future<List<ApprovedTeam>> loadApprovedTeams(String tournamentId);
  Future<FixturePlan?> loadFixture(String tournamentId, {int? version});

  /// [operationId] is the outbox operation id = idempotency key.
  Future<FixturePlan> confirm(String operationId, FixturePlan plan);
  Future<FixturePlan> replace(String operationId, FixturePlan plan);
}

/// Permission port. Wire it to the project's AccessPolicy / tournament roles.
/// This only hides UI; the server enforces permissions independently.
abstract interface class FixtureAccess {
  String? get currentUserId;
  Future<bool> canManage(String tournamentId);
}
