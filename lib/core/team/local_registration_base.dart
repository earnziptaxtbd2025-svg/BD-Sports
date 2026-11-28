import '../auth/access_policy.dart';
import '../auth/app_user.dart';
import '../security/rate_limiter.dart';
import '../util/uuid.dart';
import 'registration_models.dart';
import 'registration_rules.dart';
import 'registration_store.dart';
import 'team_models.dart';
import 'tournament_info_source.dart';
import '../auth/permission.dart';

RegistrationException regError(RegistrationErrorKind k, [RuleIssue? i]) =>
    RegistrationException(k, issue: i);

/// State and helpers shared by the local repository parts.
class LocalRegistrationBase {
  LocalRegistrationBase({
    required this.store,
    required this.currentUser,
    required this.info,
    DateTime Function()? now,
    this.markSending = false,
    this.seedDemo = false,
    this.devManager = false,
    RateLimiter? saveLimiter,
    RateLimiter? submitLimiter,
  })  : clock = now ?? DateTime.now,
        saveLimiter = saveLimiter ??
            RateLimiter(maxActions: 20, window: const Duration(hours: 1)),
        submitLimiter = submitLimiter ??
            RateLimiter(maxActions: 10, window: const Duration(hours: 1));

  final LocalRegistrationStore store;
  final AppUser? Function() currentUser;
  final TournamentInfoSource info;
  final DateTime Function() clock;

  /// True when a server will confirm the change later.
  final bool markSending;
  final bool seedDemo;
  final bool devManager;
  final RateLimiter saveLimiter;
  final RateLimiter submitLimiter;

  AppUser user() {
    final u = currentUser();
    if (u == null || u.isSuspended) {
      throw regError(RegistrationErrorKind.notSignedIn);
    }
    return u;
  }

  bool canManage(AppUser? u, String tournamentId) {
    if (u == null || u.isSuspended) return false;
    return AccessPolicy.can(
          u,
          Permission.manageRegistrations,
          tournamentId: tournamentId,
        ) ||
        AccessPolicy.can(u, Permission.approveTournament) ||
        (devManager && tournamentId.startsWith('demo'));
  }

  RegistrationSyncState get syncNow => markSending
      ? RegistrationSyncState.sending
      : RegistrationSyncState.synced;

  List<Registration> regs() => store.registrations();

  Registration? registrationById(String id) {
    for (final r in regs()) {
      if (r.id == id) return r;
    }
    return null;
  }

  Future<void> put(Registration reg) async {
    final all = regs();
    final i = all.indexWhere((r) => r.id == reg.id);
    if (i >= 0) {
      all[i] = reg;
    } else {
      all.add(reg);
    }
    await store.saveRegistrations(all);
  }

  Future<void> logEvent(
    Registration reg,
    String event,
    AppUser? by, {
    String? reason,
  }) async {
    final list = store.events()
      ..add(
        RegistrationEvent(
          id: newUuid(),
          registrationId: reg.id,
          event: event,
          byUserId: by?.id,
          byName: by?.displayName,
          reason: reason,
          createdAt: clock().toUtc(),
        ),
      );
    await store.saveEvents(list);
  }

  /// Developer builds: the full demo tournament starts with one approved team.
  Future<void> seed(String tournamentId) async {
    if (!seedDemo || tournamentId != DemoTournamentInfoSource.fullId) return;
    if (regs().any((r) => r.tournamentId == tournamentId)) return;
    const names = ['Rafi', 'Sabbir', 'Tanvir', 'Imran', 'Nayeem', 'Jamal', 'Kabir'];
    final players = [
      for (var i = 0; i < names.length; i++)
        TeamPlayer(
          id: 'demo-seed-p$i',
          fullName: names[i],
          jerseyNumber: i + 1,
          position: i == 0 ? 'GK' : 'MF',
          isCaptain: i == 1,
          sortOrder: i,
        ),
    ];
    await put(
      Registration(
        id: 'demo-seed-reg',
        tournamentId: tournamentId,
        teamId: 'demo-seed-team',
        applicantId: 'demo-seed-user',
        teamName: 'Seed United',
        captainName: 'Sabbir',
        players: players,
        status: RegistrationStatus.approved,
        createdAt: clock().toUtc(),
      ),
    );
  }

  // ---- used by the sync layer ---------------------------------------------

  Future<void> applyServerStatus(String id, RegistrationStatus status) async {
    final reg = registrationById(id);
    if (reg == null) return;
    await put(reg.copyWith(
      status: status,
      syncState: RegistrationSyncState.synced,
      syncReason: null,
    ));
  }

  Future<void> markSynced(String id) async {
    final reg = registrationById(id);
    if (reg == null) return;
    await put(reg.copyWith(syncState: RegistrationSyncState.synced, syncReason: null));
  }

  /// The server refused: show the reason and (for a decision) go back.
  Future<void> markNotAccepted(
    String id,
    String reason, {
    RegistrationStatus? restoreStatus,
  }) async {
    final reg = registrationById(id);
    if (reg == null) return;
    await put(reg.copyWith(
      status: restoreStatus ?? reg.status,
      syncState: RegistrationSyncState.notAccepted,
      syncReason: reason,
    ));
  }

  /// Keeps local changes that still wait for the server.
  Future<void> mergeServerRegistrations(
    List<Registration> server, {
    String? tournamentId,
    String? applicantId,
  }) async {
    bool inScope(Registration r) =>
        (tournamentId == null || r.tournamentId == tournamentId) &&
        (applicantId == null || r.applicantId == applicantId);
    final serverIds = {for (final r in server) r.id};
    final kept = <Registration>[
      for (final r in regs())
        if (!inScope(r) || r.syncState != RegistrationSyncState.synced) r,
    ];
    final keptIds = {for (final r in kept) r.id};
    await store.saveRegistrations([
      ...kept,
      for (final r in server)
        if (!keptIds.contains(r.id) && serverIds.contains(r.id)) r,
    ]);
  }

  Future<void> mergeServerTeams(String userId, List<TeamBundle> server) async {
    final local = store.teams(userId);
    final byId = {for (final b in server) b.team.id: b};
    for (final b in local) {
      final other = byId[b.team.id];
      if (other == null || b.team.updatedAt.isAfter(other.team.updatedAt)) {
        byId[b.team.id] = b;
      }
    }
    await store.saveTeams(userId, byId.values.toList());
  }

  Future<void> saveApprovedCache(String tournamentId, List<PublicTeamView> v) =>
      store.saveApproved(tournamentId, v);

  List<PublicTeamView> cachedApproved(String tournamentId) =>
      store.cachedApproved(tournamentId);
}