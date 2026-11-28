import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import '../auth/current_user_provider.dart';
import '../providers/backend_provider.dart';
import '../sync/outbox.dart';
import '../storage/shared_preferences_provider.dart';
import 'local_registration_repository.dart';
import 'registration_models.dart';
import 'registration_store.dart';
import 'supabase_registration_repository.dart';
import 'team_image_store.dart';
import 'team_models.dart';
import 'tournament_info_source.dart';
import 'registration_sync_handlers.dart';

/// All reads and writes of teams and registrations.
/// Rule errors are thrown as [RegistrationException].
abstract interface class RegistrationRepository {
  Future<List<TeamBundle>> myTeams();

  Future<TeamBundle?> teamById(String teamId);

  Future<TeamBundle> saveTeam(
    Team team,
    List<TeamPlayer> players, {
    TeamImages images = const TeamImages.none(),
  });

  Future<void> deleteTeam(String teamId);

  Future<List<Registration>> myRegistrations();

  /// Organizer view.
  Future<List<Registration>> registrationsFor(String tournamentId);

  Future<SubmitResult> submit(SubmitRequest request);

  Future<Registration> updatePlayers({
    required String registrationId,
    required List<TeamPlayer> players,
    required bool showPlayerPhotos,
    String? description,
    TeamImages images = const TeamImages.none(),
  });

  Future<void> withdraw(String registrationId);

  Future<Registration> decide(
    String registrationId,
    RegistrationDecision decision, {
    String? reason,
  });

  Future<List<PublicTeamView>> approvedTeams(String tournamentId);

  Future<PublicTeamView?> publicTeam(String teamId);

  Future<List<RegistrationEvent>> history(String registrationId);
}

final registrationStoreProvider = Provider<LocalRegistrationStore>(
  (ref) => LocalRegistrationStore(
    ref.watch(sharedPreferencesProvider),
    ref.watch(teamImageStoreProvider),
  ),
);

/// The local copy. It is the whole backend in preview mode and the cache
/// (with the same rules) when a backend is configured.
final localRegistrationRepositoryProvider =
    Provider<LocalRegistrationRepository>((ref) {
  final backend = ref.watch(backendConfiguredProvider);
  return LocalRegistrationRepository(
    store: ref.watch(registrationStoreProvider),
    currentUser: () => ref.read(currentUserProvider),
    info: ref.watch(tournamentInfoSourceProvider),
    markSending: backend,
    seedDemo: Env.devToolsEnabled,
    devManager: Env.devToolsEnabled,
  );
});

final registrationRpcProvider = Provider<RegistrationRpc>(
  (ref) => SupabaseRegistrationRpc.fromInstance(),
);

final registrationRepositoryProvider = Provider<RegistrationRepository>((ref) {
  final local = ref.watch(localRegistrationRepositoryProvider);
  if (!ref.watch(backendConfiguredProvider)) return local;
  return SupabaseRegistrationRepository(
    local: local,
    rpc: ref.watch(registrationRpcProvider),
    enqueue: (type, payload) async {
      await ref.read(outboxProvider.notifier).enqueue(type, payload);
    },
    currentUserId: () => ref.read(currentUserProvider)?.id,
  );
});
