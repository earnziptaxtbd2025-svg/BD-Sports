import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/access_policy.dart';
import '../auth/current_user_provider.dart';
import '../config/env.dart';
import '../network/connectivity_providers.dart';
import 'registration_models.dart';
import 'registration_repository.dart';
import 'team_models.dart';
import '../auth/permission.dart';

/// Works for a plain bool or an AsyncValue<bool> provider.
bool asOnline(Object? value) {
  if (value is bool) return value;
  if (value is AsyncValue<bool>) return value.valueOrNull ?? true;
  return true;
}

/// Reads whether the internet is reachable (one place to adapt).
bool isOnline(Ref ref) => asOnline(ref.read(internetReachableProvider));

class MyTeamsNotifier extends AsyncNotifier<List<TeamBundle>> {
  @override
  Future<List<TeamBundle>> build() {
    ref.listen(internetReachableProvider, (prev, next) {
      if (asOnline(next) && !asOnline(prev)) refresh();
    });
    return ref.read(registrationRepositoryProvider).myTeams();
  }

  Future<void> refresh() async {
    state = const AsyncLoading<List<TeamBundle>>().copyWithPrevious(state);
    state = await AsyncValue.guard(
      () => ref.read(registrationRepositoryProvider).myTeams(),
    );
  }
}

final myTeamsProvider =
    AsyncNotifierProvider<MyTeamsNotifier, List<TeamBundle>>(MyTeamsNotifier.new);

class MyRegistrationsNotifier extends AsyncNotifier<List<Registration>> {
  @override
  Future<List<Registration>> build() {
    ref.listen(internetReachableProvider, (prev, next) {
      if (asOnline(next) && !asOnline(prev)) refresh();
    });
    return ref.read(registrationRepositoryProvider).myRegistrations();
  }

  Future<void> refresh() async {
    state = const AsyncLoading<List<Registration>>().copyWithPrevious(state);
    state = await AsyncValue.guard(
      () => ref.read(registrationRepositoryProvider).myRegistrations(),
    );
  }
}

final myRegistrationsProvider =
    AsyncNotifierProvider<MyRegistrationsNotifier, List<Registration>>(
  MyRegistrationsNotifier.new,
);

/// Team applications of one tournament (organizer).
class ApplicationsNotifier
    extends FamilyAsyncNotifier<List<Registration>, String> {
  @override
  Future<List<Registration>> build(String arg) {
    ref.listen(internetReachableProvider, (prev, next) {
      if (asOnline(next) && !asOnline(prev)) refresh();
    });
    return ref.read(registrationRepositoryProvider).registrationsFor(arg);
  }

  Future<void> refresh() async {
    state = const AsyncLoading<List<Registration>>().copyWithPrevious(state);
    state = await AsyncValue.guard(
      () => ref.read(registrationRepositoryProvider).registrationsFor(arg),
    );
  }
}

final applicationsProvider = AsyncNotifierProvider.family<ApplicationsNotifier,
    List<Registration>, String>(ApplicationsNotifier.new);

class ApprovedTeamsNotifier
    extends FamilyAsyncNotifier<List<PublicTeamView>, String> {
  @override
  Future<List<PublicTeamView>> build(String arg) =>
      ref.read(registrationRepositoryProvider).approvedTeams(arg);

  Future<void> refresh() async {
    state = const AsyncLoading<List<PublicTeamView>>().copyWithPrevious(state);
    state = await AsyncValue.guard(
      () => ref.read(registrationRepositoryProvider).approvedTeams(arg),
    );
  }
}

final approvedTeamsProvider = AsyncNotifierProvider.family<
    ApprovedTeamsNotifier, List<PublicTeamView>, String>(
  ApprovedTeamsNotifier.new,
);

final publicTeamProvider =
    FutureProvider.family<PublicTeamView?, String>((ref, id) {
  return ref.read(registrationRepositoryProvider).publicTeam(id);
});

/// A saved team of the signed-in person. Null if it is not theirs.
final teamBundleProvider = FutureProvider.family<TeamBundle?, String>((ref, id) async {
  try {
    return await ref.read(registrationRepositoryProvider).teamById(id);
  } catch (_) {
    return null;
  }
});

final registrationHistoryProvider =
    FutureProvider.family<List<RegistrationEvent>, String>((ref, id) async {
  try {
    return await ref.read(registrationRepositoryProvider).history(id);
  } catch (_) {
    return const <RegistrationEvent>[];
  }
});

/// UI check only. The database enforces the same rule.
final canManageRegistrationsProvider = Provider.family<bool, String>((ref, id) {
  final user = ref.watch(currentUserProvider);
  if (user == null || user.isSuspended) return false;
  return AccessPolicy.can(user, Permission.manageRegistrations, tournamentId: id) ||
      AccessPolicy.can(user, Permission.approveTournament) ||
      (Env.devToolsEnabled && id.startsWith('demo'));
});
