import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/fixture.dart';
import '../data/fixture_demo.dart';
import '../data/fixture_outbox.dart';
import '../data/fixture_ports.dart';
import '../data/fixture_repository.dart';
import '../data/local_fixture_repository.dart';
import 'fixture_wizard_controller.dart';
import 'fixture_wizard_state.dart';

/// Wiring for Step 1.8.
///
/// REQUIRED overrides in the app's `ProviderScope` (production):
///   * [fixtureKeyValueStoreProvider]  -> SharedPrefsKeyValueStore(prefs)
///   * [fixtureRemoteProvider]         -> SupabaseFixtureRepository(client)
///   * [fixtureAccessProvider]         -> SupabaseFixtureAccess(client) or an
///                                        AccessPolicy-backed implementation
/// Demo mode: override [fixtureDemoModeProvider] with `Env.devToolsEnabled`;
/// then the in-memory demo remote is used and nothing reaches Supabase.
final fixtureDemoModeProvider = Provider<bool>((ref) => false);

final fixtureClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final fixtureKeyValueStoreProvider = Provider<KeyValueStore>((ref) {
  if (ref.watch(fixtureDemoModeProvider)) return MemoryKeyValueStore();
  throw UnimplementedError(
    'Override fixtureKeyValueStoreProvider with SharedPrefsKeyValueStore.',
  );
});

final _demoRemoteProvider = Provider<DemoFixtureRemote>((ref) => DemoFixtureRemote());

final fixtureRemoteProvider = Provider<FixtureRemote>((ref) {
  if (ref.watch(fixtureDemoModeProvider)) return ref.watch(_demoRemoteProvider);
  throw UnimplementedError(
    'Override fixtureRemoteProvider with SupabaseFixtureRepository(client).',
  );
});

final fixtureAccessProvider = Provider<FixtureAccess>((ref) {
  if (ref.watch(fixtureDemoModeProvider)) return DemoFixtureAccess();
  throw UnimplementedError(
    'Override fixtureAccessProvider with an AccessPolicy-backed FixtureAccess.',
  );
});

final fixtureOutboxProvider = Provider<FixtureOutbox>(
  (ref) => StoreFixtureOutbox(ref.watch(fixtureKeyValueStoreProvider)),
);

final fixtureRepositoryProvider = Provider<FixtureRepository>((ref) {
  return OfflineFirstFixtureRepository(
    local: LocalFixtureRepository(ref.watch(fixtureKeyValueStoreProvider)),
    remote: ref.watch(fixtureRemoteProvider),
    outbox: ref.watch(fixtureOutboxProvider),
    clock: ref.watch(fixtureClockProvider),
  );
});

/// Tournaments the current user may manage (picker screen).
final fixtureTournamentsProvider = FutureProvider.autoDispose((ref) {
  return ref.watch(fixtureRepositoryProvider).tournaments();
});

/// One wizard per tournament; kept alive so the flow survives navigation.
final fixtureWizardProvider =
    NotifierProvider.family<FixtureWizardController, FixtureWizardState, String>(
  FixtureWizardController.new,
);

/// All stored versions of a tournament's fixture (newest first).
final fixtureVersionsProvider =
    FutureProvider.autoDispose.family<List<FixturePlan>, String>((ref, tournamentId) {
  return ref.watch(fixtureRepositoryProvider).versions(tournamentId);
});
